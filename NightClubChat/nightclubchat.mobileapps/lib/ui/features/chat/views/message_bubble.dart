import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/message.dart';
import '../../../core/theme.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final Message message;

  static const _corner = Radius.circular(22);
  static const _tail = Radius.circular(6);

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 32),
        child: Text(
          message.text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Palette.muted),
        ),
      );
    }

    final mine = message.side == Side.me;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.8,
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
            decoration: BoxDecoration(
              color: mine ? Palette.magenta : Palette.violetDeep,
              borderRadius: BorderRadius.only(
                topLeft: _corner,
                topRight: _corner,
                bottomLeft: mine ? _corner : _tail,
                bottomRight: mine ? _tail : _corner,
              ),
            ),
            child: Text(
              message.text,
              semanticsLabel: '${mine ? 'Me' : 'Them'}: ${message.text}',
              style: const TextStyle(
                fontSize: 18,
                height: 1.25,
                fontWeight: FontWeight.w500,
                color: Palette.cream,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
