import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/chat_repository.dart';
import '../../../../domain/models/chat.dart';

class ChatListViewModel extends ChangeNotifier {
  ChatListViewModel(this._repository) {
    _subscribe();
  }

  final ChatRepository _repository;
  StreamSubscription<List<Chat>>? _subscription;

  List<Chat>? _chats;
  List<Chat>? get chats => _chats;

  bool _failed = false;
  bool get failed => _failed;

  void retry() {
    _failed = false;
    notifyListeners();
    _subscribe();
  }

  Future<void> rename(Chat chat, String title) =>
      _repository.renameChat(chat.id, title);

  Future<void> delete(Chat chat) {
    _chats = _chats?.where((c) => c.id != chat.id).toList();
    notifyListeners();
    return _repository.deleteChat(chat.id);
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = _repository.watchChats().listen(
      (chats) {
        _chats = chats;
        _failed = false;
        notifyListeners();
      },
      onError: (Object _) {
        _failed = true;
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
