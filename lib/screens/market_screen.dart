import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/listing.dart';
import '../models/reservation.dart';
import '../providers/alert_provider.dart';
import '../routes.dart';
import '../widgets/listing_card.dart';
import '../widgets/reservations_tab.dart';

class _Filters {
  const _Filters({this.condition, this.maxPrice, this.availableOnly = false});

  final String? condition;
  final double? maxPrice;
  final bool availableOnly;

  int get activeCount =>
      (condition != null ? 1 : 0) + (maxPrice != null ? 1 : 0) + (availableOnly ? 1 : 0);
}

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _Filters _filters = const _Filters();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Listing> _visible(List<Listing> all) {
    final q = _query.trim().toLowerCase();
    return all.where((l) {
      if (l.status == ListingStatus.sold) return false;
      if (_filters.availableOnly && !l.isAvailable) return false;
      if (_filters.condition != null && l.condition != _filters.condition) return false;
      if (_filters.maxPrice != null && l.price > _filters.maxPrice!) return false;
      if (q.isNotEmpty) {
        final hay = '${l.title} ${l.author} ${l.area} ${l.isbn ?? ''}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_Filters>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _filters),
    );
    if (result != null) setState(() => _filters = result);
  }

  Future<void> _notifyMe() async {
    final provider = context.read<AlertProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final text = _query.trim();
    final ok = await provider.add(query: text);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Done. We will notify you when "$text" is listed.'
            : (provider.error ?? 'Could not save the alert.')),
        persist: false, // let it disappear by itself even though it has an action
        action: ok
            ? SnackBarAction(
                label: 'View alerts',
                onPressed: () => Navigator.pushNamed(context, AppRoutes.alerts),
              )
            : null,
      ),
    );
  }

  void _sell() {
    final profile = context.read<AppUser?>();
    if (profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your profile is still loading. Try again in a moment.')),
      );
      return;
    }
    Navigator.pushNamed(context, AppRoutes.createListing, arguments: profile);
  }

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<ListingsFeed>();
    final uid = context.watch<User?>()?.uid;
    final pending = context.watch<ReservationsFeed>().pendingForSeller;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Marketplace'),
          actions: [
            IconButton(
              tooltip: 'Book alerts',
              icon: const Icon(Icons.notifications_none),
              onPressed: () => Navigator.pushNamed(context, AppRoutes.alerts),
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Browse'),
              const Tab(text: 'My listings'),
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  alignment: AlignmentDirectional.topEnd,
                  offset: const Offset(10, -6),
                  child: const Text('Reservations'),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _sell,
          icon: const Icon(Icons.add),
          label: const Text('Sell a book'),
        ),
        body: TabBarView(
          children: [
            _buildBrowse(feed),
            _buildMine(feed, uid),
            const ReservationsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildBrowse(ListingsFeed feed) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search title, author or area',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Filters',
                onPressed: _openFilters,
                icon: Badge(
                  isLabelVisible: _filters.activeCount > 0,
                  label: Text('${_filters.activeCount}'),
                  child: const Icon(Icons.tune),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: _browseBody(feed)),
      ],
    );
  }

  Widget _browseBody(ListingsFeed feed) {
    if (feed.status == FeedStatus.loading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (feed.status == FeedStatus.error) {
      return const _Message(
        icon: Icons.cloud_off,
        text: 'Could not load listings. Check your connection and reopen the app.',
      );
    }

    final visible = _visible(feed.items);
    if (visible.isEmpty) {
      if (_query.trim().isNotEmpty) {
        // Nothing matches the search: offer to be told when a copy is listed.
        return _Message(
          icon: Icons.search_off,
          text: 'No listings match "${_query.trim()}".',
          actionLabel: 'Notify me when it is listed',
          onAction: _notifyMe,
          secondaryLabel: _filters.activeCount > 0 ? 'Clear filters' : null,
          onSecondary: () => setState(() => _filters = const _Filters()),
        );
      }
      if (_filters.activeCount > 0) {
        return _Message(
          icon: Icons.search_off,
          text: 'No listings match your filters.',
          actionLabel: 'Clear filters',
          onAction: () => setState(() => _filters = const _Filters()),
        );
      }
      return const _Message(
        icon: Icons.menu_book_outlined,
        text: 'No books are listed yet. Be the first to sell one!',
      );
    }
    return _ListingGrid(listings: visible);
  }

  Widget _buildMine(ListingsFeed feed, String? uid) {
    if (feed.status == FeedStatus.loading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (feed.status == FeedStatus.error) {
      return const _Message(icon: Icons.cloud_off, text: 'Could not load your listings.');
    }
    final mine = feed.items.where((l) => l.sellerId == uid).toList();
    if (mine.isEmpty) {
      return const _Message(
        icon: Icons.sell_outlined,
        text: 'You have not listed any books yet. Tap "Sell a book" to start.',
      );
    }
    return _ListingGrid(listings: mine);
  }
}

class _ListingGrid extends StatelessWidget {
  const _ListingGrid({required this.listings});

  final List<Listing> listings;

  @override
  Widget build(BuildContext context) {
    // One column on phones, more on wide screens and in landscape.
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 460,
        mainAxisExtent: 148,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: listings.length,
      itemBuilder: (context, i) =>
          ListingCard(key: ValueKey(listings[i].id), listing: listings[i]),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final _Filters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _condition = widget.initial.condition;
  late bool _availableOnly = widget.initial.availableOnly;
  late final TextEditingController _priceCtrl = TextEditingController(
    text: widget.initial.maxPrice == null ? '' : widget.initial.maxPrice!.toStringAsFixed(0),
  );

  @override
  void dispose() {
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the sheet above the keyboard.
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Filters', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          const Text('Condition'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Any'),
                selected: _condition == null,
                onSelected: (_) => setState(() => _condition = null),
              ),
              for (final c in ListingCondition.values)
                ChoiceChip(
                  label: Text(ListingCondition.label(c)),
                  selected: _condition == c,
                  onSelected: (_) => setState(() => _condition = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _priceCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Maximum price (EGP)'),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Available books only'),
            subtitle: const Text('Hide reserved books'),
            value: _availableOnly,
            onChanged: (v) => setState(() => _availableOnly = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, const _Filters()),
                child: const Text('Reset'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  final price = double.tryParse(_priceCtrl.text.trim());
                  Navigator.pop(
                    context,
                    _Filters(
                      condition: _condition,
                      maxPrice: (price != null && price > 0) ? price : null,
                      availableOnly: _availableOnly,
                    ),
                  );
                },
                child: const Text('Apply'),
              ),
            ],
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
