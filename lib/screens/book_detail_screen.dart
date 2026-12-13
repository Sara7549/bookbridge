import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/book.dart';
import '../providers/alert_provider.dart';
import '../widgets/book_cover.dart';

class BookDetailScreen extends StatelessWidget {
  const BookDetailScreen({super.key, required this.book});

  final Book book;

  Future<void> _notifyMe(BuildContext context) async {
    final provider = context.read<AlertProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.add(query: book.title, isbn: book.isbn);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Done. We will notify you when a copy of "${book.title}" is listed.'
            : (provider.error ?? 'Could not save the alert.')),
      ),
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open the link.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final facts = <String>[
      if (book.publisher != null) book.publisher!,
      if (book.publishedDate != null) book.publishedDate!,
      if (book.pageCount != null) '${book.pageCount} pages',
      if (book.language != null) book.language!.toUpperCase(),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Book details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookCover(url: book.thumbnailUrl, width: 110, height: 165),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(book.title, style: text.titleLarge),
                          if (book.subtitle != null) ...[
                            const SizedBox(height: 4),
                            Text(book.subtitle!, style: text.titleSmall),
                          ],
                          const SizedBox(height: 8),
                          Text(book.authorsText, style: text.bodyLarge),
                          if (book.isbn != null) ...[
                            const SizedBox(height: 8),
                            Text('ISBN ${book.isbn}', style: text.bodySmall),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (facts.isNotEmpty || book.categories.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in facts) Chip(label: Text(f)),
                      for (final c in book.categories) Chip(label: Text(c)),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Text('About this book', style: text.titleMedium),
                const SizedBox(height: 8),
                SelectableText(
                  book.description.isEmpty
                      ? 'No description is available for this book.'
                      : book.description,
                ),
                const SizedBox(height: 24),
                Text('Read or buy', style: text.titleMedium),
                const SizedBox(height: 8),
                if (book.hasPreview)
                  _LinkButton(
                    icon: Icons.chrome_reader_mode,
                    label: 'Preview on Google Books',
                    onPressed: () => _open(context, book.webReaderLink ?? book.previewLink!),
                  ),
                if (book.buyLink != null)
                  _LinkButton(
                    icon: Icons.shopping_cart_outlined,
                    label: 'View in a bookstore',
                    onPressed: () => _open(context, book.buyLink!),
                  ),
                if (book.infoLink != null)
                  _LinkButton(
                    icon: Icons.info_outline,
                    label: 'More details',
                    onPressed: () => _open(context, book.infoLink!),
                  ),
                if (!book.hasPreview && book.buyLink == null && book.infoLink == null)
                  const Text('No preview or purchase links are available for this book.'),
                const SizedBox(height: 8),
                Text(
                  'Links come from Google Books and do not guarantee that a copy is in stock.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 24),
                Text('Secondhand copies', style: text.titleMedium),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Notify me when a copy is listed'),
                  onPressed: () => _notifyMe(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(icon: Icon(icon), label: Text(label), onPressed: onPressed),
    );
  }
}
