import 'package:flutter_test/flutter_test.dart';
import 'package:sport_booking/features/booking/booking_model.dart';
import 'package:sport_booking/features/booking/booking_store.dart';
import 'package:sport_booking/features/venues/venue_model.dart';

void main() {
  group('Booking Overlap Test', () {
    const venue = Venue(
      id: 'v1',
      name: 'Sân Test',
      address: 'HCM',
      sport: 'Bóng đá',
      courtType: 'Sân 5',
      pricePerHour: 100000,
      rating: 5.0,
      description: 'Mô tả',
      amenities: [],
    );

    test('Xung đột khi đặt trùng hoàn toàn hoặc giao nhau theo khoảng', () {
      final existingBookings = [
        Booking(
          id: 'b1',
          venue: venue,
          date: DateTime(2026, 10, 15),
          startTime: '08:00',
          durationHours: 2,
          totalPrice: 200000,
          createdAt: DateTime.now(),
        ),
      ];

      expect(
        BookingStore.hasTimeConflict(
          newStartHour: 8,
          newDuration: 1,
          existingBookings: existingBookings,
        ),
        isTrue,
      );

      expect(
        BookingStore.hasTimeConflict(
          newStartHour: 9,
          newDuration: 2,
          existingBookings: existingBookings,
        ),
        isTrue,
      );

      expect(
        BookingStore.hasTimeConflict(
          newStartHour: 10,
          newDuration: 1,
          existingBookings: existingBookings,
        ),
        isFalse,
      );

      expect(
        BookingStore.hasTimeConflict(
          newStartHour: 6,
          newDuration: 2,
          existingBookings: existingBookings,
        ),
        isFalse,
      );
    });
  });
}