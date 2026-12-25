import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightclubchat/ui/core/pill_button.dart';
import 'package:nightclubchat/ui/core/theme.dart';
import 'package:nightclubchat/ui/features/chat/view_models/chat_view_model.dart';
import 'package:nightclubchat/ui/features/chat/views/reply_options.dart';

void main() {
  late List<String> events;

  setUp(() => events = []);

  Future<void> show(WidgetTester tester, SuggestionsState state) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: ReplyOptions(
              suggestions: state,
              onSuggestion: (text) => events.add('suggestion:$text'),
              onRetry: () => events.add('retry'),
              onType: () => events.add('type'),
              onNotInterested: () => events.add('not interested'),
              composer: const Text('composer'),
            ),
          ),
        ),
      );

  final shimmer = find.byKey(const Key('suggestion-shimmer'));
  final retry = find.textContaining('Retry');

  Future<void> expectFixedOptionsWork(WidgetTester tester) async {
    events.clear();
    await tester.tap(find.text('Type YOUR answer!'));
    await tester.tap(find.text('NOT interested'));
    expect(events, ['type', 'not interested']);
  }

  testWidgets('loading: two shimmers, options 3 and 4 usable', (tester) async {
    await show(tester, const SuggestionsLoading());

    expect(shimmer, findsNWidgets(2));
    expect(retry, findsNothing);
    await expectFixedOptionsWork(tester);
  });

  testWidgets('two suggestions: both can be sent', (tester) async {
    await show(tester, const SuggestionsReady(['Only with you', 'Prove it']));

    expect(shimmer, findsNothing);
    expect(find.byIcon(Icons.auto_awesome), findsNWidgets(2));
    await tester.tap(find.text('Only with you'));
    await tester.tap(find.text('Prove it'));
    expect(events, ['suggestion:Only with you', 'suggestion:Prove it']);
    await expectFixedOptionsWork(tester);
  });

  Future<void> expectTypingIsOpen(WidgetTester tester) async {
    expect(shimmer, findsNothing);
    expect(find.text('composer'), findsOneWidget);
    expect(find.text('Type YOUR answer!'), findsNothing);
    expect(find.byType(PillButton), findsOneWidget);
    events.clear();
    await tester.tap(find.text('NOT interested'));
    expect(events, ['not interested']);
  }

  testWidgets('empty: typing is open next to NOT interested, no retry', (
    tester,
  ) async {
    await show(tester, const SuggestionsReady([]));

    expect(retry, findsNothing);
    await expectTypingIsOpen(tester);
  });

  testWidgets('error: typing is open next to NOT interested, with retry', (
    tester,
  ) async {
    await show(tester, const SuggestionsFailed());

    await tester.tap(retry);
    expect(events, ['retry']);
    await expectTypingIsOpen(tester);
  });

  testWidgets(
    'own answer and NOT interested are set apart from the options above',
    (tester) async {
      await show(tester, const SuggestionsReady(['Only with you', 'Prove it']));

      double gap(Finder above, Finder below) =>
          tester.getTopLeft(below).dy - tester.getBottomLeft(above).dy;
      final pills = find.byType(PillButton);
      final betweenSuggestions = gap(pills.at(0), pills.at(1));
      expect(
        gap(pills.at(1), pills.at(2)),
        greaterThan(2 * betweenSuggestions),
      );
      expect(
        gap(pills.at(2), pills.at(3)),
        greaterThan(2 * betweenSuggestions),
      );
    },
  );

  testWidgets('every option is at least 56pt tall and labelled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester, const SuggestionsReady(['Only with you', 'Prove it']));

    for (final pill in find.byType(PillButton).evaluate()) {
      expect(pill.size!.height, greaterThanOrEqualTo(56));
    }
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
