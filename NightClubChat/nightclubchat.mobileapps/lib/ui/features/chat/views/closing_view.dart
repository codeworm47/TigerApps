import 'package:material_ui/material_ui.dart';

import '../../../core/pill_button.dart';
import '../../../core/theme.dart';

class ClosingView extends StatelessWidget {
  const ClosingView({
    super.key,
    required this.onLeave,
    required this.onKeepChatting,
  });

  final VoidCallback onLeave;
  final VoidCallback onKeepChatting;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      'No hard feelings!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 54,
                        height: 1.05,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w700,
                        color: Palette.cream,
                        shadows: [Shadow(color: Palette.ember, blurRadius: 36)],
                      ),
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Thanks for being straight up.\nHave a great night.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: Palette.cream,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PillButton(
            label: 'Back to chats',
            style: PillStyle.primary,
            onPressed: onLeave,
          ),
          const SizedBox(height: 10),
          PillButton(
            label: 'Keep chatting',
            style: PillStyle.outlined,
            onPressed: onKeepChatting,
          ),
        ],
      ),
    );
  }
}
