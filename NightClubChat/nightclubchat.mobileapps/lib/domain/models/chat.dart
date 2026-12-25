enum ChatStatus { active, ended }

class Chat {
  const Chat({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    required this.lastMessage,
  });

  static const maxTitleLength = 40;

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ChatStatus status;
  final String lastMessage;

  bool get isEnded => status == ChatStatus.ended;
}
