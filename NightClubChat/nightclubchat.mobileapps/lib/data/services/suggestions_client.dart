import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/message.dart';

class SuggestionsException implements Exception {
  const SuggestionsException(this.reason);

  final String reason;

  @override
  String toString() => 'SuggestionsException: $reason';
}

class SuggestionsClient {
  SuggestionsClient({
    required http.Client httpClient,
    required String apiUrl,
    required this._appKey,
    this.timeout = const Duration(seconds: 5),
  }) : _http = httpClient,
       _endpoint = Uri.parse('$apiUrl/suggest');

  static const maxHistory = 6;
  static const maxSuggestions = 2;

  final http.Client _http;
  final Uri _endpoint;
  final String _appKey;
  final Duration timeout;

  Future<List<String>> suggestReplies(List<Message> conversation) async {
    final spoken = conversation.where((m) => !m.isSystem).toList();
    if (spoken.isEmpty) return const [];

    final latest = spoken.removeLast();
    final history = spoken.length > maxHistory
        ? spoken.sublist(spoken.length - maxHistory)
        : spoken;

    final http.Response response;
    try {
      response = await _http
          .post(
            _endpoint,
            headers: {'Content-Type': 'application/json', 'X-App-Key': _appKey},
            body: jsonEncode({
              'message': latest.text,
              'history': [
                for (final m in history) {'side': m.side.name, 'text': m.text},
              ],
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const SuggestionsException('timeout');
    } on Exception catch (e) {
      throw SuggestionsException('network: ${e.runtimeType}');
    }

    if (response.statusCode != 200) {
      throw SuggestionsException('status ${response.statusCode}');
    }
    return _parse(response.bodyBytes);
  }

  List<String> _parse(List<int> body) {
    try {
      final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
      return (json['suggestions'] as List<dynamic>)
          .cast<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .take(maxSuggestions)
          .toList();
    } on FormatException {
      throw const SuggestionsException('malformed response');
    } on TypeError {
      throw const SuggestionsException('malformed response');
    }
  }
}
