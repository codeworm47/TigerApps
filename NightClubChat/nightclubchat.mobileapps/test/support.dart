import 'package:nightclubchat/domain/models/message.dart';

var _nextId = 0;

Message message(String text, {Side side = Side.me}) => Message(
  id: 'm${_nextId++}',
  text: text,
  side: side,
  source: side == Side.system ? MessageSource.system : MessageSource.typed,
  createdAt: DateTime(2026, 12, 26, 1, 42),
);
