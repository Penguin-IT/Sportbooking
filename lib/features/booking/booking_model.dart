import 'dart:convert';

import '../venues/venue_model.dart';

class Booking {
  final String id;
  final Venue venue;
  final DateTime date;
  final String startTime;
  final int durationHours;
  final int totalPrice;
  final DateTime createdAt;
  String status;
  final int court;
  final Map<String, int> services;
  final String payment;
  final String accessKey;
  final String coupon;
  final String customerEmail;

  bool get awaitingPayment => payment == 'pending';
  String get paymentLabel => switch (payment) {
    'pending' => 'Chờ thanh toán online',
    'paid' =>
      status == 'Đã hủy'
          ? 'Đã thu · liên hệ hỗ trợ để hoàn tiền'
          : 'Đã thanh toán online',
    'failed' => 'Thanh toán thất bại',
    'expired' => 'Hết hạn thanh toán',
    _ => 'Thanh toán tại sân',
  };

  Booking({
    required this.id,
    required this.venue,
    required this.date,
    required this.startTime,
    this.durationHours = 1,
    required this.totalPrice,
    required this.createdAt,
    this.court = 1,
    this.services = const {},
    this.payment = 'cash',
    this.accessKey = '',
    this.coupon = '',
    this.customerEmail = '',
    this.status = 'Chờ xác nhận',
  });

  int get startHour => int.parse(startTime.substring(0, 2));
  int get endHour => startHour + durationHours;

  String get endTime => '${endHour.toString().padLeft(2, '0')}:00';

  DateTime get startDateTime =>
      DateTime(date.year, date.month, date.day, startHour);

  int get minutesUntilStart =>
      startDateTime.difference(DateTime.now()).inMinutes;

  bool get canCustomerCancel {
    if (status == 'Đã hủy' || awaitingPayment) return false;
    return minutesUntilStart >= 60;
  }

  String? get cancelRestrictionMessage {
    if (status == 'Đã hủy') return 'Đơn đặt sân đã bị hủy.';
    if (awaitingPayment) return 'Đang chờ đối soát thanh toán.';
    final mins = minutesUntilStart;
    if (mins < 0) return 'Không thể hủy do đã qua giờ nhận sân.';
    if (mins < 60) {
      return 'Chỉ được hủy trước giờ ra sân ít nhất 1 tiếng (hiện còn $mins phút).';
    }
    return null;
  }

  String get formattedDate {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String get formattedPrice {
    final digits = totalPrice.toString();
    final result = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
      result.write(digits[i]);
    }
    return '$resultđ';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'court': court,
      'services': jsonEncode(services),
      'payment': payment,
      'accessKey': accessKey,
      'coupon': coupon,
      'customerEmail': customerEmail,
      'venueId': venue.id,
      'bookingDate': DateTime(date.year, date.month, date.day).toIso8601String(),
      'startTime': startTime,
      'durationHours': durationHours,
      'totalPrice': totalPrice,
      'createdAt': createdAt.toIso8601String(),
      'status': status,
    };
  }

  static Booking fromMap(Map<String, dynamic> map, Venue venue) {
    return Booking(
      id: map['id'] as String,
      venue: venue,
      court: map['court'] as int? ?? 1,
      services: Map<String, int>.from(
        jsonDecode(map['services'] as String? ?? '{}') as Map,
      ),
      payment: map['payment'] as String? ?? 'cash',
      accessKey: map['accessKey'] as String? ?? '',
      coupon: map['coupon'] as String? ?? '',
      customerEmail: map['customerEmail'] as String? ?? '',
      date: DateTime.parse(map['bookingDate'] as String),
      startTime: map['startTime'] as String,
      durationHours: map['durationHours'] as int,
      totalPrice: map['totalPrice'] as int,
      createdAt: DateTime.parse(map['createdAt'] as String),
      status: map['status'] as String,
    );
  }
}