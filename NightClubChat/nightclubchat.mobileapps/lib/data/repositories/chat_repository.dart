import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../../domain/models/chat.dart';
import '../../domain/models/message.dart';

typedef PendingMessage = ({Message message, Future<void> synced});

/// Write futures complete only once the server acknowledges them, which never
/// happens while offline. The UI must not await them.
class ChatRepository {
  ChatRepository({
    required FirebaseFirestore firestore,
    required String uid,
    this._clock = DateTime.now,
  }) : _firestore = firestore,
       _chats = firestore.collection('users').doc(uid).collection('chats');

  static const endedText = 'Not interested. No hard feelings!';
  static const _batchLimit = 400;

  final FirebaseFirestore _firestore;
  final CollectionReference<Map<String, dynamic>> _chats;
  final DateTime Function() _clock;

  Stream<List<Chat>> watchChats() => _chats
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(_chatFrom).toList());

  Stream<Chat?> watchChat(String chatId) => _chats
      .doc(chatId)
      .snapshots()
      .map((doc) => doc.exists ? _chatFrom(doc) : null);

  Stream<List<Message>> watchMessages(String chatId) =>
      _messages(chatId)
          .orderBy('createdAt')
          .snapshots()
          .map((s) => s.docs.map(_messageFrom).toList());

  String newChatId() => _chats.doc().id;

  PendingMessage sendMessage({
    required String chatId,
    required bool isNewChat,
    required String text,
    required Side side,
    required MessageSource source,
  }) => _append(
    chatId: chatId,
    isNewChat: isNewChat,
    text: text,
    side: side,
    source: source,
    status: ChatStatus.active,
  );

  PendingMessage endChat(String chatId) => _append(
    chatId: chatId,
    isNewChat: false,
    text: endedText,
    side: Side.system,
    source: MessageSource.system,
    status: ChatStatus.ended,
  );

  Future<void> renameChat(String chatId, String title) =>
      _chats.doc(chatId).update({'title': title});

  Future<void> deleteChat(String chatId) async {
    final cached = await _messages(chatId)
        .get(const GetOptions(source: Source.cache));
    final deleted = _deleteAll(cached.docs, alsoDelete: _chats.doc(chatId));
    unawaited(_deleteUncached(chatId).catchError((_) {}));
    return deleted;
  }

  Future<void> _deleteUncached(String chatId) async {
    final remaining = await _messages(chatId)
        .get(const GetOptions(source: Source.server));
    await _deleteAll(remaining.docs);
  }

  Future<void> _deleteAll(
    List<DocumentSnapshot> docs, {
    DocumentReference? alsoDelete,
  }) {
    final refs = [?alsoDelete, for (final doc in docs) doc.reference];
    final commits = <Future<void>>[];
    for (var i = 0; i < refs.length; i += _batchLimit) {
      final batch = _firestore.batch();
      refs.skip(i).take(_batchLimit).forEach(batch.delete);
      commits.add(batch.commit());
    }
    return Future.wait(commits);
  }

  PendingMessage _append({
    required String chatId,
    required bool isNewChat,
    required String text,
    required Side side,
    required MessageSource source,
    required ChatStatus status,
  }) {
    final now = _clock();
    final timestamp = Timestamp.fromDate(now);
    final chatRef = _chats.doc(chatId);
    final messageRef = _messages(chatId).doc();
    final activity = {
      'updatedAt': timestamp,
      'status': status.name,
      'lastMessage': text,
    };

    final batch = _firestore.batch();
    if (isNewChat) {
      batch.set(chatRef, {
        'title': DateFormat('EEE HH:mm').format(now),
        'createdAt': timestamp,
        ...activity,
      });
    } else {
      batch.update(chatRef, activity);
    }
    batch.set(messageRef, {
      'text': text,
      'side': side.name,
      'source': source.name,
      'createdAt': timestamp,
    });

    return (
      message: Message(
        id: messageRef.id,
        text: text,
        side: side,
        source: source,
        createdAt: now,
      ),
      synced: batch.commit(),
    );
  }

  CollectionReference<Map<String, dynamic>> _messages(String chatId) =>
      _chats.doc(chatId).collection('messages');

  Chat _chatFrom(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Chat(
      id: doc.id,
      title: data['title'] as String,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      status: ChatStatus.values.byName(data['status'] as String),
      lastMessage: data['lastMessage'] as String,
    );
  }

  Message _messageFrom(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Message(
      id: doc.id,
      text: data['text'] as String,
      side: Side.values.byName(data['side'] as String),
      source: MessageSource.values.byName(data['source'] as String),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }
}
