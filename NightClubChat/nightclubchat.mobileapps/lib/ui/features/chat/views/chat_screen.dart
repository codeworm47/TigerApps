import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/club_background.dart';
import '../../../core/pill_button.dart';
import '../../../core/rename_dialog.dart';
import '../../../core/theme.dart';
import '../view_models/chat_view_model.dart';
import 'closing_view.dart';
import 'composer.dart';
import 'message_bubble.dart';
import 'message_stage.dart';
import 'reply_options.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.createViewModel});

  final ChatViewModel Function() createViewModel;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _stageKey = ValueKey('stage');

  late final ChatViewModel _viewModel = widget.createViewModel()
    ..addListener(_onChange);
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _stageScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    unawaited(WakelockPlus.enable().catchError((_) {}));
  }

  @override
  void dispose() {
    unawaited(WakelockPlus.disable().catchError((_) {}));
    _viewModel
      ..removeListener(_onChange)
      ..dispose();
    _input.dispose();
    _inputFocus.dispose();
    _stageScroll.dispose();
    super.dispose();
  }

  void _onChange() {
    if (!_viewModel.saveFailed) return;
    _viewModel.saveFailureShown();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("That didn't save. It won't be in your history."),
      ),
    );
  }

  void _send() {
    if (!_viewModel.sendTyped(_input.text)) return;
    HapticFeedback.mediumImpact();
    _resetStage();
  }

  void _sendSuggestion(String text) {
    if (_viewModel.sendSuggestion(text)) _resetStage();
  }

  void _notInterested() {
    _viewModel.notInterested();
    _resetStage();
  }

  void _resetStage() {
    _input.clear();
    _inputFocus.unfocus();
    if (_stageScroll.hasClients) _stageScroll.jumpTo(0);
  }

  void _back() {
    if (_viewModel.mode == ChatMode.reply) {
      _inputFocus.unfocus();
      _viewModel.showLatest();
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _rename() async {
    final chat = _viewModel.chat;
    if (chat == null) return;
    final title = await showRenameDialog(context, chat.title);
    if (title != null) unawaited(_viewModel.rename(title).catchError((_) {}));
  }

  void _showEarlier(double viewport) {
    final target = -viewport * 0.75;
    _stageScroll.animateTo(
      target.clamp(_stageScroll.position.minScrollExtent, 0),
      duration: const Duration(milliseconds: 320),
      curve: Motion.easeOut,
    );
  }

  SpeakerLight get _light => switch (_viewModel.mode) {
    ChatMode.closing => SpeakerLight.farewell,
    ChatMode.stage => SpeakerLight.of(_viewModel.latest!.side),
    _ => SpeakerLight.of(_viewModel.composeSide),
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => PopScope(
        canPop: _viewModel.mode != ChatMode.reply,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: ClubBackground(
          light: _light,
          child: Scaffold(
            resizeToAvoidBottomInset:
                _viewModel.mode == ChatMode.compose ||
                _viewModel.mode == ChatMode.reply ||
                _viewModel.typingOnStage,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxContentWidth),
                  child: Column(
                    children: [
                      _Header(
                        title: _viewModel.chat?.title ?? 'New chat',
                        onBack: _back,
                        onRename: _viewModel.chat == null ? null : _rename,
                      ),
                      Expanded(child: _body()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_viewModel.loading) {
      return const Center(
        child: CircularProgressIndicator(color: Palette.gold),
      );
    }
    if (_viewModel.loadFailed) {
      return _LoadError(onRetry: _viewModel.retryLoading);
    }
    return switch (_viewModel.mode) {
      ChatMode.stage => _stage(),
      ChatMode.closing => ClosingView(
        onLeave: () => Navigator.pop(context),
        onKeepChatting: _viewModel.keepChatting,
      ),
      ChatMode.compose || ChatMode.reply => _compose(),
    };
  }

  Widget _stage() {
    final latest = _viewModel.latest!;
    final earlier = _viewModel.earlier;
    return LayoutBuilder(
      builder: (context, screen) => Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  _FadedEdges(
                    child: CustomScrollView(
                      controller: _stageScroll,
                      center: _stageKey,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverList.builder(
                          itemCount: earlier.length,
                          itemBuilder: (context, i) => MessageBubble(
                            message: earlier[earlier.length - 1 - i],
                          ),
                        ),
                        SliverToBoxAdapter(
                          key: _stageKey,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            excludeFromSemantics: true,
                            onTap: _inputFocus.unfocus,
                            child: MessageStage(
                              key: ValueKey(latest.id),
                              message: latest,
                              height: constraints.maxHeight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (earlier.isNotEmpty)
                    Align(
                      alignment: Alignment.topCenter,
                      child: _EarlierButton(
                        scroll: _stageScroll,
                        onPressed: () => _showEarlier(constraints.maxHeight),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screen.maxHeight * 0.68),
            child: SingleChildScrollView(
              reverse: _viewModel.typingOnStage,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: ReplyOptions(
                suggestions: _viewModel.suggestions,
                onSuggestion: _sendSuggestion,
                onRetry: _viewModel.loadSuggestions,
                onType: _viewModel.typeReply,
                onNotInterested: _notInterested,
                composer: Composer(
                  controller: _input,
                  focusNode: _inputFocus,
                  side: _viewModel.composeSide,
                  autofocus: true,
                  hint: ReplyOptions.typeLabel,
                  showSendButton: false,
                  onSend: _send,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compose() {
    final messages = _viewModel.messages;
    final replying = _viewModel.mode == ChatMode.reply;
    return Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? const _IceBreaker()
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, i) =>
                      MessageBubble(message: messages[messages.length - 1 - i]),
                ),
        ),
        if (!replying && _viewModel.canShowLatest)
          TextButton.icon(
            onPressed: _viewModel.showLatest,
            icon: const Icon(Icons.open_in_full_rounded, color: Palette.gold),
            label: const Text('Show last message big'),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Composer(
            controller: _input,
            focusNode: _inputFocus,
            side: _viewModel.composeSide,
            autofocus: replying || messages.isEmpty,
            onSend: _send,
            onSideChanged: replying || messages.isEmpty
                ? null
                : _viewModel.chooseSide,
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.onBack,
    required this.onRename,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final onRename = this.onRename;
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: onBack,
          constraints: const BoxConstraints.tightFor(
            width: minTapTarget,
            height: minTapTarget,
          ),
          icon: const Icon(Icons.arrow_back_rounded, color: Palette.cream),
        ),
        Expanded(
          child: Pressable(
            onPressed: onRename,
            child: SizedBox(
              height: minTapTarget,
              child: Center(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Palette.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: minTapTarget,
          child: onRename == null
              ? null
              : IconButton(
                  tooltip: 'Rename chat',
                  onPressed: onRename,
                  constraints: const BoxConstraints.tightFor(
                    width: minTapTarget,
                    height: minTapTarget,
                  ),
                  icon: const Icon(
                    Icons.edit_rounded,
                    size: 20,
                    color: Palette.muted,
                  ),
                ),
        ),
      ],
    );
  }
}

class _FadedEdges extends StatelessWidget {
  const _FadedEdges({required this.child});

  final Widget child;

  static const _fade = 20.0;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, _fade / bounds.height, 1 - _fade / bounds.height, 1],
        colors: const [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
      ).createShader(bounds),
      child: child,
    );
  }
}

class _EarlierButton extends StatelessWidget {
  const _EarlierButton({required this.scroll, required this.onPressed});

  final ScrollController scroll;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, child) {
        final atStage = !scroll.hasClients || scroll.offset.abs() < 24;
        return IgnorePointer(
          ignoring: !atStage,
          child: AnimatedOpacity(
            opacity: atStage ? 1 : 0,
            duration: Motion.quick,
            child: child,
          ),
        );
      },
      child: IconButton(
        tooltip: 'Earlier messages',
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(
          width: minTapTarget,
          height: minTapTarget,
        ),
        icon: const Icon(
          Icons.keyboard_arrow_up_rounded,
          size: 32,
          color: Palette.muted,
        ),
      ),
    );
  }
}

class _IceBreaker extends StatelessWidget {
  const _IceBreaker();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          children: [
            Text(
              'Break the ice',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 48,
                height: 1.05,
                letterSpacing: -0.5,
                fontWeight: FontWeight.w700,
                color: Palette.cream,
                shadows: [Shadow(color: Palette.hotPink, blurRadius: 32)],
              ),
            ),
            SizedBox(height: 14),
            Text(
              'Type it, send it,\nthen hand over your phone.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                height: 1.35,
                color: Palette.cream,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            "This chat didn't load.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          PillButton(label: 'Try again', onPressed: onRetry),
        ],
      ),
    );
  }
}
