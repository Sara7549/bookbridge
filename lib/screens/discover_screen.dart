import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/book.dart';
import '../models/scan_result.dart';
import '../providers/books_provider.dart';
import '../routes.dart';
import '../widgets/book_cover.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  late final TextEditingController _ctrl;

  static const _suggestions = [
    'Atomic Habits',
    'Fantasy',
    'Data structures',
    'Agatha Christie',
    'Philosophy',
  ];

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: context.read<BooksProvider>().query);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _search(String value) {
    FocusScope.of(context).unfocus();
    context.read<BooksProvider>().search(value);
  }

  /// Scan a barcode or a cover. The book you pick is searched for and its
  /// detail page opens straight away.
  Future<void> _scan() async {
    final result = await Navigator.pushNamed(context, AppRoutes.scanBook);
    if (result is! ScanResult || !mounted) return;
    final book = result.book;

    _ctrl.text = book.title;
    setState(() {});
    context.read<BooksProvider>().search(book.title); // results are there when you come back
    Navigator.pushNamed(context, AppRoutes.bookDetail, arguments: book);
  }

  void _searchFor(String value) {
    _ctrl.text = value;
    _search(value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final books = context.watch<BooksProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Discover')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _ctrl,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by title, author or keyword',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_ctrl.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _ctrl.clear();
                          setState(() {});
                        },
                      ),
                    IconButton(
                      tooltip: 'Scan a barcode or cover',
                      icon: const Icon(Icons.qr_code_scanner),
                      onPressed: _scan,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'any', label: Text('Any language')),
                  ButtonSegment(value: 'en', label: Text('English')),
                  ButtonSegment(value: 'ar', label: Text('Arabic')),
                ],
                selected: {books.language ?? 'any'},
                onSelectionChanged: (s) =>
                    books.setLanguage(s.first == 'any' ? null : s.first),
              ),
            ),
          ),
          Expanded(child: _buildContent(books)),
        ],
      ),
    );
  }

  Widget _buildContent(BooksProvider books) {
    if (books.isLoading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    if (books.error != null) {
      return _Message(
        icon: Icons.cloud_off,
        text: books.error!,
        actionLabel: 'Try again',
        onAction: () => books.search(books.query),
      );
    }

    if (!books.hasSearched) return _buildStart(books);

    if (books.results.isEmpty) {
      return _Message(
        icon: Icons.search_off,
        text: 'No books found for "${books.query}". Try another title or author.',
      );
    }

    // One column on phones, more columns on wide screens and in landscape.
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 460,
        mainAxisExtent: 140,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: books.results.length,
      itemBuilder: (context, i) {
        final book = books.results[i];
        return _BookCard(key: ValueKey(book.id), book: book);
      },
    );
  }

  Widget _buildStart(BooksProvider books) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (books.recentSearches.isNotEmpty) ...[
          Text('Recent searches', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in books.recentSearches)
                InputChip(
                  label: Text(q),
                  onPressed: () => _searchFor(q),
                  onDeleted: () => books.removeRecent(q),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        Text('Try searching for', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _suggestions)
              ActionChip(label: Text(s), onPressed: () => _searchFor(s)),
          ],
        ),
      ],
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({super.key, required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.bookDetail, arguments: book),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BookCover(url: book.thumbnailUrl, width: 70, height: 110),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                    const SizedBox(height: 4),
                    Text(book.authorsText,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                    if (book.categories.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(book.categories.first,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.actionLabel, this.onAction});

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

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
          ],
        ),
      ),
    );
  }
}
