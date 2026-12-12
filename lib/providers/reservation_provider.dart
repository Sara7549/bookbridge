import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/listing.dart';
import '../services/reservation_service.dart';

/// Reservation actions (request, accept, reject, cancel). The live lists come
/// from StreamProviders; this class only runs the actions and reports errors.
class ReservationProvider extends ChangeNotifier {
  ReservationProvider(this._service);

  final ReservationService _service;

  bool _isBusy = false;
  String? _error;

  bool get isBusy => _isBusy;
  String? get error => _error;

  Future<bool> request(Listing l) => _run(() => _service.request(l.id));

  Future<bool> accept(Listing l) => _run(() => _service.respond(
        listingId: l.id,
        reservationId: l.activeReservationId ?? '',
        accept: true,
      ));

  Future<bool> reject(Listing l) => _run(() => _service.respond(
        listingId: l.id,
        reservationId: l.activeReservationId ?? '',
        accept: false,
      ));

  Future<bool> cancel(Listing l) => _run(() => _service.cancel(
        listingId: l.id,
        reservationId: l.activeReservationId ?? '',
      ));

  Future<bool> _run(Future<void> Function() action) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await action().timeout(const Duration(seconds: 30));
      return true;
    } on ReservationException catch (e) {
      _error = e.message;
      return false;
    } on FirebaseException catch (e) {
      _error = e.code == 'permission-denied'
          ? 'You do not have permission to do that.'
          : e.code == 'unavailable'
              ? 'No connection. Reservations need an internet connection.'
              : 'Could not update the reservation. Please try again.';
      return false;
    } catch (_) {
      _error = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
