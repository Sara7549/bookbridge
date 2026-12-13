import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/chat_message.dart';
import '../models/reservation.dart';
import '../providers/chat_provider.dart';
import '../services/chat_service.dart';
import '../services/notification_service.dart';
import '../services/reservation_service.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.reservationId});

  final String reservationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final Stream<Reservation?> _reservationStream;
  late final Stream<List<ChatMessage>> _messagesStream;
  late final NotificationService _notifications;
  final _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _notifications = context.read<NotificationService>();
    _notifications.activeChatId = widget.reservationId; // no banners for this chat
    _reservationStream = context.read<ReservationService>().watchReservation(widget.reservationId);
    _messagesStream = context.read<ChatService>().watchMessages(widget.reservationId);
  }

  @override
  void dispose() {
    _notifications.activeChatId = null;
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;

    final provider = context.read<ChatProvider>();
    final messenger = ScaffoldMessenger.of(context);
    _ctrl.clear(); // clear right away so sending feels instant

    final ok = await provider.send(widget.reservationId, text);
    if (!ok) {
      if (mounted && _ctrl.text.isEmpty) _ctrl.text = text; // give the text back
      messenger.showSnackBar(SnackBar(content: Text(provider.error ?? 'Could not send.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<User?>()?.uid;

    return StreamBuilder<Reservation?>(
      stream: _reservationStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return _plainScaffold('Could not open this chat.');
        }
        if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chat')),
            body: const Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        final r = snap.data;
        if (r == null) return _plainScaffold('This conversation no longer exists.');
        if (uid != r.buyerId && uid != r.sellerId) {
          return _plainScaffold('You are not part of this conversation.');
        }

        final otherName = uid == r.buyerId ? r.sellerName : r.buyerName;
        final open = r.status == ReservationStatus.accepted;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(otherName, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  r.listingTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                const _SafetyBanner(),
                Expanded(child: _buildMessages(uid!)),
                if (open)
                  _Composer(controller: _ctrl, onSend: _send)
                else
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'This reservation is ${ReservationStatus.label(r.status).toLowerCase()}, '
                      'so the chat is read-only.',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _plainScaffold(String message) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(message))),
    );
  }

  Widget _buildMessages(String uid) {
    return StreamBuilder<List<ChatMessage>>(
      stream: _messagesStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Could not load the messages.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        final messages = snap.data!;
        if (messages.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No messages yet. Say hello and agree on a time and a public place to meet.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          reverse: true, // newest message at the bottom
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: messages.length,
          itemBuilder: (context, i) => _Bubble(
            key: ValueKey(messages[i].id),
            message: messages[i],
            mine: messages[i].senderId == uid,
          ),
        );
      },
    );
  }
}

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        'Meet in a public place. Do not share your exact address or payment details here.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = message.createdAt == null
        ? 'Sending...'
        : TimeOfDay.fromDateTime(message.createdAt!).format(context);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(message.text),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(time, style: Theme.of(context).textTheme.labelSmall),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    // Clock while sending, one tick once the server has it.
                    Icon(
                      message.isSending ? Icons.access_time : Icons.done,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final sending = context.watch<ChatProvider>().isSending;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              decoration: const InputDecoration(
                hintText: 'Write a message',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: sending ? null : onSend,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
