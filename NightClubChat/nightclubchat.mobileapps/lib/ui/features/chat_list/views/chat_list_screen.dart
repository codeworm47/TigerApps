import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/chat.dart';
import '../../../core/club_background.dart';
import '../../../core/pill_button.dart';
import '../../../core/relative_time.dart';
import '../../../core/rename_dialog.dart';
import '../../../core/theme.dart';
import '../view_models/chat_list_view_model.dart';
import 'chat_tile.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({
    super.key,
    required this.viewModel,
    required this.openChat,
  });

  final ChatListViewModel viewModel;
  final void Function(BuildContext context, {String? chatId}) openChat;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late final Timer _clock = Timer.periodic(
    const Duration(seconds: 30),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _notSaved(Object _) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("That change didn't save. Try again.")),
    );
  }

  Future<bool> _confirmDelete(Chat chat) async {
    unawaited(HapticFeedback.mediumImpact());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this chat?'),
        content: Text(
          '"${chat.title}" and its messages will be gone for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: Palette.red,
              foregroundColor: Palette.cream,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _delete(Chat chat) =>
      unawaited(widget.viewModel.delete(chat).catchError(_notSaved));

  Future<void> _showOptions(Chat chat) async {
    final action = await showModalBottomSheet<_ChatAction>(
      context: context,
      backgroundColor: Palette.plumLight,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            for (final action in _ChatAction.values)
              ListTile(
                minTileHeight: 64,
                contentPadding: const EdgeInsets.symmetric(horizontal: 28),
                leading: Icon(action.icon, color: Palette.cream),
                title: Text(action.label, style: const TextStyle(fontSize: 20)),
                onTap: () => Navigator.pop(context, action),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _ChatAction.rename:
        final title = await showRenameDialog(context, chat.title);
        if (title != null) {
          unawaited(widget.viewModel.rename(chat, title).catchError(_notSaved));
        }
      case _ChatAction.delete:
        if (await _confirmDelete(chat)) _delete(chat);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClubBackground(
      intensity: 0.55,
      particles: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxContentWidth),
              child: ListenableBuilder(
                listenable: widget.viewModel,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(24, 20, 24, 12),
                      child: Text(
                        'Chats',
                        style: TextStyle(
                          fontSize: 40,
                          height: 1.1,
                          letterSpacing: -0.5,
                          fontWeight: FontWeight.w700,
                          color: Palette.cream,
                        ),
                      ),
                    ),
                    Expanded(child: _content()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: PillButton(
                        label: 'New chat',
                        icon: Icons.add_rounded,
                        style: PillStyle.primary,
                        onPressed: () => widget.openChat(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    if (widget.viewModel.failed) {
      return _Notice(
        title: "Your chats didn't load",
        action: PillButton(
          label: 'Try again',
          onPressed: widget.viewModel.retry,
        ),
      );
    }
    final chats = widget.viewModel.chats;
    if (chats == null) {
      return const Center(
        child: CircularProgressIndicator(color: Palette.gold),
      );
    }
    if (chats.isEmpty) {
      return const _Notice(
        title: 'Too loud to talk?',
        body: 'Start a chat, type your line and pass the phone.',
      );
    }
    final now = DateTime.now();
    return ListView.builder(
      itemCount: chats.length,
      itemBuilder: (context, i) {
        final chat = chats[i];
        return ChatTile(
          key: ValueKey(chat.id),
          chat: chat,
          time: relativeTime(chat.updatedAt, now),
          onOpen: () => widget.openChat(context, chatId: chat.id),
          onMore: () => _showOptions(chat),
          confirmDelete: () => _confirmDelete(chat),
          onDelete: () => _delete(chat),
        );
      },
    );
  }
}

enum _ChatAction {
  rename('Rename', Icons.edit_rounded),
  delete('Delete', Icons.delete_rounded);

  const _ChatAction(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _Notice extends StatelessWidget {
  const _Notice({required this.title, this.body, this.action});

  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final body = this.body;
    final action = this.action;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 32,
                height: 1.1,
                fontWeight: FontWeight.w600,
                color: Palette.cream,
              ),
            ),
            if (body != null) ...[
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.35,
                  color: Palette.cream,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action],
          ],
        ),
      ),
    );
  }
}
