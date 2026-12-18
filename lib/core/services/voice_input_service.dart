import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Dịch vụ nhận diện giọng nói tiếng Việt (`vi_VN`) an toàn cho Android, iOS & Chrome Web.
class VoiceInputService {
  final SpeechToText _speech;
  bool _initialized = false;

  VoiceInputService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  bool get isListening => _speech.isListening;
  bool get isAvailable => _initialized;

  Future<bool> startListening({
    required ValueChanged<String> onPartialResult,
    required VoidCallback onDone,
    ValueChanged<String>? onError,
    String localeId = 'vi_VN',
  }) async {
    try {
      if (!_initialized) {
        _initialized = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              onDone();
            }
          },
          onError: (err) {
            onError?.call(err.errorMsg);
            onDone();
          },
        );
      }

      if (!_initialized) {
        onError?.call(
          'Thiết bị chưa cấp quyền Micro hoặc chưa hỗ trợ nhận diện giọng nói.',
        );
        return false;
      }

      await _speech.listen(
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) {
            onPartialResult(words);
          }
          if (result.finalResult) {
            onDone();
          }
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          localeId: localeId,
          pauseFor: const Duration(seconds: 4),
          listenFor: const Duration(seconds: 30),
        ),
      );
      return true;
    } catch (e) {
      onError?.call('Không thể khởi động Micro: $e');
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }

  Future<void> cancel() async {
    try {
      if (_speech.isListening) {
        await _speech.cancel();
      }
    } catch (_) {}
  }
}
