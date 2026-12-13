import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../services/alert_service.dart';

class AlertProvider extends ChangeNotifier {
  AlertProvider(this._service);

  final AlertService _service;

  bool _isBusy = false;
  String? _error;

  bool get isBusy => _isBusy;
  String? get error => _error;

  Future<bool> add({required String query, String? isbn}) =>
      _run(() => _service.add(query: query, isbn: isbn));

  Future<bool> remove(String id) => _run(() => _service.remove(id));

  Future<bool> _run(Future<void> Function() action) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await action().timeout(const Duration(seconds: 15));
      return true;
    } on AlertException catch (e) {
      _error = e.message;
      return false;
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied'
          ? 'You do not have permission to do that.'
          : 'Could not save the alert. Check your connection and try again.';
      return false;
    } catch (_) {
      _error = 'Could not save the alert. Check your connection and try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
