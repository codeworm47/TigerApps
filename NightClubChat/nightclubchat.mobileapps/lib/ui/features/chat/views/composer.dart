import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/message.dart';
import '../../../core/pill_button.dart';
import '../../../core/theme.dart';

class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.side,
    required this.onSend,
    this.onSideChanged,
    this.autofocus = false,
    this.hint = 'Say something',
    this.showSendButton = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Side side;
  final VoidCallback onSend;
  final ValueChanged<Side>? onSideChanged;
  final bool autofocus;
  final String hint;
  final bool showSendButton;

  static const _counterThreshold = 150;

  @override
  Widget build(BuildContext context) {
    final onSideChanged = this.onSideChanged;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final length = controller.text.runes.length;
        final canSend = controller.text.trim().isNotEmpty;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onSideChanged != null)
              _SideSwitch(side: side, onChanged: onSideChanged),
            if (length >= _counterThreshold)
              Padding(
                padding: EdgeInsets.only(
                  right: showSendButton ? 72 : 20,
                  bottom: 6,
                ),
                child: Text(
                  '${Message.maxLength - length} left',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 14, color: Palette.gold),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [CodePointLimiter(Message.maxLength)],
                    onEditingComplete: () {},
                    onSubmitted: (_) => onSend(),
                    style: const TextStyle(fontSize: 20, height: 1.25),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: const TextStyle(color: Palette.muted),
                      filled: true,
                      fillColor: Palette.plumLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                      enabledBorder: _outline(const Color(0xFF8A5A80)),
                      focusedBorder: _outline(SpeakerLight.of(side).key),
                    ),
                  ),
                ),
                if (showSendButton) ...[
                  const SizedBox(width: 10),
                  AnimatedOpacity(
                    opacity: canSend ? 1 : 0.4,
                    duration: Motion.press,
                    child: Pressable(
                      semanticLabel: 'Send',
                      borderRadius: BorderRadius.circular(30),
                      onPressed: canSend ? onSend : null,
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Palette.hotPink, Palette.magenta],
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_upward_rounded,
                          size: 30,
                          color: Palette.cream,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  static OutlineInputBorder _outline(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(29),
    borderSide: BorderSide(color: color, width: 1.5),
  );
}

class _SideSwitch extends StatelessWidget {
  const _SideSwitch({required this.side, required this.onChanged});

  final Side side;
  final ValueChanged<Side> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (option, label) in const [
          (Side.them, 'They say'),
          (Side.me, 'I say'),
        ])
          Semantics(
            button: true,
            selected: option == side,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(option);
              },
              child: SizedBox(
                height: minTapTarget,
                child: Center(
                  child: AnimatedContainer(
                    duration: Motion.quick,
                    curve: Motion.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: option != side
                          ? Colors.transparent
                          : option == Side.me
                          ? Palette.magenta
                          : Palette.violetDeep,
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: option == side ? Palette.cream : Palette.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CodePointLimiter extends TextInputFormatter {
  CodePointLimiter(this.limit);

  final int limit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.runes.length <= limit) return newValue;
    if (oldValue.text.runes.length == limit) return oldValue;

    final kept = StringBuffer();
    var count = 0;
    for (final character in newValue.text.characters) {
      count += character.runes.length;
      if (count > limit) break;
      kept.write(character);
    }
    final text = kept.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
