import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightclubchat/config.dart';
import 'package:nightclubchat/main.dart' as app;
import 'package:nightclubchat/ui/core/pill_button.dart';
import 'package:nightclubchat/ui/features/chat/views/message_stage.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full chat against the real backend and Firebase', (
    tester,
  ) async {
    expect(
      AppConfig.missing,
      isEmpty,
      reason: 'pass --dart-define-from-file=.env',
    );

    Future<void> waitFor(Finder finder, {int seconds = 10}) async {
      final deadline = DateTime.now().add(Duration(seconds: seconds));
      while (finder.evaluate().isEmpty) {
        if (DateTime.now().isAfter(deadline)) fail('Timed out: $finder');
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> tap(Finder finder) async {
      await waitFor(finder);
      await tester.tap(finder.first);
      await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> type(String text) async {
      await waitFor(find.byType(TextField));
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tap(find.bySemanticsLabel('Send'));
    }

    Finder onStage(String text) => find.descendant(
      of: find.byType(MessageStage),
      matching: find.text(text),
    );

    await app.main();
    await tap(find.text('New chat'));
    await type('Wanna dance with me?');
    await waitFor(onStage('Wanna dance with me?'));

    final suggestions = find.byIcon(Icons.auto_awesome);
    await waitFor(suggestions);
    expect(suggestions, findsNWidgets(2));
    final pill = find.ancestor(
      of: suggestions.first,
      matching: find.byType(PillButton),
    );
    final reply = tester.widget<PillButton>(pill).label;
    await tap(pill);
    await waitFor(onStage(reply));

    await tap(find.text('Type YOUR answer!'));
    await type("What's your name?");
    await waitFor(onStage("What's your name?"));
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('suggestion-shimmer')), findsNothing);
    expect(suggestions, findsNothing);
    expect(find.textContaining('Retry'), findsNothing);

    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );
    await tap(find.text('NOT interested'));
    await waitFor(find.text('No hard feelings!'));

    final chats = await FirebaseFirestore.instance
        .collection('users/${FirebaseAuth.instance.currentUser!.uid}/chats')
        .orderBy('updatedAt', descending: true)
        .limit(1)
        .get(const GetOptions(source: Source.server));
    expect(chats.docs.single['status'], 'ended');
    final messages = await chats.docs.single.reference
        .collection('messages')
        .orderBy('createdAt')
        .get(const GetOptions(source: Source.server));
    expect(messages.docs.map((m) => (m['side'], m['source'])), [
      ('me', 'typed'),
      ('them', 'suggestion'),
      ('me', 'typed'),
      ('system', 'system'),
    ]);

    await tap(find.text('Back to chats'));

    await waitFor(find.text('ended'));
    await tap(find.text('Not interested. No hard feelings!'));
    await waitFor(find.text('Wanna dance with me?'));
    expect(find.text(reply), findsOneWidget);
    expect(find.text("What's your name?"), findsOneWidget);

    await tap(find.byTooltip('Back'));
    final row = find.text('Not interested. No hard feelings!');
    final before = row.evaluate().length;
    await tap(find.byTooltip('Chat options'));
    await tap(find.text('Delete'));
    await tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pump(const Duration(seconds: 2));
    expect(row.evaluate().length, before - 1);
  });
}
