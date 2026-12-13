import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../models/reservation.dart';
import '../routes.dart';

/// Both sides of the workflow: requests for my books and requests I sent.
class ReservationsTab extends StatelessWidget {
  const ReservationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<ReservationsFeed>();
    context.watch<User?>(); // rebuild if the account changes

    if (feed.status == FeedStatus.loading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (feed.status == FeedStatus.error) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Could not load your reservations.', textAlign: TextAlign.center),
        ),
      );
    }
    if (feed.asBuyer.isEmpty && feed.asSeller.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border, size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              const Text(
                'No reservations yet. Requests you send and requests for your books appear here.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    List<Reservation> newestFirst(List<Reservation> list) {
      final copy = [...list];
      copy.sort((a, b) =>
          (b.updatedAt ?? DateTime.now()).compareTo(a.updatedAt ?? DateTime.now()));
      return copy;
    }

    final incoming = newestFirst(feed.asSeller);
    final outgoing = newestFirst(feed.asBuyer);

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        if (incoming.isNotEmpty) ...[
          const _Header('Requests for your books'),
          for (final r in incoming)
            _ReservationTile(key: ValueKey('in-${r.id}'), reservation: r, incoming: true),
        ],
        if (outgoing.isNotEmpty) ...[
          const _Header('Your requests'),
          for (final r in outgoing)
            _ReservationTile(key: ValueKey('out-${r.id}'), reservation: r, incoming: false),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _ReservationTile extends StatelessWidget {
  const _ReservationTile({super.key, required this.reservation, required this.incoming});

  final Reservation reservation;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final needsAnswer = incoming && r.status == ReservationStatus.pending;

    return ListTile(
      title: Text(r.listingTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(incoming ? 'From ${r.buyerName}' : 'Seller: ${r.sellerName}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (r.status == ReservationStatus.accepted)
            IconButton(
              tooltip: 'Open chat',
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => Navigator.pushNamed(context, AppRoutes.chat, arguments: r.id),
            ),
          Chip(
            label: Text(needsAnswer ? 'Needs your answer' : ReservationStatus.label(r.status)),
          ),
        ],
      ),
      onTap: () => Navigator.pushNamed(context, AppRoutes.listingDetail, arguments: r.listingId),
    );
  }
}
