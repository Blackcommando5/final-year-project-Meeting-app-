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

    final userPrompt = '''
Meeting in progress ($elapsedMin min elapsed, ${speakers.length} participants: ${speakers.join(', ')}).

${previousSummary != null ? 'PREVIOUS SUMMARY:\n$previousSummary\n' : ''}
RECENT TRANSCRIPT:
$recentTranscript

Respond with this JSON:
{
  "live_summary": "A concise 1-3 sentence summary of what's being discussed RIGHT NOW.",
  "topics": ["topic 1", "topic 2"],
  "tasks": [
    {
      "task": "Description of the task or action item",
      "assignee": "Person name or 'Unassigned'",
      "priority": "high/medium/low"
    }
  ],
  "decisions": ["Any decisions made so far"]
}

Rules:
- Keep live_summary very brief (1-3 sentences)
- List 1-4 current topics
- Extract ALL tasks/action items mentioned, with assignees if stated
- List any decisions that were made
- If no tasks or decisions, return empty arrays
- Be factual, don't invent information
''';

    final json = await _callApi(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      temperature: 0.2,
      maxTokens: 1024,
    );

    final tasks = (json['tasks'] as List? ?? []).map((t) {
      final taskMap = t as Map<String, dynamic>;
      return ExtractedTask(
        task: taskMap['task'] ?? '',
        assignee: taskMap['assignee'] ?? 'Unassigned',
        priority: taskMap['priority'] ?? 'medium',
      );
    }).toList();

    return LiveInsight(
      meetingId: meetingId,
      liveSummary: json['live_summary'] ?? 'Meeting in progress...',
      topics: List<String>.from(json['topics'] ?? []),
      tasks: tasks,
      decisions: List<String>.from(json['decisions'] ?? []),
      elapsedSeconds: elapsedSeconds,
    );
  }

  // ─── Full Post-Meeting Summary ───────────────────────────────────────────

  /// Generate a comprehensive meeting summary after the meeting ends.
  Future<MeetingSummary> generateSummary({
    required String meetingId,
    required String transcript,
    required List<String> speakers,
    required int durationSeconds,
  }) async {
    final durationMin = (durationSeconds / 60).ceil();

    final systemPrompt =
        'You are a professional meeting summarizer. Analyze meeting transcripts and provide structured summaries with detailed task extraction. Always respond in valid JSON.';

    final userPrompt = '''
Analyze this completed meeting transcript ($durationMin minutes, ${speakers.length} participants: ${speakers.join(', ')}).

TRANSCRIPT:
$transcript

Respond with this JSON structure:
{
  "overall_summary": "A concise 2-4 sentence summary of the entire meeting.",
  "key_points": ["key point 1", "key point 2"],
  "action_items": [
    {
      "task": "Detailed description of the task",
      "assignee": "Person name or 'Unassigned'",
      "priority": "high/medium/low",
      "deadline": "Any mentioned deadline or 'Not specified'"
    }
  ],
  "decisions": ["Decision 1", "Decision 2"],
  "speaker_summaries": {
    "${speakers.isNotEmpty ? speakers.first : 'Speaker 1'}": "What this person mainly discussed/contributed"
  }
}

Rules:
- Keep overall_summary to 2-4 sentences max
- List 3-7 key points
- Extract ALL action items with assignees, priority, and deadlines if mentioned
- List all decisions made during the meeting
- For each speaker, write 1-2 sentences about their main contributions
- If no action items, return an empty array
- Be factual, don't invent information not in the transcript
''';

    final json = await _callApi(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      temperature: 0.3,
      maxTokens: 2048,
    );

    // Parse action items — handle both string and object formats
    final rawActions = json['action_items'] as List? ?? [];
    final actionItems = rawActions.map((item) {
      if (item is String) return item;
      if (item is Map<String, dynamic>) {
        final task = item['task'] ?? '';
        final assignee = item['assignee'] ?? 'Unassigned';
        final priority = item['priority'] ?? '';
        final deadline = item['deadline'] ?? '';
        final parts = <String>[task];
        if (assignee != 'Unassigned' && assignee.toString().isNotEmpty) {
          parts.add('(Assigned to: $assignee)');
        }
        if (priority.toString().isNotEmpty) {
          parts.add('[${priority.toString().toUpperCase()}]');
        }
        if (deadline != 'Not specified' && deadline.toString().isNotEmpty) {
          parts.add('Due: $deadline');
        }
        return parts.join(' ');
      }
      return item.toString();
    }).toList();

    return MeetingSummary(
      meetingId: meetingId,
      overallSummary: json['overall_summary'] ?? 'No summary available.',
      keyPoints: List<String>.from(json['key_points'] ?? []),
      actionItems: List<String>.from(actionItems),
      speakerSummaries:
          Map<String, String>.from(json['speaker_summaries'] ?? {}),
      durationSeconds: durationSeconds,
    );
  }
}

// ─── Live Insight Model ──────────────────────────────────────────────────────

class ExtractedTask {
  final String task;
  final String assignee;
  final String priority;

  ExtractedTask({
    required this.task,
    required this.assignee,
    this.priority = 'medium',
  });

  Map<String, dynamic> toMap() => {
        'task': task,
        'assignee': assignee,
        'priority': priority,
      };

  factory ExtractedTask.fromMap(Map<String, dynamic> map) => ExtractedTask(
        task: map['task'] ?? '',
        assignee: map['assignee'] ?? 'Unassigned',
        priority: map['priority'] ?? 'medium',
      );
}

class LiveInsight {
  final String meetingId;
  final String liveSummary;
  final List<String> topics;
  final List<ExtractedTask> tasks;
  final List<String> decisions;
  final int elapsedSeconds;
  final DateTime generatedAt;

  LiveInsight({
    required this.meetingId,
    required this.liveSummary,
    required this.topics,
    required this.tasks,
    required this.decisions,
    required this.elapsedSeconds,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'meetingId': meetingId,
        'liveSummary': liveSummary,
        'topics': topics,
        'tasks': tasks.map((t) => t.toMap()).toList(),
        'decisions': decisions,
        'elapsedSeconds': elapsedSeconds,
        'generatedAt': generatedAt.millisecondsSinceEpoch,
      };

  factory LiveInsight.fromMap(Map<String, dynamic> map) => LiveInsight(
        meetingId: map['meetingId'] ?? '',
        liveSummary: map['liveSummary'] ?? '',
        topics: List<String>.from(map['topics'] ?? []),
        tasks: (map['tasks'] as List? ?? [])
            .map((t) => ExtractedTask.fromMap(t as Map<String, dynamic>))
            .toList(),
        decisions: List<String>.from(map['decisions'] ?? []),
        elapsedSeconds: map['elapsedSeconds'] ?? 0,
        generatedAt:
            DateTime.fromMillisecondsSinceEpoch(map['generatedAt'] ?? 0),
      );
}
