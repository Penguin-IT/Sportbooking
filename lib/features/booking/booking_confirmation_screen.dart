import 'online_payment.dart';
import 'booking_options.dart';

import 'package:flutter/material.dart';

import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import '../venues/venue_model.dart';
import '../promotions/promotion_model.dart';
import '../promotions/promotion_repository.dart';
import 'booking_model.dart';
import 'booking_store.dart';

class BookingConfirmationScreen extends StatefulWidget {
  final Venue venue;
  final DateTime selectedDate;
  final String selectedTime;
  final int durationHours;
  final int court;
  final Map<String, int> services;

  const BookingConfirmationScreen({
    super.key,
    required this.venue,
    required this.selectedDate,
    required this.selectedTime,
    this.durationHours = 1,
    this.court = 1,
    this.services = const {},
  });

  @override
  State<BookingConfirmationScreen> createState() =>
      _BookingConfirmationScreenState();
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen> {
  final _promoRepo = PromotionRepository();
  List<Promotion> _coupons = [];
  bool _couponsLoading = true;
  String? _couponsError;

  String? method;
  bool agreed = false;
  bool saving = false;
  String? reservationId;

  static const paymentNames = {
    'momo': 'Ví MoMo',
    'bank': 'Chuyển khoản ngân hàng · VietQR',
    'zalopay': 'Ví ZaloPay',
  };
  @override
  void initState() {
    super.initState();
    _loadCoupons();
  }

  Future<void> _loadCoupons() async {
    try {
      final list = await _promoRepo.getPromotions();
      if (!mounted) return;
      setState(() {
        _coupons = list;
        _couponsLoading = false;
        final wanted = PromotionRepository.preferredCode;
        if (_appliedPromotion == null && wanted != null) {
          for (final c in list) {
            if (c.code == wanted && c.unusableReason(basePrice) == null) {
              _appliedPromotion = c;
            }
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _couponsError = errorText(e);
        _couponsLoading = false;
      });
    }
  }

  Future<void> submit() async {
    final selected = method;
    if (saving || !agreed || selected == null) return;

    setState(() => saving = true);
    reservationId ??= 'SB${randomKey(12)}';

    final booking = Booking(
      id: reservationId!,
      venue: widget.venue,
      court: widget.court,
      date: widget.selectedDate,
      startTime: widget.selectedTime,
      durationHours: widget.durationHours,
      services: widget.services,
      totalPrice: finalPrice,
      createdAt: DateTime.now(),
      payment: 'pending',
      status: 'Chờ thanh toán',
      coupon: _appliedPromotion?.code ?? '',
    );

    bool reserved = false;
    try {
      await BookingStore.add(booking, method: selected);
      reserved = true;
      await updateCheckout(booking, open: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              reserved
                  ? 'Đã giữ chỗ. Mở Lịch đặt để tiếp tục thanh toán. ${errorText(e)}'
                  : errorText(e),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
        if (reserved) {
          PromotionRepository.preferredCode = null;
          BookingStore.goToTab.value = 1; 
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    }
  }

  Promotion? _appliedPromotion;

  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String formatPrice(int amount) {
    final digits = amount.toString();
    final result = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        result.write('.');
      }
      result.write(digits[i]);
    }

    return '$resultđ';
  }

  int get basePrice => widget.venue.pricePerHour * widget.durationHours;

  int get discountAmount => _appliedPromotion?.discountFor(basePrice) ?? 0;

  int get finalPrice =>
      basePrice -
      discountAmount +
      widget.services.values.fold<int>(0, (a, b) => a + b);

  void _toggleCoupon(Promotion coupon) {
    setState(() {
      _appliedPromotion = _appliedPromotion?.code == coupon.code
          ? null
          : coupon;
    });
  }

  Widget _couponTile(Promotion coupon) {
    final selected = _appliedPromotion?.code == coupon.code;
    final reason = coupon.unusableReason(basePrice);
    final enabled = reason == null && !saving;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? const Color(0xFFE5EFE6) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: (enabled || selected) && !saving
              ? () => _toggleCoupon(coupon)
              : null,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppTheme.green : const Color(0xFFE7EBE5),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.check_circle : Icons.local_offer_outlined,
                  color: enabled || selected ? AppTheme.green : AppTheme.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        coupon.code,
                        style: TextStyle(
                          color: enabled || selected
                              ? AppTheme.navy
                              : AppTheme.muted,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reason ??
                            'Giảm ${coupon.discountPercent}% (tối đa ${formatPrice(coupon.maxDiscount)})'
                                ' · còn ${coupon.remaining} lượt · HSD ${coupon.formattedExpiry}',
                        style: TextStyle(
                          color: reason == null
                              ? AppTheme.muted
                              : Colors.red.shade700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Text(
                    '-${formatPrice(discountAmount)}',
                    style: const TextStyle(
                      color: AppTheme.green,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _couponSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MÃ ƯU ĐÃI CỦA BẠN',
            style: TextStyle(
              color: AppTheme.navy,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Chạm vào mã để áp dụng, chạm lần nữa để bỏ chọn.',
            style: TextStyle(color: AppTheme.muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
          if (_couponsLoading)
            const LinearProgressIndicator(color: AppTheme.green)
          else if (_couponsError != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _couponsError!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 11),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _couponsLoading = true;
                      _couponsError = null;
                    });
                    _loadCoupons();
                  },
                  child: const Text('Thử lại'),
                ),
              ],
            )
          else if (_coupons.isEmpty)
            const Text(
              'Bạn chưa có mã ưu đãi nào.',
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            )
          else
            for (final coupon in _coupons) _couponTile(coupon),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Xác nhận đặt sân',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'THÔNG TIN SÂN',
                  style: TextStyle(
                    color: AppTheme.green,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.venue.name,
                  style: const TextStyle(
                    color: AppTheme.navy,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: AppTheme.muted,
                      size: 17,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        widget.venue.address,
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFFE7EBE5)),
                const SizedBox(height: 14),
                _infoRow(
                  Icons.sports,
                  'Loại sân',
                  'Sân ${widget.court} · ${widget.venue.sport} · ${widget.venue.courtType}',
                ),
                const SizedBox(height: 18),
                _infoRow(
                  Icons.calendar_month_outlined,
                  'Ngày chơi',
                  formatDate(widget.selectedDate),
                ),
                const SizedBox(height: 18),
                _infoRow(
                  Icons.access_time,
                  'Khung giờ',
                  '${widget.selectedTime} - '
                      '${(int.parse(widget.selectedTime.substring(0, 2)) + widget.durationHours).toString().padLeft(2, '0')}:00 (${widget.durationHours} giờ)',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
         _couponSection(),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'CHI PHÍ ĐẶT SÂN',
                  style: TextStyle(
                    color: AppTheme.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                _priceRow('Thời lượng', '${widget.durationHours} giờ'),
                const SizedBox(height: 14),
                _priceRow('Tiền sân', formatPrice(basePrice)),
                for (final e in widget.services.entries)
                  _priceRow(e.key, formatPrice(e.value)),
                if (_appliedPromotion != null) ...[
                  const SizedBox(height: 14),
                  _priceRow(
                    'Giảm giá voucher',
                    '-${formatPrice(discountAmount)}',
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Divider(color: Color(0xFFE7EBE5)),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tổng thanh toán',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      formatPrice(finalPrice),
                      style: const TextStyle(
                        color: AppTheme.green,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Phương thức thanh toán',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),

          for (final item in paymentNames.entries)
            Card(
              child: ListTile(
                enabled: !saving,
                leading: Icon(switch (item.key) {
                  'bank' => Icons.account_balance_outlined,
                  _ => Icons.account_balance_wallet_outlined,
                }),
                title: Text(item.value),
                trailing: Icon(
                  method == item.key
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: method == item.key ? AppTheme.green : null,
                ),
                onTap: saving ? null : () => setState(() => method = item.key),
              ),
            ),

          if (bookingApi.isEmpty)
            const Text('Chưa cấu hình máy chủ thanh toán.'),
          const SizedBox(height: 12),
          const Text(bookingRules),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tôi đồng ý với quy định đặt sân'),
            value: agreed,
            onChanged: saving
                ? null
                : (value) => setState(() => agreed = value ?? false),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE7EBE5))),
          ),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed:
                  saving || !agreed || method == null || bookingApi.isEmpty
                  ? null
                  : submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Text(
                saving ? 'Đang tạo giao dịch…' : 'Tiếp tục thanh toán',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.green),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _priceRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.muted, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.navy,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
