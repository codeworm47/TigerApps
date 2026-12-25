import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightclubchat/data/repositories/chat_repository.dart';
import 'package:nightclubchat/domain/models/chat.dart';
import 'package:nightclubchat/domain/models/message.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late ChatRepository repository;
  late DateTime now;

  setUp(() {
    now = DateTime(2026, 12, 26, 1, 42);
    firestore = FakeFirebaseFirestore();
    repository = ChatRepository(
      firestore: firestore,
      uid: 'u1',
      clock: () => now,
    );
  });

  Future<Message> send(
    String chatId,
    String text, {
    bool isNewChat = false,
    Side side = Side.me,
    MessageSource source = MessageSource.typed,
  }) async {
    final pending = repository.sendMessage(
      chatId: chatId,
      isNewChat: isNewChat,
      text: text,
      side: side,
      source: source,
    );
    await pending.synced;
    now = now.add(const Duration(minutes: 1));
    return pending.message;
  }

  test(
    'the first message creates the chat with the documented fields',
    () async {
      final sent = await send('c1', 'Hey you', isNewChat: true);

      final chat = await firestore.doc('users/u1/chats/c1').get();
      final time = Timestamp.fromDate(DateTime(2026, 12, 26, 1, 42));
      expect(chat.data(), {
        'title': 'Sat 01:42',
        'createdAt': time,
        'updatedAt': time,
        'status': 'active',
        'lastMessage': 'Hey you',
      });
      final stored = await firestore
          .doc('users/u1/chats/c1/messages/${sent.id}')
          .get();
      expect(stored.data(), {
        'text': 'Hey you',
        'side': 'me',
        'source': 'typed',
        'createdAt': time,
      });
    },
  );

  test('a reply updates activity but keeps title and start time', () async {
    await send('c1', 'Hey you', isNewChat: true);
    await repository.renameChat('c1', 'Red dress');
    await send(
      'c1',
      'Hey back',
      side: Side.them,
      source: MessageSource.suggestion,
    );

    final chat = (await repository.watchChat('c1').first)!;
    expect(chat.title, 'Red dress');
    expect(chat.createdAt, DateTime(2026, 12, 26, 1, 42));
    expect(chat.updatedAt, DateTime(2026, 12, 26, 1, 43));
    expect(chat.lastMessage, 'Hey back');

    final messages = await repository.watchMessages('c1').first;
    expect(messages.map((m) => (m.text, m.side, m.source)), [
      ('Hey you', Side.me, MessageSource.typed),
      ('Hey back', Side.them, MessageSource.suggestion),
    ]);
  });

  test('chats are listed newest activity first', () async {
    await send('old', 'one', isNewChat: true);
    await send('new', 'two', isNewChat: true);
    await send('old', 'three');

    final chats = await repository.watchChats().first;
    expect(chats.map((c) => c.id), ['old', 'new']);
  });

  test('ending adds a system message, and a new message reopens', () async {
    await send('c1', 'Hey you', isNewChat: true);
    await repository.endChat('c1').synced;

    expect((await repository.watchChat('c1').first)!.status, ChatStatus.ended);
    final last = (await repository.watchMessages('c1').first).last;
    expect(last.side, Side.system);
    expect(last.source, MessageSource.system);

    now = now.add(const Duration(minutes: 1));
    await send('c1', 'One more try?');
    expect((await repository.watchChat('c1').first)!.status, ChatStatus.active);
  });

  test(
    'deleting removes the chat and all its messages, nothing else',
    () async {
      await send('c1', 'Hey you', isNewChat: true);
      await send('c1', 'Hey back', side: Side.them);
      await send('c2', 'Other', isNewChat: true);

      await repository.deleteChat('c1');

      expect(await repository.watchChat('c1').first, isNull);
      expect(await repository.watchMessages('c1').first, isEmpty);
      expect(await repository.watchMessages('c2').first, hasLength(1));
    },
  );

  test('users only ever see their own chats', () async {
    await send('c1', 'Hey you', isNewChat: true);
    final other = ChatRepository(firestore: firestore, uid: 'u2');

    expect(await other.watchChats().first, isEmpty);
  });
}
