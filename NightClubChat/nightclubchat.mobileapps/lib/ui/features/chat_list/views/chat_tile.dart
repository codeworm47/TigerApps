import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/chat.dart';
import '../../../core/theme.dart';

class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.chat,
    required this.time,
    required this.onOpen,
    required this.onMore,
    required this.confirmDelete,
    required this.onDelete,
  });

  final Chat chat;
  final String time;
  final VoidCallback onOpen;
  final VoidCallback onMore;
  final Future<bool> Function() confirmDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(chat.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => confirmDelete(),
      onDismissed: (_) => onDelete(),
      background: Container(
        color: Palette.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 28),
        child: const Icon(Icons.delete_rounded, color: Palette.cream, size: 28),
      ),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              chat.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                                color: Palette.cream,
                              ),
                            ),
                          ),
                          if (chat.isEnded) const _EndedBadge(),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        chat.lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          color: Palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  time,
                  style: const TextStyle(fontSize: 15, color: Palette.muted),
                ),
                IconButton(
                  tooltip: 'Chat options',
                  onPressed: onMore,
                  constraints: const BoxConstraints.tightFor(
                    width: minTapTarget,
                    height: minTapTarget,
                  ),
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: Palette.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EndedBadge extends StatelessWidget {
  const _EndedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 10),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.muted.withValues(alpha: 0.6)),
      ),
      child: const Text(
        'ended',
        style: TextStyle(fontSize: 13, color: Palette.muted),
      ),
    );
  }
}
