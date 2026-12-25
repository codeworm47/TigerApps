import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:nightclubchat/data/services/suggestions_client.dart';
import 'package:nightclubchat/domain/models/message.dart';

import '../support.dart';
@GenerateNiceMocks([MockSpec<http.Client>()])
import 'suggestions_client_test.mocks.dart';

void main() {
  late MockClient httpClient;
  late SuggestionsClient client;

  setUp(() {
    httpClient = MockClient();
    client = SuggestionsClient(
      httpClient: httpClient,
      apiUrl: 'https://api.test',
      appKey: 'secret',
      timeout: const Duration(milliseconds: 50),
    );
  });

  void respond(int status, String body) {
    when(
      httpClient.post(
        any,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).thenAnswer((_) async => http.Response.bytes(utf8.encode(body), status));
  }

  Map<String, dynamic> sentBody() {
    final body = verify(
      httpClient.post(
        any,
        headers: anyNamed('headers'),
        body: captureAnyNamed('body'),
      ),
    ).captured.single;
    return jsonDecode(body as String) as Map<String, dynamic>;
  }

  Matcher failsWith(String reason) => throwsA(
    isA<SuggestionsException>().having((e) => e.reason, 'reason', reason),
  );

  test('posts to /suggest with the app key and returns both replies', () async {
    respond(200, '{"suggestions": ["Só se for agora 😏", "Claro!"]}');

    final replies = await client.suggestReplies([message('Dança comigo?')]);

    expect(replies, ['Só se for agora 😏', 'Claro!']);
    final call = verify(
      httpClient.post(
        captureAny,
        headers: captureAnyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).captured;
    expect(call[0], Uri.parse('https://api.test/suggest'));
    expect(call[1], containsPair('X-App-Key', 'secret'));
    expect(call[1], containsPair('Content-Type', 'application/json'));
  });

  test('returns an empty list when nothing can be suggested', () async {
    respond(200, '{"suggestions": []}');

    expect(
      await client.suggestReplies([message("What's your name?")]),
      isEmpty,
    );
  });

  test('sends the latest message plus only the 6 before it', () async {
    respond(200, '{"suggestions": []}');
    final conversation = [
      for (var i = 0; i < 9; i++)
        message('m$i', side: i.isEven ? Side.me : Side.them),
    ];

    await client.suggestReplies(conversation);

    final body = sentBody();
    expect(body['message'], 'm8');
    expect(body['history'], [
      {'side': 'me', 'text': 'm2'},
      {'side': 'them', 'text': 'm3'},
      {'side': 'me', 'text': 'm4'},
      {'side': 'them', 'text': 'm5'},
      {'side': 'me', 'text': 'm6'},
      {'side': 'them', 'text': 'm7'},
    ]);
  });

  test('never sends system messages', () async {
    respond(200, '{"suggestions": []}');

    await client.suggestReplies([
      message('Hi'),
      message('ended', side: Side.system),
      message('Second try?'),
    ]);

    final body = sentBody();
    expect(body['message'], 'Second try?');
    expect(body['history'], [
      {'side': 'me', 'text': 'Hi'},
    ]);
  });

  for (final status in [400, 401, 429, 502]) {
    test('fails on HTTP $status', () {
      respond(status, '{"error": "nope"}');

      expect(
        client.suggestReplies([message('Hi')]),
        failsWith('status $status'),
      );
    });
  }

  for (final body in ['oops', '[]', '{}', '{"suggestions": [1, 2]}']) {
    test('fails on malformed body $body', () {
      respond(200, body);

      expect(
        client.suggestReplies([message('Hi')]),
        failsWith('malformed response'),
      );
    });
  }

  test('fails when the request times out', () {
    when(
      httpClient.post(
        any,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).thenAnswer((_) => Completer<http.Response>().future);

    expect(client.suggestReplies([message('Hi')]), failsWith('timeout'));
  });

  test('fails when offline', () {
    when(
      httpClient.post(
        any,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      ),
    ).thenThrow(http.ClientException('no route'));

    expect(
      client.suggestReplies([message('Hi')]),
      failsWith('network: ClientException'),
    );
  });

  test('gives up after 5 seconds by default', () {
    final standard = SuggestionsClient(
      httpClient: httpClient,
      apiUrl: 'https://api.test',
      appKey: 'secret',
    );

    expect(standard.timeout, const Duration(seconds: 5));
  });
}
