/**
 * Cloudflare Worker AI Proxy cho DNGO (0đ, không cần thẻ Visa).
 * - Giữ GEMINI_API_KEY an toàn trong Wrangler Secrets (`npx wrangler secret put GEMINI_API_KEY`).
 * - Xác thực Firebase Auth ID Token RS256 qua Google public JWKS.
 * - Hỗ trợ POST /v1/generate (Text & Vision), POST /v1/stream (SSE), GET /health.
 */

const GOOGLE_JWK_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

let cachedJwks = null;
let cachedJwksExpiresAt = 0;
const rateBuckets = new Map();
const modelCooldownUntil = new Map();

function isAllowedOrigin(origin) {
  if (!origin) return false;
  if (/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin)) {
    return true;
  }
  return (
    origin === 'https://dngo-market-app.web.app' ||
    origin === 'https://dngo-market-app.firebaseapp.com'
  );
}

function corsHeaders(origin) {
  const allowOrigin = isAllowedOrigin(origin)
    ? origin
    : 'https://dngo-market-app.web.app';
  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Expose-Headers': 'X-AI-Model',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  };
}

function jsonResponse(body, status, origin) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...corsHeaders(origin),
    },
  });
}

function base64UrlToUint8Array(input) {
  const padded = input.replace(/-/g, '+').replace(/_/g, '/') +
    '==='.slice((input.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function getGoogleJwks() {
  const now = Date.now();
  if (cachedJwks && now < cachedJwksExpiresAt) {
    return cachedJwks;
  }
  const resp = await fetch(GOOGLE_JWK_URL);
  if (!resp.ok) {
    throw new Error('Không thể tải Google public keys để xác thực token');
  }
  const data = await resp.json();
  const keys = Array.isArray(data.keys) ? data.keys : [];
  const cacheControl = resp.headers.get('cache-control') || '';
  const maxAgeMatch = /max-age=(\d+)/i.exec(cacheControl);
  const ttlMs = maxAgeMatch ? Number(maxAgeMatch[1]) * 1000 : 3600 * 1000;
  cachedJwks = keys;
  cachedJwksExpiresAt = now + Math.max(ttlMs, 60 * 1000);
  return keys;
}

async function verifyFirebaseIdToken(token, projectId) {
  const segments = token.split('.');
  if (segments.length !== 3) {
    throw Object.assign(new Error('Token không hợp lệ'), { status: 401 });
  }
  const [headerB64, payloadB64, signatureB64] = segments;
  const header = JSON.parse(new TextDecoder().decode(base64UrlToUint8Array(headerB64)));
  const payload = JSON.parse(new TextDecoder().decode(base64UrlToUint8Array(payloadB64)));

  if (header.alg !== 'RS256' || !header.kid) {
    throw Object.assign(new Error('Thuật toán token không hợp lệ'), { status: 401 });
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (typeof payload.exp !== 'number' || payload.exp <= nowSec) {
    throw Object.assign(new Error('Phiên đăng nhập Firebase đã hết hạn'), { status: 401 });
  }
  if (payload.aud !== projectId) {
    throw Object.assign(new Error('Token không thuộc dự án DNGO'), { status: 401 });
  }
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) {
    throw Object.assign(new Error('Issuer token không hợp lệ'), { status: 401 });
  }
  const uid = payload.user_id || payload.sub;
  if (!uid || typeof uid !== 'string') {
    throw Object.assign(new Error('Thiếu uid trong token'), { status: 401 });
  }

  const keys = await getGoogleJwks();
  const jwk = keys.find((k) => k.kid === header.kid);
  if (!jwk) {
    throw Object.assign(new Error('Không tìm thấy khóa công khai xác thực'), { status: 401 });
  }

  const cryptoKey = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify']
  );

  const signedBytes = new TextEncoder().encode(`${headerB64}.${payloadB64}`);
  const signatureBytes = base64UrlToUint8Array(signatureB64);
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    signatureBytes,
    signedBytes
  );
  if (!valid) {
    throw Object.assign(new Error('Chữ ký Firebase token không hợp lệ'), { status: 401 });
  }
  return uid;
}

function enforceRateLimit(key, maxPerMinute) {
  const now = Date.now();
  const windowMs = 60 * 1000;
  const current = rateBuckets.get(key);
  if (!current || now - current.windowStart >= windowMs) {
    rateBuckets.set(key, { windowStart: now, count: 1 });
    return;
  }
  if (current.count >= maxPerMinute) {
    throw Object.assign(
      new Error('Bạn thao tác quá nhanh, vui lòng thử lại sau ít phút.'),
      { status: 429 }
    );
  }
  current.count += 1;
}

function buildGeminiRequestBody(input) {
  const systemPrompt = typeof input.systemPrompt === 'string'
    ? input.systemPrompt
    : 'Bạn là trợ lý thông minh DNGO. Luôn trả lời bằng tiếng Việt hữu ích.';
  const prompt = typeof input.prompt === 'string' && input.prompt.trim()
    ? input.prompt.trim()
    : (typeof input.message === 'string' ? input.message.trim() : '');

  if (!prompt && !(input.image && input.image.base64)) {
    throw Object.assign(new Error('Thiếu nội dung prompt hoặc ảnh đầu vào'), { status: 400 });
  }

  const history = Array.isArray(input.history)
    ? input.history
        .filter((h) => h && typeof h.content === 'string')
        .slice(-24)
        .map((h) => ({
          role: h.role === 'assistant' || h.role === 'model' ? 'model' : 'user',
          parts: [{ text: h.content.slice(0, 6000) }],
        }))
    : [];

  const userParts = [{ text: prompt || 'Hãy phân tích ảnh này.' }];
  if (input.image && typeof input.image.base64 === 'string' && input.image.base64.length > 0) {
    userParts.push({
      inlineData: {
        mimeType: typeof input.image.mimeType === 'string' ? input.image.mimeType : 'image/jpeg',
        data: input.image.base64,
      },
    });
  }

  const body = {
    systemInstruction: {
      parts: [{ text: systemPrompt }],
    },
    contents: [
      ...history,
      { role: 'user', parts: userParts },
    ],
  };

  body.generationConfig = {
    maxOutputTokens: 2048,
    ...(input.jsonMode !== false ? { responseMimeType: 'application/json' } : {}),
  };

  return body;
}

function extractCandidateText(data) {
  const candidates = Array.isArray(data?.candidates) ? data.candidates : [];
  if (!candidates.length) return '';
  const parts = candidates[0]?.content?.parts;
  if (!Array.isArray(parts)) return '';
  return parts
    .filter((p) => p && p.thought !== true && typeof p.text === 'string')
    .map((p) => p.text)
    .join('');
}

const RETRYABLE_GEMINI_STATUSES = new Set([404, 429, 500, 502, 503, 504]);
const MODEL_COOLDOWN_MS = 60 * 1000;

async function callGemini({ apiKey, model, fallbackModels, body, stream }) {
  const action = stream ? 'streamGenerateContent?alt=sse' : 'generateContent';
  const cleanKey = String(apiKey || '').trim();
  const candidates = [];
  for (const candidate of [model, ...(Array.isArray(fallbackModels) ? fallbackModels : [])]) {
    const name = typeof candidate === 'string' ? candidate.trim() : '';
    if (name && !candidates.includes(name)) {
      candidates.push(name);
    }
  }

  const now = Date.now();
  const healthy = [];
  const coolingDown = [];
  for (const candidate of candidates) {
    const until = modelCooldownUntil.get(candidate) || 0;
    if (until > now) {
      coolingDown.push(candidate);
    } else {
      if (until > 0) modelCooldownUntil.delete(candidate);
      healthy.push(candidate);
    }
  }
  const orderedCandidates = [...healthy, ...coolingDown];

  let lastAttempt = null;
  let lastError = null;
  for (let i = 0; i < orderedCandidates.length; i++) {
    const targetModel = orderedCandidates[i];
    const hasNext = i < orderedCandidates.length - 1;
    const attemptTimeoutMs = hasNext ? 5000 : 18000;
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(targetModel)}:${action}`;
    const controller = new AbortController();
    const timer = setTimeout(
      () => controller.abort(new Error(`Timeout calling ${targetModel}`)),
      attemptTimeoutMs
    );
    try {
      const resp = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': cleanKey,
        },
        body: JSON.stringify(body),
        signal: controller.signal,
      });
      clearTimeout(timer);
      lastAttempt = { resp, usedModel: targetModel };
      if (resp.ok) {
        modelCooldownUntil.delete(targetModel);
        return lastAttempt;
      }
      if (RETRYABLE_GEMINI_STATUSES.has(resp.status)) {
        modelCooldownUntil.set(targetModel, Date.now() + MODEL_COOLDOWN_MS);
      }
      if (!RETRYABLE_GEMINI_STATUSES.has(resp.status) || !hasNext) {
        return lastAttempt;
      }
      await resp.body?.cancel().catch(() => {});
    } catch (err) {
      clearTimeout(timer);
      modelCooldownUntil.set(targetModel, Date.now() + MODEL_COOLDOWN_MS);
      lastError = err;
      if (!hasNext) {
        throw err;
      }
    }
  }
  if (lastAttempt) return lastAttempt;
  throw lastError || new Error('Không thể kết nối Gemini API');
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get('Origin') || '';
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders(origin) });
    }

    const url = new URL(request.url);
    const defaultModel = env.DEFAULT_MODEL || 'gemini-3.8-flash';
    const fallbackModel = env.FALLBACK_MODEL || 'gemini-3.5-flash-lite';
    const fallbackModels = String(env.FALLBACK_MODELS || fallbackModel)
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);

    if (request.method === 'GET' && (url.pathname === '/' || url.pathname === '/health')) {
      return jsonResponse(
        {
          ok: true,
          service: 'dngo-ai-proxy',
          defaultModel,
          fallbackModel,
          fallbackModels,
          configured: Boolean(env.GEMINI_API_KEY),
          colo: request.cf?.colo || null,
        },
        200,
        origin
      );
    }

    if (request.method !== 'POST') {
      return jsonResponse({ ok: false, message: 'Method Not Allowed' }, 405, origin);
    }

    try {
      const apiKey = String(env.GEMINI_API_KEY || '').trim();
      if (!apiKey) {
        return jsonResponse(
          { ok: false, message: 'GEMINI_API_KEY chưa được cấu hình trên Worker Secrets.' },
          503,
          origin
        );
      }

      let rateKey = request.headers.get('CF-Connecting-IP') || 'anon';
      const requireAuth = String(env.REQUIRE_AUTH || 'true').toLowerCase() !== 'false';
      const authHeader = request.headers.get('Authorization') || '';

      if (authHeader.startsWith('Bearer ')) {
        const token = authHeader.slice(7).trim();
        if (token) {
          rateKey = await verifyFirebaseIdToken(
            token,
            env.FIREBASE_PROJECT_ID || 'dngo-market-app'
          );
        } else if (requireAuth) {
          return jsonResponse({ ok: false, message: 'Thiếu Firebase ID Token' }, 401, origin);
        }
      } else if (requireAuth) {
        return jsonResponse({ ok: false, message: 'Yêu cầu xác thực Firebase hợp lệ' }, 401, origin);
      }

      const maxPerMin = Number(env.RATE_LIMIT_PER_MIN || 30);
      enforceRateLimit(rateKey, Number.isFinite(maxPerMin) ? maxPerMin : 30);

      const input = await request.json();
      const targetModel = typeof input?.model === 'string' && input.model.trim()
        ? input.model.trim()
        : defaultModel;
      const geminiBody = buildGeminiRequestBody(input || {});
      const isStream = url.pathname === '/v1/stream';
      const upstreamStream = isStream && !Boolean(origin);

      const { resp, usedModel } = await callGemini({
        apiKey,
        model: targetModel,
        fallbackModels,
        body: geminiBody,
        stream: upstreamStream,
      });

      if (!resp.ok) {
        const errText = await resp.text();
        let googleMsg = '';
        try {
          const parsed = JSON.parse(errText);
          if (typeof parsed?.error?.message === 'string') {
            googleMsg = parsed.error.message.trim();
          }
        } catch (_) {}
        return jsonResponse(
          {
            ok: false,
            message: googleMsg
              ? `Gemini API (${resp.status}): ${googleMsg}`
              : `Gemini API trả về lỗi (${resp.status})`,
            details: errText.slice(0, 500),
          },
          resp.status,
          origin
        );
      }

      if (isStream && upstreamStream) {
        return new Response(resp.body, {
          status: 200,
          headers: {
            'Content-Type': 'text/event-stream; charset=utf-8',
            'Cache-Control': 'no-cache, no-transform',
            'X-AI-Model': usedModel,
            ...corsHeaders(origin),
          },
        });
      }

      const data = await resp.json();
      const text = extractCandidateText(data);
      if (isStream) {
        const sseBody = `data: ${JSON.stringify({ text, model: usedModel })}\n\ndata: [DONE]\n\n`;
        return new Response(sseBody, {
          status: 200,
          headers: {
            'Content-Type': 'text/event-stream; charset=utf-8',
            'Cache-Control': 'no-cache, no-transform',
            'X-AI-Model': usedModel,
            ...corsHeaders(origin),
          },
        });
      }

      return jsonResponse(
        {
          ok: true,
          text,
          model: usedModel,
        },
        200,
        origin
      );
    } catch (error) {
      const status = typeof error?.status === 'number' ? error.status : 500;
      return jsonResponse(
        {
          ok: false,
          message: typeof error?.message === 'string' ? error.message : 'Lỗi xử lý AI Proxy',
        },
        status,
        origin
      );
    }
  },
};
