import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';

/// Starts push notifications for the signed-in user and stops them when the
/// user changes or signs out.
class NotificationBinder extends StatefulWidget {
  const NotificationBinder({super.key, required this.uid, required this.child});

  final String uid;
  final Widget child;

  @override
  State<NotificationBinder> createState() => _NotificationBinderState();
}

class _NotificationBinderState extends State<NotificationBinder> {
  late final NotificationService _service;

  @override
  void initState() {
    super.initState();
    _service = context.read<NotificationService>();
    _service.start(widget.uid);
  }

  @override
  void dispose() {
    _service.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
