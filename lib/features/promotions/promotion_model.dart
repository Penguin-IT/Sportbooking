
class Promotion {
  final String code;
  final String title;
  final String description;
  final int discountPercent;
  final int maxDiscount;
  final int minOrder;
  final DateTime expiryDate;
  final bool isActive;


  final int maxUses;
  final int used;


  final String audience; 
  final int perUser;
  final int granted;
  final int usedTotal;

  const Promotion({
    required this.code,
    required this.title,
    required this.description,
    required this.discountPercent,
    required this.maxDiscount,
    required this.minOrder,
    required this.expiryDate,
    this.isActive = true,
    this.maxUses = 0,
    this.used = 0,
    this.audience = 'selected',
    this.perUser = 1,
    this.granted = 0,
    this.usedTotal = 0,
  });

  int get remaining => maxUses - used;

  bool get isExpired => DateTime.now().isAfter(expiryDate);

  String get formattedExpiry {
    return '${expiryDate.day.toString().padLeft(2, '0')}/'
        '${expiryDate.month.toString().padLeft(2, '0')}/'
        '${expiryDate.year}';
  }

 
  int discountFor(int rent) {
    if (rent < minOrder) return 0;
    final discount = rent * discountPercent ~/ 100;
    return discount > maxDiscount ? maxDiscount : discount;
  }


  String? unusableReason(int rent) {
    if (!isActive) return 'Mã đang tạm tắt';
    if (isExpired) return 'Mã đã hết hạn';
    if (remaining <= 0) return 'Bạn đã dùng hết lượt';
    if (rent < minOrder) return 'Đơn thuê sân từ ${_money(minOrder)} mới dùng được';
    return null;
  }

  factory Promotion.fromMap(Map<String, dynamic> map) {
    final day = DateTime.parse(map['expires'] as String);
    return Promotion(
      code: map['code'] as String,
      title: map['title'] as String,
      description: map['description'] as String? ?? '',
      discountPercent: map['percent'] as int,
      maxDiscount: map['maxDiscount'] as int,
      minOrder: map['minOrder'] as int,
      expiryDate: DateTime(day.year, day.month, day.day, 23, 59, 59),
      isActive: map['active'] as bool? ?? true,
      maxUses: map['maxUses'] as int? ?? 0,
      used: map['used'] as int? ?? 0,
      audience: map['audience'] as String? ?? 'selected',
      perUser: map['perUser'] as int? ?? 1,
      granted: map['granted'] as int? ?? 0,
      usedTotal: map['usedTotal'] as int? ?? 0,
    );
  }
}

String _money(int amount) {
  final digits = amount.toString();
  final result = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
    result.write(digits[i]);
  }
  return '$resultđ';
}