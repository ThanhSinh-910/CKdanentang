const { onRequest } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const admin = require('firebase-admin');
const { GoogleGenAI } = require('@google/genai');

admin.initializeApp();
const db = admin.firestore();
const geminiApiKey = defineSecret('GEMINI_API_KEY');
const DEFAULT_AI_MODEL = 'gemini-3.8-flash';
const FALLBACK_AI_MODEL = 'gemini-3.5-flash-lite';

const ALLOWED_ORIGINS = [
  /^https?:\/\/localhost(:\d+)?$/,
  /^https?:\/\/127\.0\.0\.1(:\d+)?$/,
  'https://dngo-market-app.web.app',
  'https://dngo-market-app.firebaseapp.com',
];

function createHttpError(status, message) {
  const err = new Error(message);
  err.status = status;
  return err;
}

/**
 * Bắt buộc xác thực Firebase ID Token từ Authorization: Bearer <token>.
 */
async function requireUid(req) {
  const authHeader = req.headers.authorization || '';
  if (!authHeader.startsWith('Bearer ')) {
    throw createHttpError(401, 'Yêu cầu đăng nhập Firebase hợp lệ');
  }
  const idToken = authHeader.slice(7).trim();
  if (!idToken) {
    throw createHttpError(401, 'Yêu cầu đăng nhập Firebase hợp lệ');
  }
  try {
    const decoded = await admin.auth().verifyIdToken(idToken);
    if (!decoded || !decoded.uid) {
      throw createHttpError(401, 'Yêu cầu đăng nhập Firebase hợp lệ');
    }
    return decoded.uid;
  } catch (err) {
    if (err && err.status === 401) throw err;
    throw createHttpError(401, 'Yêu cầu đăng nhập Firebase hợp lệ');
  }
}

/**
 * Giới hạn tần suất gọi API theo cửa sổ 60 giây trên từng uid.
 */
async function enforceRateLimit(uid, key, maxPerMinute) {
  const ref = db.collection('rate_limits').doc(`${key}_${uid}`);
  const now = Date.now();
  const windowMs = 60 * 1000;

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.exists ? snap.data() || {} : {};
    const windowStart = typeof data.windowStart === 'number' ? data.windowStart : 0;
    const count = typeof data.count === 'number' ? data.count : 0;

    if (now - windowStart >= windowMs) {
      tx.set(ref, { windowStart: now, count: 1 });
      return;
    }

    if (count >= maxPerMinute) {
      throw createHttpError(
        429,
        'Bạn thao tác quá nhanh, vui lòng thử lại sau ít phút.'
      );
    }

    tx.update(ref, { count: count + 1 });
  });
}

/**
 * Cloud Function proxy cho Chatbot AI đi chợ DNGO.
 * - Bắt buộc xác thực Firebase ID Token + rate limit theo uid.
 * - Giữ GEMINI_API_KEY hoàn toàn trên server (Firebase Secret Manager).
 * - Chống chiếm quyền phiên chat của người dùng khác.
 */
exports.aiChat = onRequest(
  {
    region: 'asia-southeast1',
    cors: ALLOWED_ORIGINS,
    maxInstances: 10,
    secrets: [geminiApiKey],
  },
  async (req, res) => {
    if (req.method !== 'POST') {
      return res.status(405).json({ success: false, message: 'Method Not Allowed' });
    }

    try {
      const uid = await requireUid(req);
      await enforceRateLimit(uid, 'ai', 15);

      const { message, conversation_id: conversationIdInput, history = [] } = req.body || {};
      if (typeof message !== 'string' || !message.trim()) {
        return res.status(400).json({ success: false, message: 'Thiếu nội dung tin nhắn' });
      }
      const trimmedMessage = message.trim();
      if (trimmedMessage.length > 2000) {
        return res.status(400).json({
          success: false,
          message: 'Tin nhắn vượt quá giới hạn 2000 ký tự.',
        });
      }

      const convIdValid =
        typeof conversationIdInput === 'string' &&
        /^[A-Za-z0-9_-]{1,128}$/.test(conversationIdInput.trim());
      let conversationId = convIdValid
        ? conversationIdInput.trim()
        : `conv_${uid}_${Date.now()}`;

      let sessionRef = db.collection('chat_sessions').doc(conversationId);
      const existingSession = await sessionRef.get();
      if (existingSession.exists && existingSession.data()?.userId !== uid) {
        conversationId = `conv_${uid}_${Date.now()}`;
        sessionRef = db.collection('chat_sessions').doc(conversationId);
      }

      // RAG: lấy nguyên liệu & món ăn hiện có từ Firestore làm ngữ cảnh gợi ý
      const [ingredientsSnap, dishesSnap] = await Promise.all([
        db.collection('ingredients').limit(70).get(),
        db.collection('dishes').limit(50).get(),
      ]);
      const catalog = ingredientsSnap.docs.map((doc) => ({
        ma_nguyen_lieu: doc.id,
        ...doc.data(),
      }));
      const compactCatalog = catalog.map((item) => ({
        ma_nguyen_lieu: item.ma_nguyen_lieu,
        ten_nguyen_lieu: item.ten_nguyen_lieu || '',
        don_vi: item.don_vi || '',
        gia_cuoi: item.gia_cuoi ?? item.sellers?.[0]?.gia_cuoi ?? 0,
      }));
      const dishes = dishesSnap.docs.map((doc) => ({
        ma_mon_an: doc.id,
        ten_mon_an: doc.data().ten_mon_an || '',
        hinh_anh: doc.data().hinh_anh || '',
      }));

      const apiKey = geminiApiKey.value() || process.env.GEMINI_API_KEY;
      if (!apiKey) {
        return res.status(503).json({
          success: false,
          message: 'GEMINI_API_KEY chưa được cấu hình trên Firebase Secrets.',
        });
      }

      const ai = new GoogleGenAI({ apiKey });
      const systemInstruction = `Bạn là trợ lý đi chợ & đầu bếp thông minh DNGO.
Hãy trả lời bằng tiếng Việt hữu ích và LUÔN trả về JSON hợp lệ theo schema:
{
  "response_type": "text" | "suggestions",
  "message": "câu trả lời cho người dùng",
  "suggestions": {
    "mon_an": [{"ma_mon_an": "", "ten_mon_an": "", "hinh_anh": ""}],
    "nguyen_lieu": [{"ma_nguyen_lieu": "", "ten_nguyen_lieu": "", "don_vi": "", "dinh_luong": ""}]
  }
}
Khi người dùng hỏi công thức hoặc cách làm món ăn, trường "message" PHẢI trình bày đầy đủ: Thời gian nấu & khẩu phần, Nguyên liệu & định lượng, Sơ chế, và Các bước nấu chi tiết đánh số (Bước 1, Bước 2, Bước 3...).
Danh sách món ăn trong DNGO: ${JSON.stringify(dishes)}
Danh sách nguyên liệu tham khảo trong chợ: ${JSON.stringify(compactCatalog)}`;

      const formattedHistory = Array.isArray(history)
        ? history
            .filter((h) => h && typeof h.content === 'string')
            .slice(-20)
            .map((h) => ({
              role: h.role === 'assistant' || h.role === 'model' ? 'model' : 'user',
              parts: [{ text: h.content.slice(0, 4000) }],
            }))
        : [];

      const contents = [
        ...formattedHistory,
        { role: 'user', parts: [{ text: trimmedMessage }] },
      ];

      let result;
      try {
        result = await ai.models.generateContent({
          model: DEFAULT_AI_MODEL,
          contents,
          config: {
            systemInstruction,
            responseMimeType: 'application/json',
          },
        });
      } catch (modelErr) {
        const msg = String(modelErr?.message || modelErr || '').toLowerCase();
        if (msg.includes('404') || msg.includes('not found')) {
          result = await ai.models.generateContent({
            model: FALLBACK_AI_MODEL,
            contents,
            config: {
              systemInstruction,
              responseMimeType: 'application/json',
            },
          });
        } else {
          throw modelErr;
        }
      }
      const rawText = result.text || '';

      let parsed;
      try {
        parsed = JSON.parse(rawText);
      } catch (_) {
        parsed = {
          response_type: 'text',
          message: rawText,
          suggestions: { mon_an: [], nguyen_lieu: [] },
        };
      }

      // Lưu lịch sử hội thoại vào Firestore
      await sessionRef.set(
        {
          userId: uid,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      await sessionRef.collection('messages').add({
        userMessage: trimmedMessage,
        assistantMessage: parsed.message || '',
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      const rawSuggestions = parsed.suggestions && typeof parsed.suggestions === 'object'
        ? parsed.suggestions
        : { mon_an: [], nguyen_lieu: [] };
      const enrichedIngredients = Array.isArray(rawSuggestions.nguyen_lieu)
        ? rawSuggestions.nguyen_lieu.map((item) => {
            const id = (item && item.ma_nguyen_lieu ? item.ma_nguyen_lieu : '').toString();
            const name = (item && item.ten_nguyen_lieu ? item.ten_nguyen_lieu : '').toString();
            const matched =
              catalog.find((c) => c.ma_nguyen_lieu === id) ||
              catalog.find((c) => name && (c.ten_nguyen_lieu || '').toLowerCase().includes(name.toLowerCase()));
            const resolvedId = matched ? matched.ma_nguyen_lieu : id;
            const firstSeller = matched && Array.isArray(matched.sellers) && matched.sellers.length > 0
              ? matched.sellers[0]
              : null;
            return {
              ma_nguyen_lieu: resolvedId,
              ten_nguyen_lieu: matched ? matched.ten_nguyen_lieu : name,
              don_vi: (item && item.don_vi ? item.don_vi : matched ? matched.don_vi : '').toString(),
              dinh_luong: item && item.dinh_luong !== undefined ? String(item.dinh_luong) : '1',
              hinh_anh: (item && item.hinh_anh ? item.hinh_anh : matched ? matched.hinh_anh : '').toString(),
              gian_hang_suggest: firstSeller
                ? {
                    ma_gian_hang: firstSeller.ma_gian_hang || '',
                    ten_gian_hang: firstSeller.ten_gian_hang || '',
                    vi_tri: firstSeller.vi_tri || '',
                    gia: String(firstSeller.gia_cuoi || firstSeller.gia_goc || 0),
                    don_vi_ban: firstSeller.don_vi_ban || matched.don_vi || 'Kg',
                    so_luong: Number(firstSeller.so_luong_ban || 10),
                  }
                : null,
              actions: {
                can_view_detail: Boolean(resolvedId),
                can_add_to_cart: Boolean(resolvedId && firstSeller),
                detail_endpoint: `/api/buyer/nguyen-lieu/${resolvedId}`,
                add_to_cart_endpoint: firstSeller ? '/api/buyer/cart/items' : null,
              },
            };
          })
        : [];

      const enrichedDishes = Array.isArray(rawSuggestions.mon_an)
        ? rawSuggestions.mon_an.map((d) => {
            const id = (d && d.ma_mon_an ? d.ma_mon_an : '').toString();
            const title = (d && d.ten_mon_an ? d.ten_mon_an : '').toString();
            const matched =
              dishes.find((m) => m.ma_mon_an === id) ||
              dishes.find((m) => title && m.ten_mon_an.toLowerCase().includes(title.toLowerCase()));
            return {
              ma_mon_an: matched ? matched.ma_mon_an : id,
              ten_mon_an: matched ? matched.ten_mon_an : title,
              hinh_anh: (d && d.hinh_anh ? d.hinh_anh : matched ? matched.hinh_anh : '').toString(),
            };
          })
        : [];

      return res.status(200).json({
        success: true,
        response_type: parsed.response_type || 'text',
        message: parsed.message || '',
        conversation_id: conversationId,
        suggestions: {
          mon_an: enrichedDishes,
          nguyen_lieu: enrichedIngredients,
        },
      });
    } catch (error) {
      const status = typeof error?.status === 'number' ? error.status : 500;
      if (status >= 500) {
        console.error('[aiChat] Error:', error);
      }
      const fallbackMessage =
        status === 429
          ? 'Bạn thao tác quá nhanh, vui lòng thử lại sau ít phút.'
          : 'Lỗi xử lý AI.';
      return res.status(status).json({
        success: false,
        message: typeof error?.message === 'string' && status < 500 ? error.message : fallbackMessage,
      });
    }
  }
);

/**
 * Cloud Function đặt hàng nguyên tử (Transaction):
 * - Đọc giá & tồn kho thực tế từ Firestore `ingredients`
 * - Kiểm tra & trừ tồn kho an toàn (chống overselling / sửa giá ở client)
 * - Ghi đơn hàng `orders` và xóa item khỏi `carts/{uid}/items`
 */
exports.placeOrder = onRequest(
  {
    region: 'asia-southeast1',
    cors: ALLOWED_ORIGINS,
    maxInstances: 20,
  },
  async (req, res) => {
    if (req.method !== 'POST') {
      return res.status(405).json({ success: false, message: 'Method Not Allowed' });
    }

    try {
      const uid = await requireUid(req);
      await enforceRateLimit(uid, 'order', 10);

      const {
        items,
        paymentMethod = 'tien_mat',
        deliveryAddress,
        recipient,
        timeSlotId,
      } = req.body || {};

      if (!Array.isArray(items) || items.length < 1 || items.length > 100) {
        return res.status(400).json({
          success: false,
          message: 'Danh sách sản phẩm phải có từ 1 đến 100 mặt hàng.',
        });
      }

      if (paymentMethod !== 'tien_mat' && paymentMethod !== 'chuyen_khoan') {
        return res.status(400).json({
          success: false,
          message: 'Phương thức thanh toán không hợp lệ.',
        });
      }

      if (deliveryAddress !== undefined && deliveryAddress !== null) {
        if (typeof deliveryAddress !== 'string' || deliveryAddress.length > 300) {
          return res.status(400).json({
            success: false,
            message: 'Địa chỉ giao hàng không hợp lệ.',
          });
        }
      }

      if (timeSlotId !== undefined && timeSlotId !== null) {
        if (typeof timeSlotId !== 'string' || timeSlotId.length > 50) {
          return res.status(400).json({
            success: false,
            message: 'Khung giờ giao hàng không hợp lệ.',
          });
        }
      }

      let sanitizedRecipient;
      if (recipient !== undefined && recipient !== null) {
        if (typeof recipient !== 'object' || Array.isArray(recipient)) {
          return res.status(400).json({
            success: false,
            message: 'Thông tin người nhận không hợp lệ.',
          });
        }
        sanitizedRecipient = {};
        if (typeof recipient.name === 'string') {
          sanitizedRecipient.name = recipient.name.trim().slice(0, 120);
        }
        if (typeof recipient.phone === 'string') {
          sanitizedRecipient.phone = recipient.phone.trim().slice(0, 30);
        }
      }

      // Gộp các item trùng ingredientId và giữ danh sách cartItemId cần xóa
      const groupedMap = new Map();
      const cartItemIdsToDelete = new Set();

      for (const rawItem of items) {
        if (!rawItem || typeof rawItem !== 'object') {
          return res.status(400).json({ success: false, message: 'Dữ liệu sản phẩm không hợp lệ.' });
        }
        const ingredientId = typeof rawItem.ingredientId === 'string' ? rawItem.ingredientId.trim() : '';
        const cartItemId = typeof rawItem.cartItemId === 'string' ? rawItem.cartItemId.trim() : '';
        const qty = rawItem.quantity;

        if (!ingredientId || ingredientId.length > 128 || !cartItemId || cartItemId.length > 128) {
          return res.status(400).json({
            success: false,
            message: 'Mã nguyên liệu hoặc mã giỏ hàng không hợp lệ.',
          });
        }
        if (!Number.isInteger(qty) || qty < 1 || qty > 999) {
          return res.status(400).json({
            success: false,
            message: 'Số lượng sản phẩm phải là số nguyên từ 1 đến 999.',
          });
        }

        cartItemIdsToDelete.add(cartItemId);
        const existing = groupedMap.get(ingredientId);
        if (existing) {
          existing.quantity += qty;
        } else {
          groupedMap.set(ingredientId, {
            cartItemId,
            ingredientId,
            quantity: qty,
          });
        }
      }

      const groupedItems = Array.from(groupedMap.values());
      const result = await db.runTransaction(async (tx) => {
        // 1. Đọc toàn bộ ingredients trước khi ghi
        const ingredientRefs = groupedItems.map((it) =>
          db.collection('ingredients').doc(it.ingredientId)
        );
        const ingredientSnaps = await tx.getAll(...ingredientRefs);

        const parsedIngredients = [];
        const uniqueStallIds = new Set();

        for (let i = 0; i < groupedItems.length; i++) {
          const itemReq = groupedItems[i];
          const snap = ingredientSnaps[i];
          if (!snap.exists) {
            throw createHttpError(404, `Không tìm thấy nguyên liệu ${itemReq.ingredientId}.`);
          }
          const d = snap.data() || {};
          const ten = (d.ten_nguyen_lieu || itemReq.ingredientId).toString();
          const donVi = (d.don_vi || 'sản phẩm').toString();
          const price = Number(d.gia_cuoi ?? d.sellers?.[0]?.gia_cuoi ?? 0);
          const stock = Number(d.so_luong_ban ?? d.sellers?.[0]?.so_luong_ban ?? 0);

          if (!Number.isFinite(stock) || itemReq.quantity > stock) {
            throw createHttpError(
              409,
              `${ten} chỉ còn ${Number.isFinite(stock) && stock > 0 ? stock : 0} ${donVi}`
            );
          }
          if (!Number.isFinite(price) || price <= 0) {
            throw createHttpError(409, `Giá của ${ten} hiện không hợp lệ.`);
          }

          const stallId = (
            d.ma_gian_hang ||
            d.stall_id ||
            d.sellers?.[0]?.ma_gian_hang ||
            ''
          ).toString();
          if (stallId) {
            uniqueStallIds.add(stallId);
          }

          parsedIngredients.push({
            ref: ingredientRefs[i],
            data: d,
            cartItemId: itemReq.cartItemId,
            ingredientId: itemReq.ingredientId,
            quantity: itemReq.quantity,
            price,
            stock,
            stallId,
            ten,
            hinhAnh: (d.hinh_anh || '').toString(),
          });
        }

        // 2. Đọc toàn bộ stalls liên quan để lấy ownerId & ten_gian_hang
        const stallIdList = Array.from(uniqueStallIds);
        const stallMap = new Map();
        if (stallIdList.length > 0) {
          const stallRefs = stallIdList.map((sid) => db.collection('stalls').doc(sid));
          const stallSnaps = await tx.getAll(...stallRefs);
          for (let i = 0; i < stallIdList.length; i++) {
            const snap = stallSnaps[i];
            stallMap.set(stallIdList[i], snap.exists ? snap.data() || {} : {});
          }
        }

        const sellerIds = new Set();
        for (const sid of stallIdList) {
          const stallData = stallMap.get(sid);
          const ownerId = stallData?.ownerId ? String(stallData.ownerId) : '';
          sellerIds.add(ownerId || sid);
        }

        let totalAmount = 0;
        let firstStallName = '';
        const orderItems = parsedIngredients.map((entry) => {
          totalAmount += entry.price * entry.quantity;
          const stallData = stallMap.get(entry.stallId);
          const stallName = (
            stallData?.ten_gian_hang ||
            entry.data.sellers?.[0]?.ten_gian_hang ||
            ''
          ).toString();
          if (!firstStallName && stallName) {
            firstStallName = stallName;
          }
          return {
            id: entry.cartItemId,
            ingredientId: entry.ingredientId,
            stallId: entry.stallId,
            stallName,
            ingredientName: entry.ten,
            imageUrl: entry.hinhAnh,
            price: entry.price,
            quantity: entry.quantity,
          };
        });

        // 3. Trừ tồn kho các nguyên liệu
        for (const entry of parsedIngredients) {
          const nextStock = Math.max(0, entry.stock - entry.quantity);
          const updatePayload = {
            so_luong_ban: nextStock,
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          };
          if (Array.isArray(entry.data.sellers)) {
            updatePayload.sellers = entry.data.sellers.map((s) => {
              if (s && s.ma_gian_hang === entry.stallId) {
                const sellerStock = Number(s.so_luong_ban ?? entry.stock);
                return {
                  ...s,
                  so_luong_ban: Math.max(0, sellerStock - entry.quantity),
                };
              }
              return s;
            });
          }
          tx.update(entry.ref, updatePayload);
        }

        // 4. Ghi đơn hàng mới
        const orderRef = db.collection('orders').doc();
        const orderPayload = {
          orderId: orderRef.id,
          buyerId: uid,
          sellerIds: Array.from(sellerIds),
          stallIds: stallIdList,
          shopName: firstStallName || 'Đơn hàng DNGO',
          status: 'cho_xac_nhan',
          paymentMethod,
          paymentStatus:
            paymentMethod === 'chuyen_khoan' ? 'cho_thanh_toan' : 'chua_thanh_toan',
          codAmount: paymentMethod === 'tien_mat' ? totalAmount : 0,
          codCollected: false,
          pickedUpStallIds: [],
          timeline: [
            {
              id: `evt_placed_${orderRef.id}`,
              kind: 'placed',
              title: 'Người mua đã đặt đơn',
              status: 'cho_xac_nhan',
              actorRole: 'buyer',
              timestamp: new Date().toISOString(),
              note: '',
            },
          ],
          totalAmount,
          items: orderItems,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        };

        if (deliveryAddress !== undefined && deliveryAddress !== null) {
          orderPayload.deliveryAddress = deliveryAddress;
        }
        if (sanitizedRecipient !== undefined) {
          orderPayload.recipient = sanitizedRecipient;
        }
        if (timeSlotId !== undefined && timeSlotId !== null) {
          orderPayload.timeSlotId = timeSlotId;
        }

        tx.set(orderRef, orderPayload);

        // 5. Xóa các item đã đặt khỏi giỏ hàng
        for (const cartItemId of cartItemIdsToDelete) {
          tx.delete(
            db.collection('carts').doc(uid).collection('items').doc(cartItemId)
          );
        }

        return { orderId: orderRef.id, totalAmount };
      });

      return res.status(200).json({
        success: true,
        orderId: result.orderId,
        totalAmount: result.totalAmount,
      });
    } catch (error) {
      const status = typeof error?.status === 'number' ? error.status : 500;
      if (status >= 500) {
        console.error('[placeOrder] Error:', error);
      }
      return res.status(status).json({
        success: false,
        message:
          typeof error?.message === 'string' && status < 500
            ? error.message
            : 'Không thể tạo đơn hàng, vui lòng thử lại.',
      });
    }
  }
);

/**
 * Cloud Function tổng quát cho AI Vision & trợ lý Seller/Admin.
 */
exports.aiGenerate = onRequest(
  {
    region: 'asia-southeast1',
    cors: ALLOWED_ORIGINS,
    maxInstances: 10,
    secrets: [geminiApiKey],
  },
  async (req, res) => {
    if (req.method !== 'POST') {
      return res.status(405).json({ ok: false, message: 'Method Not Allowed' });
    }
    try {
      const uid = await requireUid(req);
      await enforceRateLimit(uid, 'ai_gen', 20);

      const {
        model: requestedModel,
        systemPrompt = 'Bạn là trợ lý thông minh DNGO.',
        prompt = '',
        message = '',
        history = [],
        image,
        jsonMode = true,
      } = req.body || {};

      const activePrompt = (typeof prompt === 'string' && prompt.trim())
        ? prompt.trim()
        : (typeof message === 'string' ? message.trim() : '');
      if (!activePrompt && !(image && image.base64)) {
        return res.status(400).json({ ok: false, message: 'Thiếu prompt hoặc ảnh đầu vào' });
      }

      const apiKey = geminiApiKey.value() || process.env.GEMINI_API_KEY;
      if (!apiKey) {
        return res.status(503).json({ ok: false, message: 'GEMINI_API_KEY chưa được cấu hình.' });
      }

      const ai = new GoogleGenAI({ apiKey });
      const formattedHistory = Array.isArray(history)
        ? history
            .filter((h) => h && typeof h.content === 'string')
            .slice(-24)
            .map((h) => ({
              role: h.role === 'assistant' || h.role === 'model' ? 'model' : 'user',
              parts: [{ text: h.content.slice(0, 6000) }],
            }))
        : [];
      const userParts = [{ text: activePrompt || 'Hãy phân tích ảnh này.' }];
      if (image && typeof image.base64 === 'string' && image.base64.length > 0) {
        userParts.push({
          inlineData: {
            mimeType: typeof image.mimeType === 'string' ? image.mimeType : 'image/jpeg',
            data: image.base64,
          },
        });
      }
      const contents = [...formattedHistory, { role: 'user', parts: userParts }];
      const config = {
        systemInstruction: String(systemPrompt),
        ...(jsonMode ? { responseMimeType: 'application/json' } : {}),
      };
      const primaryModel = typeof requestedModel === 'string' && requestedModel.trim()
        ? requestedModel.trim()
        : DEFAULT_AI_MODEL;

      let usedModel = primaryModel;
      let result;
      try {
        result = await ai.models.generateContent({ model: primaryModel, contents, config });
      } catch (err) {
        const msg = String(err?.message || err || '').toLowerCase();
        if (primaryModel !== FALLBACK_AI_MODEL && (msg.includes('404') || msg.includes('not found'))) {
          usedModel = FALLBACK_AI_MODEL;
          result = await ai.models.generateContent({ model: FALLBACK_AI_MODEL, contents, config });
        } else {
          throw err;
        }
      }

      return res.status(200).json({ ok: true, text: result.text || '', model: usedModel });
    } catch (error) {
      const status = typeof error?.status === 'number' ? error.status : 500;
      return res.status(status).json({
        ok: false,
        message: typeof error?.message === 'string' && status < 500 ? error.message : 'Lỗi xử lý AI.',
      });
    }
  }
);
