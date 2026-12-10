const bookingRules =
    'Chọn sân và khung giờ trong 90 ngày tới, mỗi lượt từ 1 đến 4 giờ. '
    'Được đổi ngày, giờ hoặc sân trong cùng địa điểm và hủy trước giờ chơi ít nhất 60 phút. '
    'Khi đổi lịch, thời lượng, dịch vụ và tổng tiền giữ nguyên. '
    'Không nhận đặt xuyên giờ nghỉ trưa 12:00 - 13:00. '
    'Đơn thanh toán online chờ cổng thanh toán xác nhận trước khi chủ sân duyệt. '
    'Nếu hủy đơn đã trả tiền, liên hệ chủ sân để xử lý hoàn tiền.';

const extras = {'Nước suối (1 chai)': 10000, 'Khăn thể thao (1 chiếc)': 15000};

const startHours = [6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21];
const lunchHour = 12;
String hourText(int hour) => '${hour.toString().padLeft(2, '0')}:00';
String dateKey(DateTime date) =>
    DateTime(date.year, date.month, date.day).toIso8601String();

bool allowedSlot(DateTime date, int hour, int duration) {
  final now = DateTime.now();
  return startHours.contains(hour) &&
      duration >= 1 &&
      duration <= 4 &&
      hour + duration <= 23 &&
      !(hour < lunchHour && hour + duration > lunchHour) &&
      DateTime(date.year, date.month, date.day, hour).isAfter(now) &&
      !DateTime(
        date.year,
        date.month,
        date.day,
      ).isAfter(DateTime(now.year, now.month, now.day + 90));
}

String dong(int amount) =>
    '${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.')}đ';
