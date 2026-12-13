import 'package:flutter/material.dart';

/// Global keys so a notification can open a screen or show a banner
/// even though it arrives outside of any widget.
final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();
