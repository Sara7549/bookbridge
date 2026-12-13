import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/book_alert.dart';
import '../providers/alert_provider.dart';
import '../services/alert_service.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late final Stream<List<BookAlert>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = context.read<AlertService>().watchAlerts();
  }

  Future<void> _remove(BookAlert alert) async {
    final provider = context.read<AlertProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.remove(alert.id);
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(provider.error ?? 'Could not remove it.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Book alerts')),
      body: StreamBuilder<List<BookAlert>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Could not load your alerts.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          final alerts = snap.data!;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'You get a notification when a matching book is listed. '
                  'Each alert is used once, then removed. Keep notifications turned on.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: alerts.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No alerts yet. Search the marketplace for a book that is not listed, '
                            'or open a book in Discover, and tap "Notify me".',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: alerts.length,
                        itemBuilder: (context, i) {
                          final a = alerts[i];
                          return ListTile(
                            key: ValueKey(a.id),
                            leading: const Icon(Icons.notifications_active_outlined),
                            title: Text(a.query, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(a.isbn != null
                                ? 'Any copy of this edition, or a matching title'
                                : 'Matches the title or author'),
                            trailing: IconButton(
                              tooltip: 'Remove alert',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _remove(a),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
