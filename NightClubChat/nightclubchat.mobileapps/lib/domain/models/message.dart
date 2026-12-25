enum Side {
  me,
  them,
  system;

  Side get other => this == Side.me ? Side.them : Side.me;
}

enum MessageSource { typed, suggestion, system }

class Message {
  const Message({
    required this.id,
    required this.text,
    required this.side,
    required this.source,
    required this.createdAt,
  });

  static const maxLength = 200;

  final String id;
  final String text;
  final Side side;
  final MessageSource source;
  final DateTime createdAt;

  bool get isSystem => side == Side.system;
}
