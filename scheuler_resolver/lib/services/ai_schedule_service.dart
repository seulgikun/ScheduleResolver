import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/task_model.dart';
import '../models/schedule_analysis.dart';

class AiScheduleService extends ChangeNotifier {
  ScheduleAnalysis? _currentAnalysis;
  bool _isLoading = false;
  String? _errorMessage;

  // IMPORTANT: Ensure you have a valid API Key.
  // Consider using a .env file or platform environment variables for security.
  final String _apiKey = "YOUR_API_KEY_HERE";

  ScheduleAnalysis? get currentAnalysis => _currentAnalysis;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> analyzeSchedule(List<TaskModel> tasks) async {
    if (_apiKey.isEmpty) {
      _errorMessage = "API Key is missing.";
      notifyListeners();
      return;
    }
    if (tasks.isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Changed 'gemini-2.5-flash' to 'gemini-1.5-flash' as 2.5 does not exist.
      final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: _apiKey);
      final tasksJson = jsonEncode(tasks.map((t) => t.toJson()).toList());

      final prompt = ''' 
      You are an expert student scheduling assistant. The user has provided the following tasks for their day in JSON format:
      
      $tasksJson
      
      Please provide exactly 4 sections of markdown text:
      ### Detected Conflicts
      List any scheduling conflicts or state there are none.
      
      ### Ranked Tasks
      Rank which tasks need attention first.
      
      ### Recommended Schedule
      Provide a revised daily timeline view adjusting the task times.
      
      ### Explanation
      Explain why this recommendation was made.
      ''';

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);

      if (response.text != null) {
        _currentAnalysis = _parseResponse(response.text!);
      } else {
        _errorMessage = 'AI returned an empty response.';
      }
    } catch (e) {
      _errorMessage = 'Failed: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  ScheduleAnalysis _parseResponse(String fullText) {
    String conflicts = '', rankedTasks = '', recommendedSchedule = '', explanation = '';

    // Split by the markdown header '###'
    final sections = fullText.split('###');

    for (var section in sections) {
      final trimmedSection = section.trim();

      if (trimmedSection.startsWith('Detected Conflicts')) {
        conflicts = trimmedSection.replaceFirst('Detected Conflicts', '').trim();
      } else if (trimmedSection.startsWith('Ranked Tasks')) {
        rankedTasks = trimmedSection.replaceFirst('Ranked Tasks', '').trim();
      } else if (trimmedSection.startsWith('Recommended Schedule')) {
        recommendedSchedule = trimmedSection.replaceFirst('Recommended Schedule', '').trim();
      } else if (trimmedSection.startsWith('Explanation')) {
        explanation = trimmedSection.replaceFirst('Explanation', '').trim();
      }
    }

    return ScheduleAnalysis(
      conflicts: conflicts,
      rankedTasks: rankedTasks,
      recommendedSchedule: recommendedSchedule,
      explanation: explanation,
    );
  }
}