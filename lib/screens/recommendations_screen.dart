import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../models/recommendation.dart';
import '../providers/books_provider.dart';
import '../providers/recommendation_provider.dart';
import '../routes.dart';
import '../utils/listing_match.dart';
import '../widgets/book_cover.dart';

class RecommendationsScreen extends StatelessWidget {
  const RecommendationsScreen({super.key});

  Future<void> _editInterests(BuildContext context) async {
    final provider = context.read<RecommendationProvider>();
    final recent = context.read<BooksProvider>().recentSearches;

    final result = await showModalBottomSheet<_Interests>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _InterestsSheet(genres: provider.genres, about: provider.about),
    );
    if (result == null) return;
    await provider.saveInterests(result.genres, result.about);
    provider.refresh(recent);
  }

  @override
  Widget build(BuildContext context) {
    final rec = context.watch<RecommendationProvider>();
    final recent = context.read<BooksProvider>().recentSearches;

    return Scaffold(
      appBar: AppBar(
        title: const Text('For you'),
        actions: [
          IconButton(
            tooltip: 'Your interests',
            icon: const Icon(Icons.tune),
            onPressed: () => _editInterests(context),
          ),
          IconButton(
            tooltip: 'Get new suggestions',
            icon: const Icon(Icons.refresh),
            onPressed: rec.isLoading ? null : () => rec.refresh(recent),
          ),
        ],
      ),
      body: _body(context, rec, recent),
    );
  }

  Widget _body(BuildContext context, RecommendationProvider rec, List<String> recent) {
    if (!rec.isAvailable) {
      return const _Message(
        icon: Icons.key_off_outlined,
        text: 'Recommendations use Gemini AI. Add GEMINI_API_KEY to the .env file to turn them on.',
      );
    }

    if (rec.items.isEmpty && rec.isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator.adaptive(),
            SizedBox(height: 12),
            Text('Finding books you might like...'),
          ],
        ),
      );
    }

    if (rec.items.isEmpty) {
      final hasBasis = rec.hasInterests || recent.isNotEmpty;
      return _Message(
        icon: Icons.auto_awesome,
        text: rec.error ??
            (hasBasis
                ? 'Ready when you are. Suggestions use your interests and recent searches.'
                : 'Tell us what you like to read and Gemini will suggest books for you.'),
        actionLabel: hasBasis ? 'Get suggestions' : 'Choose interests',
        onAction: hasBasis ? () => rec.refresh(recent) : () => _editInterests(context),
        secondaryLabel: hasBasis ? 'Change interests' : null,
        onSecondary: () => _editInterests(context),
      );
    }

    final feed = context.watch<ListingsFeed>();
    final basis = [
      if (rec.genres.isNotEmpty) rec.genres.join(', '),
      if (rec.about.isNotEmpty) '"${rec.about}"',
      if (recent.isNotEmpty) 'your recent searches',
    ].join(' and ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (rec.isLoading) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Based on $basis. Your interests and recent searches are sent to Gemini to pick these.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (rec.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(rec.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        for (final r in rec.items)
          _RecommendationCard(
            key: ValueKey(r.book.id),
            recommendation: r,
            listedCount: feed.items.where((l) => listingMatchesBook(l, r.book)).length,
          ),
      ],
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({super.key, required this.recommendation, required this.listedCount});

  final Recommendation recommendation;
  final int listedCount;

  @override
  Widget build(BuildContext context) {
    final book = recommendation.book;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.bookDetail, arguments: book),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BookCover(url: book.thumbnailUrl, width: 64, height: 96),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                    Text(book.authorsText,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                    if (recommendation.reason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        recommendation.reason,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ],
                    if (listedCount > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.storefront, size: 16, color: scheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            listedCount == 1 ? '1 copy listed secondhand' : '$listedCount copies listed secondhand',
                            style: text.labelMedium?.copyWith(color: scheme.primary),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Interests {
  const _Interests(this.genres, this.about);

  final Set<String> genres;
  final String about;
}

class _InterestsSheet extends StatefulWidget {
  const _InterestsSheet({required this.genres, required this.about});

  final Set<String> genres;
  final String about;

  @override
  State<_InterestsSheet> createState() => _InterestsSheetState();
}

class _InterestsSheetState extends State<_InterestsSheet> {
  late final Set<String> _genres = {...widget.genres};
  late final TextEditingController _about = TextEditingController(text: widget.about);

  @override
  void dispose() {
    _about.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom; // keep above the keyboard

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What do you like to read?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in RecommendationProvider.allGenres)
                FilterChip(
                  label: Text(g),
                  selected: _genres.contains(g),
                  onSelected: (on) => setState(() => on ? _genres.add(g) : _genres.remove(g)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _about,
            maxLength: 300,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Anything else? (favourite authors or books, moods)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _Interests(_genres, _about.text)),
              child: const Text('Save and get suggestions'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
            if (secondaryLabel != null)
              TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ),
      ),
    );
  }
}
