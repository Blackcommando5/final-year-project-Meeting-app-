import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:gmeeting/models/transcript_entry.dart';

class NvidiaAiService {
  static String get _apiKey => dotenv.env['NVIDIA_API_KEY'] ?? '';
  static const String _baseUrl =
      'https://integrate.api.nvidia.com/v1/chat/completions';
  static const String _model = 'meta/llama-3.3-70b-instruct';

  /// Call NVIDIA API with a system + user prompt and return parsed JSON.
  Future<Map<String, dynamic>> _callApi({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.3,
    int maxTokens = 2048,
  }) async {
    final response = await http.post(
      Uri.parse(_baseUrl),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_apiKey',
      },
      body: jsonEncode({
        'model': _model,
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {'role': 'user', 'content': userPrompt},
        ],
        'temperature': temperature,
        'max_tokens': maxTokens,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
          'NVIDIA API error: ${response.statusCode} ${response.body}');
    }

    final data = jsonDecode(response.body);
    final content = data['choices'][0]['message']['content'] as String;

    // Extract JSON from response (handle markdown code blocks)
    final jsonStr = _extractJson(content);
    return jsonDecode(jsonStr) as Map<String, dynamic>;
  }

  /// Extract JSON from a response that may be wrapped in markdown code blocks.
  String _extractJson(String content) {
    // Try to find JSON in code blocks first
    final codeBlockMatch =
        RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(content);
    if (codeBlockMatch != null) {
      return codeBlockMatch.group(1)!.trim();
    }
    // Otherwise try to find raw JSON
    final jsonMatch =
        RegExp(r'\{[\s\S]*\}').firstMatch(content);
    if (jsonMatch != null) {
      return jsonMatch.group(0)!;
    }
    return content;
  }

  // ─── Live Insights (called periodically during meeting) ──────────────────

  /// Generate a brief live summary + extract tasks from recent transcript.
  Future<LiveInsight> generateLiveInsight({
    required String meetingId,
    required String recentTranscript,
    required List<String> speakers,
    required int elapsedSeconds,
    String? previousSummary,
  }) async {
    final elapsedMin = (elapsedSeconds / 60).ceil();

    final systemPrompt =
        'You are a real-time meeting assistant. Analyze the ongoing meeting transcript and provide a brief live summary and extract any tasks or action items mentioned. Be concise — this updates live during the meeting. Always respond in valid JSON.';

