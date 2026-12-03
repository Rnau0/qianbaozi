import 'dart:convert';

import 'package:http/http.dart' as http;

/// 直连大模型的客户端（OpenAI 兼容接口），参考 ai_studio 的 chat_client.dart。
/// 手机直接调模型接口，不经过自己的服务器；API Key 只存在手机本地。
class ChatClient {
  final String baseUrl;
  final String apiKey;
  final String model;

  ChatClient({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
  });

  Uri get _completionsUri =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      };

  /// 通用对话调用。返回模型回复的纯文本。
  Future<String> chat(List<Map<String, dynamic>> messages) async {
    final res = await http
        .post(
          _completionsUri,
          headers: _headers,
          body: jsonEncode({
            'model': model,
            'messages': messages,
            'temperature': 0.7,
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('模型接口返回 ${res.statusCode}：${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>;
    if (choices.isEmpty) throw Exception('模型没有返回内容');
    final message = choices.first['message'] as Map<String, dynamic>;
    return (message['content'] as String?)?.trim() ?? '';
  }

  /// 要求模型返回 JSON 对象。模型常在 JSON 外包一层 ```json 代码块，这里先剥掉。
  Future<Map<String, dynamic>> chatJson(
    List<Map<String, dynamic>> messages,
  ) async {
    final text = await chat(messages);
    final cleaned = _stripCodeFence(text);
    return jsonDecode(cleaned) as Map<String, dynamic>;
  }

  static String _stripCodeFence(String text) {
    var t = text.trim();
    if (t.startsWith('```')) {
      t = t.replaceFirst(RegExp(r'^```[a-zA-Z]*\n?'), '');
      if (t.endsWith('```')) t = t.substring(0, t.length - 3);
    }
    // 有的模型会在 JSON 前后加解释文字，只取第一个 { 到最后一个 }。
    final start = t.indexOf('{');
    final end = t.lastIndexOf('}');
    if (start >= 0 && end > start) t = t.substring(start, end + 1);
    return t.trim();
  }

  /// 票据 / 账单截图识别：把图片 base64 发给多模态模型，提取金额、商家、日期。
  /// 返回 {amount: double, merchant: String, date: "2026-10-15", note: String}。
  /// 注意：需要模型支持图片输入（如 gpt-4o-mini、deepseek 的多模态模型）；
  /// 不支持图片的纯文本模型会报错，界面会把错误原样告诉用户。
  Future<Map<String, dynamic>> ocrReceipt(String base64Jpeg) async {
    return chatJson([
      {
        'role': 'user',
        'content': [
          {
            'type': 'text',
            'text': '这是一张消费小票或支付账单截图。请只返回一个 JSON 对象，'
                '不要任何解释文字，字段：'
                'amount（数字，金额，单位元）、merchant（字符串，商家名）、'
                'date（字符串，YYYY-MM-DD）、note（字符串，商品或备注，'
                '没有就填空字符串）。看不清的字段填合理推测并在 note 里注明“识别不确定”。',
          },
          {
            'type': 'image_url',
            'image_url': {'url': 'data:image/jpeg;base64,$base64Jpeg'},
          },
        ],
      },
    ]);
  }
}
