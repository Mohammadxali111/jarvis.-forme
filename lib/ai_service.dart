import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AiReply {
  const AiReply({required this.text, required this.provider});

  final String text;
  final String provider;
}

class AiService {
  AiService({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  static const groqKeyName = 'groq_api_key';
  static const geminiKeyName = 'gemini_api_key';
  static const groqModel = 'openai/gpt-oss-20b';
  static const geminiModel = 'gemini-3.8-flash';

  final http.Client _client;
  final FlutterSecureStorage _storage;

  Future<String?> readGroqKey() => _readKey(groqKeyName);
  Future<String?> readGeminiKey() => _readKey(geminiKeyName);

  Future<String?> _readKey(String name) async {
    final value = (await _storage.read(key: name))?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> saveGroqKey(String key) => _saveKey(groqKeyName, key);
  Future<void> saveGeminiKey(String key) => _saveKey(geminiKeyName, key);

  Future<void> _saveKey(String name, String key) async {
    final value = key.trim();
    if (value.isEmpty) {
      await _storage.delete(key: name);
    } else {
      await _storage.write(key: name, value: value);
    }
  }

  Future<AiReply> ask({
    required String prompt,
    required List<Map<String, String>> history,
    String? systemInstruction,
  }) async {
    final groqKey = await readGroqKey();
    final geminiKey = await readGeminiKey();
    if (groqKey == null && geminiKey == null) {
      throw const AiServiceException('أضف مفتاح Groq أو Gemini من الإعدادات أولًا.');
    }

    Object? groqFailure;
    if (groqKey != null) {
      try {
        return await _askGroq(
          apiKey: groqKey,
          prompt: prompt,
          history: history,
          systemInstruction: systemInstruction,
        );
      } catch (error) {
        groqFailure = error;
      }
    }

    if (geminiKey != null) {
      try {
        return await _askGemini(
          apiKey: geminiKey,
          prompt: prompt,
          history: history,
          systemInstruction: systemInstruction,
        );
      } catch (error) {
        if (groqFailure != null) {
          throw AiServiceException(
            'تعذر Groq ثم تعذر Gemini. Groq: ${_message(groqFailure)}. Gemini: ${_message(error)}',
          );
        }
        if (_isConnectivityFailure(error)) {
          throw const AiServiceException('تعذر الوصول إلى Gemini بسبب مشكلة DNS أو اتصال. افحص Wi‑Fi أو بيانات الهاتف وPrivate DNS وVPN، ثم حاول مجددًا.');
        }
        rethrow;
      }
    }

    if (groqFailure != null && _isConnectivityFailure(groqFailure)) {
      throw const AiServiceException('تعذر الوصول إلى api.groq.com (فشل DNS/الاتصال). لم يُجرّب Gemini لأن مفتاحه الاحتياطي غير مُضاف. افحص Wi‑Fi أو بيانات الهاتف، وأوقف VPN مؤقتًا أو جرّب Private DNS تلقائيًا، ثم أضف مفتاح Gemini من الإعدادات ليعمل كاحتياطي.');
    }
    throw AiServiceException('تعذر الاتصال بـ Groq: ${_message(groqFailure)}');
  }

  Future<AiReply> _askGroq({
    required String apiKey,
    required String prompt,
    required List<Map<String, String>> history,
    String? systemInstruction,
  }) async {
    final messages = <Map<String, String>>[];
    if (systemInstruction != null && systemInstruction.trim().isNotEmpty) {
      messages.add({'role': 'system', 'content': systemInstruction});
    }
    messages.addAll(history);
    messages.add({'role': 'user', 'content': prompt});
    final response = await _client
        .post(
          Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'model': groqModel, 'messages': messages}),
        )
        .timeout(const Duration(seconds: 40));
    final data = _decodeResponse(response, 'Groq');
    final choices = data['choices'];
    final firstChoice = choices is List && choices.isNotEmpty ? choices.first : null;
    final message = firstChoice is Map ? firstChoice['message'] : null;
    final content = message is Map ? message['content'] : null;
    if (content is! String || content.trim().isEmpty) {
      throw const AiServiceException('أعاد Groq ردًا فارغًا.');
    }
    return AiReply(text: content.trim(), provider: 'Groq');
  }

  Future<AiReply> _askGemini({
    required String apiKey,
    required String prompt,
    required List<Map<String, String>> history,
    String? systemInstruction,
  }) async {
    final contents = <Map<String, dynamic>>[];
    for (final item in history) {
      final role = item['role'] == 'assistant' ? 'model' : 'user';
      contents.add({
        'role': role,
        'parts': [{'text': item['content'] ?? ''}],
      });
    }
    contents.add({'role': 'user', 'parts': [{'text': prompt}]});
    final body = <String, dynamic>{'contents': contents};
    if (systemInstruction != null && systemInstruction.trim().isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemInstruction}],
      };
    }
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$geminiModel:generateContent',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 40));
    final data = _decodeResponse(response, 'Gemini');
    final candidates = data['candidates'];
    final firstCandidate = candidates is List && candidates.isNotEmpty ? candidates.first : null;
    final content = firstCandidate is Map ? firstCandidate['content'] : null;
    final parts = content is Map ? content['parts'] : null;
    final text = parts is List
        ? parts.map((part) => part is Map ? part['text'] : null).whereType<String>().join('\n')
        : '';
    if (text.trim().isEmpty) {
      throw const AiServiceException('لم يُرجع Gemini نصًا قابلًا للعرض.');
    }
    return AiReply(text: text.trim(), provider: 'Gemini');
  }

  Map<String, dynamic> _decodeResponse(http.Response response, String provider) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw AiServiceException('تعذر قراءة استجابة $provider (${response.statusCode}).');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = data['error'];
      final detail = error is Map ? error['message'] : null;
      throw AiServiceException(
        '$provider (${response.statusCode}): ${detail is String ? detail : 'تحقق من المفتاح والاتصال.'}',
      );
    }
    return data;
  }

  bool _isConnectivityFailure(Object? error) {
    if (error is SocketException || error is TimeoutException || error is http.ClientException) return true;
    final text = '$error'.toLowerCase();
    return text.contains('failed host lookup') || text.contains('socketexception') || text.contains('network is unreachable') || text.contains('connection timed out');
  }
  String _message(Object? error) {
    if (_isConnectivityFailure(error)) return 'تعذر الوصول إلى خادم المزود أو حلّ عنوان DNS. افحص اتصال الهاتف وPrivate DNS وVPN.';
    return error is AiServiceException ? error.message : '$error';
  }
}

class AiServiceException implements Exception {
  const AiServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}
