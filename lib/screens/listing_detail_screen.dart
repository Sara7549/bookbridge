import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../models/reservation.dart';
import '../providers/listing_provider.dart';
import '../providers/reservation_provider.dart';
import '../routes.dart';
import '../services/image_upload_service.dart';
import '../services/listing_service.dart';
import '../services/reservation_service.dart';

Future<bool> _confirm(BuildContext context, String title, String message, String action) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return result ?? false;
}

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.listingId});

  final String listingId;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  late final Stream<Listing?> _stream;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // One live stream for this listing: status changes show up instantly.
    _stream = context.read<ListingService>().watchListing(widget.listingId);
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<User?>()?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Listing')),
      body: StreamBuilder<Listing?>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load this listing.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          final l = snapshot.data;
          if (l == null) {
            return const Center(child: Text('This listing no longer exists.'));
          }
          return _buildContent(context, l, uid);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, Listing l, String? uid) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isOwner = l.sellerId == uid;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (l.photoUrls.isNotEmpty)
                SizedBox(
                  height: 300,
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: PageView.builder(
                          itemCount: l.photoUrls.length,
                          onPageChanged: (i) => setState(() => _page = i),
                          itemBuilder: (_, i) => Image.network(
                            ImageUploadService.resized(l.photoUrls[i], width: 900),
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const Center(child: Icon(Icons.broken_image, size: 48)),
                            loadingBuilder: (context, child, progress) => progress == null
                                ? child
                                : const Center(child: CircularProgressIndicator.adaptive()),
                          ),
                        ),
                      ),
                      if (l.photoUrls.length > 1)
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: Chip(label: Text('${_page + 1}/${l.photoUrls.length}')),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Text(l.title, style: text.headlineSmall),
              Text(l.author, style: text.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(l.priceText, style: text.headlineSmall?.copyWith(color: scheme.primary)),
                  const SizedBox(width: 12),
                  Chip(label: Text(ListingStatus.label(l.status))),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(ListingCondition.label(l.condition))),
                  Chip(avatar: const Icon(Icons.place_outlined, size: 18), label: Text(l.area)),
                  if (l.edition != null) Chip(label: Text(l.edition!)),
                  if (l.isbn != null) Chip(label: Text('ISBN ${l.isbn}')),
                ],
              ),
              if (l.description != null) ...[
                const SizedBox(height: 16),
                Text('Description', style: text.titleMedium),
                const SizedBox(height: 4),
                SelectableText(l.description!),
              ],
              const SizedBox(height: 16),
              Text('Seller', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(isOwner ? '${l.sellerName} (you)' : l.sellerName),
              const SizedBox(height: 24),
              if (uid != null) _ActionsPanel(listing: l, uid: uid),
            ],
          ),
        ),
      ),
    );
  }
}

/// Buttons and status for the reservation workflow, depending on who is
/// looking (seller, the buyer, or anyone else) and on the listing status.
class _ActionsPanel extends StatefulWidget {
  const _ActionsPanel({required this.listing, required this.uid});

  final Listing listing;
  final String uid;

  @override
  State<_ActionsPanel> createState() => _ActionsPanelState();
}

class _ActionsPanelState extends State<_ActionsPanel> {
  String? _streamId;
  Stream<Reservation?>? _stream;

  Stream<Reservation?> _reservationStream(String id) {
    if (_streamId != id) {
      _streamId = id;
      _stream = context.read<ReservationService>().watchReservation(id);
    }
    return _stream!;
  }

  Future<void> _run(Future<bool> Function(ReservationProvider p) action, String success) async {
    final provider = context.read<ReservationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await action(provider);
    messenger.showSnackBar(
      SnackBar(content: Text(ok ? success : (provider.error ?? 'Something went wrong.'))),
    );
  }

  Future<void> _markSold() async {
    final provider = context.read<ListingProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(context, 'Mark as sold?', 'The sale will be recorded.', 'Mark sold')) {
      return;
    }
    final ok = await provider.markSold(widget.listing.id);
    messenger.showSnackBar(
      SnackBar(content: Text(ok ? 'Marked as sold' : (provider.error ?? 'Could not update.'))),
    );
  }

  Future<void> _delete() async {
    final provider = context.read<ListingProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!await _confirm(context, 'Delete this listing?', 'This cannot be undone.', 'Delete')) {
      return;
    }
    final ok = await provider.deleteListing(widget.listing.id);
    if (ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Listing deleted')));
      navigator.pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(provider.error ?? 'Could not delete.')));
    }
  }

  Future<void> _request() => _run((p) => p.request(widget.listing), 'Request sent to the seller');

  Future<void> _accept() => _run((p) => p.accept(widget.listing), 'Reservation accepted');

  Future<void> _reject() async {
    if (!await _confirm(context, 'Reject this request?', 'The book becomes available again.', 'Reject')) {
      return;
    }
    if (!mounted) return;
    await _run((p) => p.reject(widget.listing), 'Request rejected');
  }

  Future<void> _cancel({required bool asSeller}) async {
    final ok = await _confirm(
      context,
      asSeller ? 'Release this reservation?' : 'Cancel your request?',
      'The book becomes available to other readers again.',
      asSeller ? 'Release' : 'Cancel request',
    );
    if (!ok || !mounted) return;
    await _run((p) => p.cancel(widget.listing), asSeller ? 'Reservation released' : 'Request cancelled');
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final isOwner = l.sellerId == widget.uid;
    final isBuyer = l.reservedById == widget.uid;
    final busy = context.watch<ReservationProvider>().isBusy ||
        context.watch<ListingProvider>().isBusy;

    final rid = l.activeReservationId;
    final active = l.status == ListingStatus.reservationPending || l.status == ListingStatus.reserved;

    // Only the two people involved may read the reservation.
    if (active && rid != null && (isOwner || isBuyer)) {
      return StreamBuilder<Reservation?>(
        stream: _reservationStream(rid),
        builder: (context, snap) {
          if (!snap.hasData) {
            return snap.hasError
                ? const Text('Could not load the reservation.')
                : const LinearProgressIndicator();
          }
          return _withReservation(l, snap.data!, isOwner: isOwner, busy: busy);
        },
      );
    }
    return _plain(l, isOwner: isOwner, busy: busy);
  }

  Widget _plain(Listing l, {required bool isOwner, required bool busy}) {
    final small = Theme.of(context).textTheme.bodySmall;

    if (isOwner) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (l.status == ListingStatus.available)
            FilledButton.icon(
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Mark as sold'),
              onPressed: busy ? null : _markSold,
            ),
          if (_hasChatHistory(l)) _historyButton(l),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete listing'),
            onPressed: busy ? null : _delete,
          ),
        ],
      );
    }

    if (l.status == ListingStatus.available) {
      return FilledButton(
        onPressed: busy ? null : _request,
        child: busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
              )
            : const Text('Request to reserve'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: null,
          child: Text(l.status == ListingStatus.sold ? 'Sold' : 'Currently reserved'),
        ),
        const SizedBox(height: 8),
        Text(
          l.status == ListingStatus.sold
              ? 'This book has been sold.'
              : 'Another reader has reserved this book. It may become available again.',
          textAlign: TextAlign.center,
          style: small,
        ),
        if (_hasChatHistory(l)) ...[
          const SizedBox(height: 12),
          _historyButton(l),
        ],
      ],
    );
  }

  /// After a sale the chat stays readable for the seller and the buyer.
  bool _hasChatHistory(Listing l) =>
      l.status == ListingStatus.sold &&
      l.activeReservationId != null &&
      (l.sellerId == widget.uid || l.reservedById == widget.uid);

  Widget _historyButton(Listing l) {
    return FilledButton.tonalIcon(
      icon: const Icon(Icons.chat_bubble_outline),
      label: const Text('View chat history'),
      onPressed: () =>
          Navigator.pushNamed(context, AppRoutes.chat, arguments: l.activeReservationId!),
    );
  }

  Widget _chatButton(Reservation r) {
    return FilledButton.tonalIcon(
      icon: const Icon(Icons.chat_bubble_outline),
      label: const Text('Open chat'),
      onPressed: () => Navigator.pushNamed(context, AppRoutes.chat, arguments: r.id),
    );
  }

  Widget _withReservation(Listing l, Reservation r,
      {required bool isOwner, required bool busy}) {
    final pending = l.status == ListingStatus.reservationPending;

    if (isOwner) {
      if (pending) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _InfoCard('${r.buyerName} wants to reserve this book.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Accept'),
              onPressed: busy ? null : _accept,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.close),
              label: const Text('Reject'),
              onPressed: busy ? null : _reject,
            ),
            const SizedBox(height: 8),
            Text(
              'You can delete the listing after you answer.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _InfoCard('Reserved for ${r.buyerName}.'),
          const SizedBox(height: 12),
          _chatButton(r),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Mark as sold'),
            onPressed: busy ? null : _markSold,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.undo),
            label: const Text('Release reservation'),
            onPressed: busy ? null : () => _cancel(asSeller: true),
          ),
        ],
      );
    }

    // The buyer.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoCard(pending
            ? 'Request sent. Waiting for ${r.sellerName} to answer.'
            : 'Reserved for you. Use the chat to agree where and when to meet.'),
        const SizedBox(height: 12),
        if (!pending) ...[
          _chatButton(r),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          icon: const Icon(Icons.close),
          label: Text(pending ? 'Cancel request' : 'Cancel reservation'),
          onPressed: busy ? null : () => _cancel(asSeller: false),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(message, style: TextStyle(color: scheme.onSecondaryContainer)),
      ),
    );
  }
}
