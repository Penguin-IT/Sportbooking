import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Trợ giúp & FAQ',
          style: TextStyle(
            color: AppTheme.navy,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
        children: [
          _faqItem(
            'Làm thế nào để đặt sân?',
            'Bạn chỉ cần chọn môn thể thao hoặc tìm sân trên Trang chủ, nhấn vào chi tiết sân, chọn ngày và khung giờ trống rồi ấn "Xác nhận đặt sân".',
          ),
          _faqItem(
            'Tôi có thể hủy lịch đặt không?',
            'Có, bạn có thể vào tab "Lịch đặt", chọn đơn sân tương ứng và nhấn "Hủy đơn đặt sân". Trạng thái sẽ được cập nhật ngay lập tức.',
          ),
          _faqItem(
            'Làm sao để lưu các sân tôi yêu thích?',
            'Tại thẻ của sân hoặc màn hình chi tiết, nhấn vào biểu tượng Trái tim. Sân sẽ xuất hiện trong tab "Yêu thích" của bạn.',
          ),
          _faqItem(
            'Thông tin liên hệ hỗ trợ',
            'Hotline bản Demo: 1900 6868\nEmail: hotro@sportbooking.demo\nThời gian hỗ trợ: 08:00 - 22:00 hàng ngày.',
          ),
        ],
      ),
    );
  }

  Widget _faqItem(String question, String answer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7EBE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(
              color: AppTheme.navy,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            answer,
            style: const TextStyle(
              color: AppTheme.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}