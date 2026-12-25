import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightclubchat/data/repositories/chat_repository.dart';
import 'package:nightclubchat/domain/models/message.dart';
import 'package:nightclubchat/ui/core/theme.dart';
import 'package:nightclubchat/ui/features/chat_list/view_models/chat_list_view_model.dart';
import 'package:nightclubchat/ui/features/chat_list/views/chat_list_screen.dart';

void main() {
  late ChatRepository repository;
  late List<String?> opened;

  setUp(() {
    repository = ChatRepository(firestore: FakeFirebaseFirestore(), uid: 'u1');
    opened = [];
  });

  void addChat(String id, String text) => repository.sendMessage(
    chatId: id,
    isNewChat: true,
    text: text,
    side: Side.me,
    source: MessageSource.typed,
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> show(WidgetTester tester) async {
    final viewModel = ChatListViewModel(repository);
    addTearDown(viewModel.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ChatListScreen(
          viewModel: viewModel,
          openChat: (_, {chatId}) => opened.add(chatId),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('empty state invites a first chat', (tester) async {
    await show(tester);

    expect(find.text('Too loud to talk?'), findsOneWidget);
    await tester.tap(find.text('New chat'));
    expect(opened, [null]);
  });

  testWidgets('shows preview and ended badge, and opens on tap', (
    tester,
  ) async {
    addChat('c1', 'Dance with me?');
    addChat('c2', 'Nice shoes');
    repository.endChat('c2');
    await show(tester);

    expect(find.text('Dance with me?'), findsOneWidget);
    expect(find.text('Now'), findsNWidgets(2));
    expect(find.text('ended'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Dance with me?')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tester.tap(find.text('Dance with me?'));
    expect(opened, ['c1']);
  });

  testWidgets('swipe deletes only after confirming', (tester) async {
    addChat('c1', 'Dance with me?');
    await show(tester);

    await tester.drag(find.text('Dance with me?'), const Offset(-700, 0));
    await settle(tester);
    await tester.tap(find.text('Keep it'));
    await settle(tester);
    expect(find.text('Dance with me?'), findsOneWidget);

    await tester.drag(find.text('Dance with me?'), const Offset(-700, 0));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Dance with me?'), findsNothing);
    expect(find.text('Too loud to talk?'), findsOneWidget);
  });

  testWidgets('rename from the options sheet', (tester) async {
    addChat('c1', 'Dance with me?');
    await show(tester);

    await tester.tap(find.byTooltip('Chat options'));
    await settle(tester);
    await tester.tap(find.text('Rename'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Red dress');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);

    expect(find.text('Red dress'), findsOneWidget);
  });
}
