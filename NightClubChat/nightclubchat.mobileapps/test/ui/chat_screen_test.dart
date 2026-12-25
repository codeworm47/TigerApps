import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:nightclubchat/data/repositories/chat_repository.dart';
import 'package:nightclubchat/data/services/suggestions_client.dart';
import 'package:nightclubchat/domain/models/chat.dart';
import 'package:nightclubchat/domain/models/message.dart';
import 'package:nightclubchat/ui/core/theme.dart';
import 'package:nightclubchat/ui/features/chat/view_models/chat_view_model.dart';
import 'package:nightclubchat/ui/features/chat/views/chat_screen.dart';
import 'package:nightclubchat/ui/features/chat/views/message_stage.dart';

@GenerateNiceMocks([MockSpec<SuggestionsClient>()])
import 'chat_screen_test.mocks.dart';

void main() {
  late ChatRepository repository;
  late MockSuggestionsClient suggestions;

  setUp(() {
    repository = ChatRepository(firestore: FakeFirebaseFirestore(), uid: 'u1');
    suggestions = MockSuggestionsClient();
    when(suggestions.suggestReplies(any))
        .thenAnswer((_) async => ['Only with you', 'Prove it']);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(WidgetTester tester, {String? chatId}) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ChatScreen(
                  createViewModel: () => ChatViewModel(
                    repository: repository,
                    suggestionsClient: suggestions,
                    chatId: chatId,
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    final send = find.bySemanticsLabel('Send');
    if (send.evaluate().isEmpty) {
      await tester.testTextInput.receiveAction(TextInputAction.send);
    } else {
      await tester.tap(send);
    }
    await settle(tester);
  }

  Finder onStage(String text) =>
      find.descendant(of: find.byType(MessageStage), matching: find.text(text));

  Future<List<Message>> stored() async {
    final chat = (await repository.watchChats().first).single;
    return repository.watchMessages(chat.id).first;
  }

  testWidgets('full flow: send, AI reply, own reply, NOT interested', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'Dance with me?');
    expect(onStage('Dance with me?'), findsOneWidget);

    await tester.tap(find.text('Only with you'));
    await settle(tester);
    expect(onStage('Only with you'), findsOneWidget);

    await tester.tap(find.text('Type YOUR answer!'));
    await settle(tester);
    await type(tester, 'Lead the way');
    expect(onStage('Lead the way'), findsOneWidget);

    await tester.tap(find.text('NOT interested'));
    await settle(tester);
    expect(find.text('No hard feelings!'), findsOneWidget);

    final messages = await tester.runAsync(stored);
    expect(messages!.map((m) => (m.side, m.source)), [
      (Side.me, MessageSource.typed),
      (Side.them, MessageSource.suggestion),
      (Side.me, MessageSource.typed),
      (Side.system, MessageSource.system),
    ]);
    final chats = await tester.runAsync(() => repository.watchChats().first);
    expect(chats!.single.status, ChatStatus.ended);

    await tester.tap(find.text('Keep chatting'));
    await settle(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('blank input cannot be sent and long input is capped', (
    tester,
  ) async {
    await open(tester);
    await type(tester, '   ');
    expect(find.byType(MessageStage), findsNothing);

    await tester.enterText(find.byType(TextField), '💖' * 250);
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text.runes.length, Message.maxLength);
  });

  testWidgets('a 200 character message stays at 40pt or more', (tester) async {
    await open(tester);
    final long = ('You light up this whole room ' * 7).substring(0, 199);
    await type(tester, long);

    final text = tester.widget<Text>(onStage(long.trim()));
    expect(text.style!.fontSize, greaterThanOrEqualTo(40));
    expect(find.text('NOT interested').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  void suggestNothing() =>
      when(suggestions.suggestReplies(any)).thenAnswer((_) async => []);

  void failToSuggest() =>
      when(suggestions.suggestReplies(any))
          .thenThrow(const SuggestionsException('timeout'));

  for (final (name, arrange) in [
    ('no suggestions', suggestNothing),
    ('a failed request', failToSuggest),
  ]) {
    testWidgets('$name opens typing with NOT interested in view', (
      tester,
    ) async {
      arrange();
      await open(tester);
      tester.view.physicalSize = const Size(1080, 1920);
      final long = ('You light up this whole room ' * 7).substring(0, 199);
      await type(tester, long);

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.bySemanticsLabel('Send'), findsNothing);

      tester.view.viewInsets = const FakeViewPadding(bottom: 840);
      await settle(tester);
      final notInterested = find.text('NOT interested');
      expect(notInterested.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(notInterested).dy, lessThan(360));
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(onStage(long.trim()), findsOneWidget);
      expect(tester.takeException(), isNull);

      await type(tester, 'My own words');
      expect(onStage('My own words'), findsOneWidget);
      final messages = await tester.runAsync(stored);
      expect(messages!.last.side, Side.them);
      expect(messages.last.source, MessageSource.typed);
    });
  }

  testWidgets('an unsent draft is not passed on to the other person', (
    tester,
  ) async {
    failToSuggest();
    await open(tester);
    await type(tester, 'Dance with me?');
    await tester.enterText(find.byType(TextField), 'Private draft');

    when(suggestions.suggestReplies(any))
        .thenAnswer((_) async => ['Only with you', 'Prove it']);
    await tester.tap(find.textContaining('Retry'));
    await settle(tester);
    suggestNothing();
    await tester.tap(find.text('Only with you'));
    await settle(tester);

    expect(onStage('Only with you'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('the message grows back once the keyboard is dismissed', (
    tester,
  ) async {
    suggestNothing();
    await open(tester);
    await type(tester, 'What is your name?');
    double size() =>
        tester.widget<Text>(onStage('What is your name?')).style!.fontSize!;
    final full = size();

    tester.view.viewInsets = const FakeViewPadding(bottom: 1000);
    await settle(tester);
    expect(size(), lessThan(full));

    await tester.tap(onStage('What is your name?'));
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isFalse);
    expect(size(), full);
  });

  testWidgets('retry reloads suggestions after a failure', (tester) async {
    failToSuggest();
    await open(tester);
    await type(tester, 'Dance with me?');
    expect(find.text('Only with you'), findsNothing);

    when(suggestions.suggestReplies(any))
        .thenAnswer((_) async => ['Only with you', 'Prove it']);
    await tester.tap(find.textContaining('Retry'));
    await settle(tester);
    expect(find.text('Only with you'), findsOneWidget);
  });

  testWidgets('replies for an older message never replace newer ones', (
    tester,
  ) async {
    final slow = Completer<List<String>>();
    when(suggestions.suggestReplies(any)).thenAnswer((_) => slow.future);
    await open(tester);
    await type(tester, 'First');
    await tester.tap(find.text('Type YOUR answer!'));
    await settle(tester);

    when(suggestions.suggestReplies(any))
        .thenAnswer((_) async => ['Fresh one', 'Fresh two']);
    await type(tester, 'Second');
    slow.complete(['Stale one', 'Stale two']);
    await settle(tester);

    expect(find.text('Fresh one'), findsOneWidget);
    expect(find.text('Stale one'), findsNothing);
  });

  testWidgets('back from typing returns to the message, not the list', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'Dance with me?');
    await tester.tap(find.text('Type YOUR answer!'));
    await settle(tester);
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);

    expect(onStage('Dance with me?'), findsOneWidget);
    verify(suggestions.suggestReplies(any)).called(1);
  });

  testWidgets('reopening shows history with me right and them left', (
    tester,
  ) async {
    for (final (i, (text, side)) in const [
      ('Hey', Side.me),
      ('Hey back', Side.them),
    ].indexed) {
      repository.sendMessage(
        chatId: 'c1',
        isNewChat: i == 0,
        text: text,
        side: side,
        source: MessageSource.typed,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    await open(tester, chatId: 'c1');

    final middle = tester.getCenter(find.byType(ChatScreen)).dx;
    expect(tester.getCenter(find.text('Hey')).dx, greaterThan(middle));
    expect(tester.getCenter(find.text('Hey back')).dx, lessThan(middle));

    await type(tester, 'Still here?');
    final messages = await tester.runAsync(stored);
    expect(messages!.last.side, Side.me);
    expect(onStage('Still here?'), findsOneWidget);
  });
}
