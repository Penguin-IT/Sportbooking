import 'booking_options.dart';

import 'package:flutter/foundation.dart';

import '../venues/venue_repository.dart';
import 'booking_model.dart';
import '../../core/session_api.dart';

class BookingStore {
  BookingStore._();

  static final _venueRepo = VenueRepository();
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static final ValueNotifier<int> goToTab = ValueNotifier<int>(-1);

  static Future<void> init() async {}

  static String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);

  static Future<List<Booking>> getBookings({
    bool admin = false,
    String? scope,
  }) async {
    final effectiveScope = scope ?? (admin ? 'admin' : 'customer');
    final result = await bookingRequest('list', {
      'scope': effectiveScope,
      'admin': effectiveScope == 'admin',
    });
    final venuesList = effectiveScope == 'customer'
        ? await _venueRepo.getAllVenues(includeInactive: true)
        : await _venueRepo.getManagedVenues(scope: effectiveScope);
    final venues = {for (final v in venuesList) v.id: v};
    final bookings = <Booking>[];

    for (final item in result['rows'] as List) {
      final row = Map<String, dynamic>.from(item as Map);
      final venue = venues[row['venueId']];
      if (venue != null) bookings.add(Booking.fromMap(row, venue));
    }
    return bookings;
  }

  static Future<void> add(Booking booking, {required String method}) async {
    await bookingRequest('reserve', {
      'id': booking.id,
      'venue': booking.venue.id,
      'court': booking.court,
      'day': dayKey(booking.date),
      'start': booking.startTime,
      'duration': booking.durationHours,
      'services': booking.services.keys.toList(),
      'expected': booking.totalPrice,
      'coupon': booking.coupon,
      'method': method,
    });
    changes.value++;
  }

  static Future<List<String>> getBookedHoursForDate({
    required String venueId,
    required DateTime date,
    int court = 1,
    String except = '',
  }) async {
    final data = await bookingRequest('slots', {
      'venue': venueId,
      'court': court,
      'day': dayKey(date),
      'except': except,
    });
    return List<String>.from(data['hours'] as List);
  }

  static Future<void> reschedule(
    Booking original,
    int court,
    DateTime date,
    int hour,
  ) async {
    await bookingRequest('move', {
      'id': original.id,
      'court': court,
      'day': dayKey(date),
      'start': hourText(hour),
      'original': [dayKey(original.date), original.startTime, original.court],
    });
    changes.value++;
  }

  static Future<bool> approve(String id) async {
    final result = await bookingRequest('approve', {'id': id});
    if (result['ok'] == true) changes.value++;
    return result['ok'] == true;
  }

  static Future<bool> cancel(String id, {bool byAdmin = false}) async {
    final result = await bookingRequest('cancel', {'id': id, 'admin': byAdmin});
    if (result['ok'] == true) changes.value++;
    return result['ok'] == true;
  }

  static bool hasTimeConflict({
    required int newStartHour,
    required int newDuration,
    required List<Booking> existingBookings,
  }) {
    final newEndHour = newStartHour + newDuration;

    for (final b in existingBookings) {
      if (b.status == 'Đã hủy') continue;
      final existStart = b.startHour;
      final existEnd = b.endHour;

      final isOverlap = (newStartHour < existEnd) && (newEndHour > existStart);
      if (isOverlap) return true;
    }
    return false;
  }
}
