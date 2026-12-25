import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/repositories/chat_repository.dart';
import 'data/services/auth_service.dart';
import 'data/services/suggestions_client.dart';
import 'ui/core/club_background.dart';
import 'ui/core/pill_button.dart';
import 'ui/core/theme.dart';
import 'ui/features/chat/view_models/chat_view_model.dart';
import 'ui/features/chat/views/chat_screen.dart';
import 'ui/features/chat_list/view_models/chat_list_view_model.dart';
import 'ui/features/chat_list/views/chat_list_screen.dart';

class NightClubChatApp extends StatelessWidget {
  const NightClubChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => AuthService(FirebaseAuth.instance)),
        Provider(
          create: (_) => http.Client(),
          dispose: (_, client) => client.close(),
        ),
        Provider(
          create: (context) => SuggestionsClient(
            httpClient: context.read<http.Client>(),
            apiUrl: AppConfig.apiUrl,
            appKey: AppConfig.appKey,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'NightClubChat',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemBars,
          child: child!,
        ),
        home: const _Home(),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late Future<ChatRepository> _repository = _open();
  ChatListViewModel? _chatList;

  Future<ChatRepository> _open() async {
    final uid = await context.read<AuthService>().signInSilently();
    final repository = ChatRepository(
      firestore: FirebaseFirestore.instance,
      uid: uid,
    );
    _chatList = ChatListViewModel(repository);
    return repository;
  }

  void _openChat(
    BuildContext context,
    ChatRepository repository, {
    String? chatId,
  }) {
    final suggestionsClient = context.read<SuggestionsClient>();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          createViewModel: () => ChatViewModel(
            repository: repository,
            suggestionsClient: suggestionsClient,
            chatId: chatId,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _chatList?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _repository,
      builder: (context, snapshot) {
        final repository = snapshot.data;
        if (repository != null) {
          return ChatListScreen(
            viewModel: _chatList!,
            openChat: (context, {chatId}) =>
                _openChat(context, repository, chatId: chatId),
          );
        }
        return ClubBackground(
          intensity: 0.55,
          particles: false,
          child: Scaffold(
            body: snapshot.hasError
                ? _SignInError(
                    onRetry: () => setState(() => _repository = _open()),
                  )
                : null,
          ),
        );
      },
    );
  }
}

class _SignInError extends StatelessWidget {
  const _SignInError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Get online once to start',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            const Text(
              'The first launch needs a connection. After that your chats '
              'work offline.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 19, height: 1.35),
            ),
            const SizedBox(height: 24),
            PillButton(label: 'Try again', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
