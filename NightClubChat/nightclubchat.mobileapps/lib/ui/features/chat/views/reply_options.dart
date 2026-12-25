import 'package:material_ui/material_ui.dart';

import '../../../core/pill_button.dart';
import '../../../core/theme.dart';
import '../view_models/chat_view_model.dart';

class ReplyOptions extends StatelessWidget {
  const ReplyOptions({
    super.key,
    required this.suggestions,
    required this.onSuggestion,
    required this.onRetry,
    required this.onType,
    required this.onNotInterested,
    required this.composer,
  });

  final SuggestionsState suggestions;
  final ValueChanged<String> onSuggestion;
  final VoidCallback onRetry;
  final VoidCallback onType;
  final VoidCallback onNotInterested;
  final Widget composer;

  static const typeLabel = 'Type YOUR answer!';
  static const _gap = SizedBox(height: 10);
  static const _groupGap = SizedBox(height: 28);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...switch (suggestions) {
          SuggestionsLoading() => const [
            _SuggestionShimmer(label: 'Finding replies'),
            _gap,
            _SuggestionShimmer(),
            _groupGap,
          ],
          SuggestionsReady(:final replies) => [
            for (final (i, reply) in replies.indexed) ...[
              if (i > 0) _gap,
              PillButton(
                label: reply,
                icon: Icons.auto_awesome,
                onPressed: () => onSuggestion(reply),
              ),
            ],
            if (replies.isNotEmpty) _groupGap,
          ],
          SuggestionsFailed() => [_RetryRow(onRetry: onRetry)],
        },
        if (suggestions.nothingToSuggest)
          composer
        else
          PillButton(
            label: typeLabel,
            style: PillStyle.outlined,
            fontSize: 23,
            onPressed: onType,
          ),
        _groupGap,
        PillButton(
          label: 'NOT interested',
          style: PillStyle.danger,
          onPressed: onNotInterested,
        ),
      ],
    );
  }
}

class _RetryRow extends StatelessWidget {
  const _RetryRow({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded, color: Palette.gold),
        label: const Text('No ideas came through. Retry'),
        style: TextButton.styleFrom(
          foregroundColor: Palette.muted,
          textStyle: const TextStyle(
            fontFamily: 'Fredoka',
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SuggestionShimmer extends StatefulWidget {
  const _SuggestionShimmer({this.label});

  final String? label;

  @override
  State<_SuggestionShimmer> createState() => _SuggestionShimmerState();
}

class _SuggestionShimmerState extends State<_SuggestionShimmer>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.value = 0.5;
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      child: AnimatedBuilder(
        animation: _sweep,
        builder: (context, _) {
          final x = _sweep.value * 4 - 2;
          return Container(
            key: const Key('suggestion-shimmer'),
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Palette.roseGold.withValues(alpha: 0.3),
              ),
              gradient: LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x + 1, 0),
                colors: const [
                  Palette.plumLight,
                  Color(0xFF7A2B66),
                  Palette.plumLight,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
