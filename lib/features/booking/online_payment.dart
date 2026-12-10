import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/session_api.dart';
import 'booking_model.dart';
import 'booking_store.dart';

String randomKey(int length) {
  final random = Random.secure();
  return List.generate(
    length,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

Future<String> updateCheckout(Booking booking, {bool open = false}) async {
  final result = await bookingRequest('checkout', {
    'id': booking.id,
    'open': open,
  });

  final state = result['state'] as String;

  if (open && state == 'pending') {
    final url = Uri.tryParse(result['url'] as String? ?? '');
    if (!isAllowedApiUrl(url)) {
      throw const ApiError('Cổng chưa trả về đường dẫn thanh toán hợp lệ.');
    }
    final opened = await launchUrl(url!, mode: LaunchMode.externalApplication);
    if (!opened) throw const ApiError('Không mở được trang thanh toán.');
  }

  if (state != booking.payment) BookingStore.changes.value++;

  return switch (state) {
    'paid' => 'Đã nhận thanh toán.',
    'expired' => 'Đơn đã hết thời gian giữ chỗ.',
    'failed' => 'Giao dịch không thành công.',
    _ => 'Đang chờ cổng thanh toán xác nhận.',
  };
}

class PaymentActions extends StatefulWidget {
  const PaymentActions({super.key, required this.booking});
  final Booking booking;

  @override
  State<PaymentActions> createState() => _PaymentActionsState();
}

class _PaymentActionsState extends State<PaymentActions> {
  bool busy = false;
  String note = '';

  Future<void> _pay() async {
    if (busy) return;
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final message = await updateCheckout(widget.booking, open: true);
      note = 'Hoàn tất trên trang thanh toán rồi quay lại app. $message';
    } catch (e) {
      note = errorText(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.booking.awaitingPayment) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: busy ? null : _pay,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Thanh toán ngay'),
          ),
        ),
        if (note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(note, style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}