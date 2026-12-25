import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../data/repositories/chat_repository.dart';
import '../../../../data/services/suggestions_client.dart';
import '../../../../domain/models/chat.dart';
import '../../../../domain/models/message.dart';

enum ChatMode { compose, reply, stage, closing }

sealed class SuggestionsState {
  const SuggestionsState();

  bool get nothingToSuggest => switch (this) {
    SuggestionsLoading() => false,
    SuggestionsReady(:final replies) => replies.isEmpty,
    SuggestionsFailed() => true,
  };
}

class SuggestionsLoading extends SuggestionsState {
  const SuggestionsLoading();
}

class SuggestionsReady extends SuggestionsState {
  const SuggestionsReady(this.replies);

  final List<String> replies;
}

class SuggestionsFailed extends SuggestionsState {
  const SuggestionsFailed();
}

class ChatViewModel extends ChangeNotifier {
  ChatViewModel({
    required ChatRepository repository,
    required this._suggestionsClient,
    String? chatId,
  }) : _repository = repository,
       _chatId = chatId ?? repository.newChatId(),
       _started = chatId != null,
       _loading = chatId != null {
    if (_started) _subscribe();
  }

  final ChatRepository _repository;
  final SuggestionsClient _suggestionsClient;
  final String _chatId;

  StreamSubscription<Chat?>? _chatSubscription;
  StreamSubscription<List<Message>>? _messagesSubscription;
  bool _disposed = false;

  bool _started;
  bool get started => _started;

  bool _loading;
  bool get loading => _loading;

  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  bool _saveFailed = false;
  bool get saveFailed => _saveFailed;

  Chat? _chat;
  Chat? get chat => _chat;

  List<Message> _stored = const [];
  final List<Message> _unconfirmed = [];
  List<Message> _messages = const [];
  List<Message> get messages => _messages;

  ChatMode _mode = ChatMode.compose;
  ChatMode get mode => _mode;

  SuggestionsState _suggestions = const SuggestionsLoading();
  SuggestionsState get suggestions => _suggestions;
  String? _suggestionsFor;

  bool get typingOnStage =>
      _mode == ChatMode.stage && _suggestions.nothingToSuggest;

  Side? _chosenSide;
  Side get composeSide => _chosenSide ?? _nextSide;

  Message? get latest {
    for (final message in _messages.reversed) {
      if (!message.isSystem) return message;
    }
    return null;
  }

  List<Message> get earlier {
    final current = latest;
    return current == null
        ? _messages
        : _messages.takeWhile((m) => m.id != current.id).toList();
  }

  bool get canShowLatest => _messages.isNotEmpty && !_messages.last.isSystem;

  Side get _nextSide => latest?.side.other ?? Side.me;

  void chooseSide(Side side) {
    _chosenSide = side;
    notifyListeners();
  }

  bool sendTyped(String text) {
    final canType =
        _mode == ChatMode.compose || _mode == ChatMode.reply || typingOnStage;
    return canType && _send(text, MessageSource.typed);
  }

  bool sendSuggestion(String text) {
    final state = _suggestions;
    if (_mode != ChatMode.stage ||
        state is! SuggestionsReady ||
        !state.replies.contains(text)) {
      return false;
    }
    return _send(text, MessageSource.suggestion);
  }

  void typeReply() {
    if (_mode != ChatMode.stage) return;
    _chosenSide = null;
    _setMode(ChatMode.reply);
  }

  void showLatest() {
    if (!canShowLatest) return;
    _chosenSide = null;
    _setMode(ChatMode.stage);
    if (_suggestionsFor != latest!.id) loadSuggestions();
  }

  void notInterested() {
    if (_mode != ChatMode.stage) return;
    _track(_repository.endChat(_chatId));
    _setMode(ChatMode.closing);
  }

  void keepChatting() {
    if (_mode != ChatMode.closing) return;
    _setMode(ChatMode.compose);
  }

  Future<void> rename(String title) => _repository.renameChat(_chatId, title);

  Future<void> loadSuggestions() async {
    final target = latest;
    if (target == null) return;
    _suggestionsFor = target.id;
    _suggestions = const SuggestionsLoading();
    notifyListeners();

    SuggestionsState result;
    try {
      result = SuggestionsReady(
        await _suggestionsClient.suggestReplies(_messages),
      );
    } on SuggestionsException {
      result = const SuggestionsFailed();
    }
    if (_disposed || _suggestionsFor != target.id) return;
    _suggestions = result;
    notifyListeners();
  }

  void saveFailureShown() => _saveFailed = false;

  void retryLoading() {
    _loadFailed = false;
    _loading = true;
    notifyListeners();
    _subscribe();
  }

  bool _send(String text, MessageSource source) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.runes.length > Message.maxLength) {
      return false;
    }
    final isNewChat = !_started;
    _started = true;
    _track(
      _repository.sendMessage(
        chatId: _chatId,
        isNewChat: isNewChat,
        text: trimmed,
        side: composeSide,
        source: source,
      ),
    );
    if (isNewChat) _subscribe();
    _chosenSide = null;
    _mode = ChatMode.stage;
    loadSuggestions();
    return true;
  }

  void _track(PendingMessage pending) {
    _unconfirmed.add(pending.message);
    _mergeMessages();
    pending.synced.catchError((Object _) {
      if (_disposed) return;
      _unconfirmed.remove(pending.message);
      _mergeMessages();
      _saveFailed = true;
      if (_chat == null) _started = false;
      if (_mode == ChatMode.stage && latest == null) _mode = ChatMode.compose;
      notifyListeners();
    });
  }

  void _mergeMessages() {
    final storedIds = {for (final m in _stored) m.id};
    _unconfirmed.removeWhere((m) => storedIds.contains(m.id));
    _messages = [..._stored, ..._unconfirmed];
  }

  void _setMode(ChatMode mode) {
    _mode = mode;
    notifyListeners();
  }

  void _subscribe() {
    _chatSubscription?.cancel();
    _messagesSubscription?.cancel();
    _chatSubscription = _repository.watchChat(_chatId).listen((chat) {
      _chat = chat;
      notifyListeners();
    }, onError: _onLoadError);
    _messagesSubscription = _repository.watchMessages(_chatId).listen((
      messages,
    ) {
      _stored = messages;
      _mergeMessages();
      _loading = false;
      notifyListeners();
    }, onError: _onLoadError);
  }

  void _onLoadError(Object _) {
    _loading = false;
    _loadFailed = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _chatSubscription?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }
}
