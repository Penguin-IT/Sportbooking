import 'booking_screen.dart';
import 'online_payment.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'booking_model.dart';
import 'booking_store.dart';
import '../../core/session_api.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen>
    with WidgetsBindingObserver {
  String selectedFilter = 'Tất cả';
  List<Booking> _allBookings = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BookingStore.changes.addListener(_reload);
    _reload();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _tick++;
      final waiting = _allBookings.any((b) => b.awaitingPayment);
      if (waiting || _tick % 4 == 0) _reload(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    BookingStore.changes.removeListener(_reload);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload(silent: true);
  }

  Future<void> _reload({bool silent = false}) async {
    try {
      final list = await BookingStore.getBookings();
      if (!mounted) return;
      setState(() {
        _allBookings = list;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent) _error = errorText(e);
        _loading = false;
      });
    }
  }
  List<Booking> get filteredBookings {
    if (selectedFilter == 'Chờ thanh toán') {
      return _allBookings.where((b) => b.awaitingPayment).toList();
    }
    if (selectedFilter == 'Đã hủy') {
      return _allBookings.where((b) => b.status == 'Đã hủy').toList();
    }
    if (selectedFilter == 'Chờ xác nhận') {
      return _allBookings.where((b) => b.status == 'Chờ xác nhận').toList();
    }
    if (selectedFilter == 'Đã xác nhận') {
      return _allBookings.where((b) => b.status == 'Đã xác nhận').toList();
    }
    return _allBookings;
  }

  void cancelBooking(Booking booking) {
    final messenger = ScaffoldMessenger.of(context);
    if (!booking.canCustomerCancel) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            booking.cancelRestrictionMessage ??
                'Chỉ được phép hủy trước giờ ra sân ít nhất 1 tiếng.',
          ),
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Hủy đơn đặt sân?'),
          content: Text(
            'Bạn có chắc muốn hủy đơn tại ${booking.venue.name}? ${booking.payment == 'paid' ? 'Liên hệ chủ sân để hoàn tiền.' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: () async {
                final bool changed;
                try {
                  changed = await BookingStore.cancel(booking.id);
                } catch (e) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
                  return;
                }
                if (!changed) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Đơn đã thay đổi hoặc quá hạn hủy.'),
                    ),
                  );
                  return;
                }
                
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);

                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Đã hủy đơn đặt sân thành công.'),
                  ),
                );
              },
              child: const Text('Xác nhận hủy'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _allBookings.isEmpty) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(child: CircularProgressIndicator(color: AppTheme.green)),
      );
    }

    final bookings = filteredBookings;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Lịch đặt sân',
          style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
        ),
        backgroundColor: AppTheme.background,
        elevation: 0,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Quản lý các lượt đặt sân của bạn.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13),
                ),
                const SizedBox(height: 18),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('Tất cả'),
                      const SizedBox(width: 8),
                      _filterChip('Chờ thanh toán'),
                      const SizedBox(width: 8),
                      _filterChip('Chờ xác nhận'),
                      const SizedBox(width: 8),
                      _filterChip('Đã xác nhận'),
                      const SizedBox(width: 8),
                      _filterChip('Đã hủy'),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _reload,
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.green,
              onRefresh: _reload,
              child: bookings.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(height: 320, child: _buildEmptyState()),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: bookings.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        return _bookingCard(bookings[index]);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label) {
    final isSelected = selectedFilter == label;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          selectedFilter = label;
        });
      },
      selectedColor: AppTheme.green,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : AppTheme.navy,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      side: BorderSide(
        color: isSelected ? AppTheme.green : const Color(0xFFE2E8E1),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _bookingCard(Booking booking) {
    final isCancelled = booking.status == 'Đã hủy';
    final isApproved = booking.status == 'Đã xác nhận';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  booking.venue.name,
                  style: const TextStyle(
                    color: AppTheme.navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isCancelled
                      ? const Color(0xFFFCE8E6)
                      : isApproved
                      ? const Color(0xFFE5EFE6)
                      : const Color(0xFFFFF3D9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  booking.status,
                  style: TextStyle(
                    color: isCancelled
                        ? Colors.red.shade800
                        : isApproved
                        ? AppTheme.green
                        : const Color(0xFF91610A),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            booking.venue.address,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 15),
            child: Divider(color: Color(0xFFE7EBE5)),
          ),
          _detailRow(
            Icons.calendar_today_outlined,
            'Ngày chơi',
            booking.formattedDate,
          ),
          const SizedBox(height: 12),
          _detailRow(
            Icons.access_time,
            'Khung giờ',
            '${booking.startTime} - ${booking.endTime}',
          ),
          const SizedBox(height: 12),
          _detailRow(
            Icons.sports,
            'Loại sân',
            '${booking.venue.sport} · ${booking.venue.courtType}',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng tiền',
                  style: TextStyle(color: AppTheme.muted, fontSize: 13),
                ),
              ),
              Text(
                booking.formattedPrice,
                style: const TextStyle(
                  color: AppTheme.green,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Mã tham chiếu: ${booking.id}',
            style: const TextStyle(color: AppTheme.muted, fontSize: 11),
          ),
          Text('Sân ${booking.court} · ${booking.paymentLabel}'),
          if (booking.services.isNotEmpty)
            Text('Dịch vụ: ${booking.services.keys.join(', ')}'),
          if (booking.awaitingPayment)
            PaymentActions(key: ValueKey(booking.id), booking: booking),
          if (booking.canCustomerCancel)
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_calendar),
              label: const Text('Đổi lịch'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      BookingScreen(venue: booking.venue, original: booking),
                ),
              ),
            ),
          if (!isCancelled) ...[
            const SizedBox(height: 16),
            if (booking.canCustomerCancel)
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton(
                  onPressed: () => cancelBooking(booking),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Hủy đơn đặt sân (Trước giờ chơi ≥ 1 tiếng)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE0E4DF)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_clock_outlined,
                      size: 17,
                      color: AppTheme.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        booking.cancelRestrictionMessage ??
                            'Chỉ được hủy trước giờ ra sân ít nhất 1 tiếng.',
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.green),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: AppTheme.navy,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: const Color(0xFFE7EFE8),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.calendar_month_outlined,
                size: 38,
                color: AppTheme.green,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Chưa có đơn đặt sân',
              style: TextStyle(
                color: AppTheme.navy,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              selectedFilter == 'Tất cả'
                  ? 'Hãy chọn một sân và đặt lịch để xem thông tin tại đây.'
                  : 'Chưa có đơn nào thuộc trạng thái "$selectedFilter".',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
