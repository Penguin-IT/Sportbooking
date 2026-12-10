import 'venue_model.dart';

const initialVenues = <Venue>[
  Venue(
    id: 'venue_001',
    name: 'Sân bóng Thành Công',
    address: 'Quận 10, TP. Hồ Chí Minh',
    sport: 'Bóng đá',
    courtType: 'Sân 5 người',
    pricePerHour: 350000,
    rating: 4.8,
    description:
        'Cụm sân bóng phù hợp cho các trận giao hữu, đá cùng bạn bè và hoạt động đội nhóm.',
    amenities: [
      'Bãi giữ xe',
      'Phòng thay đồ',
      'Nhà vệ sinh',
      'Khu vực nghỉ ngơi',
    ],
  ),
  Venue(
    id: 'venue_002',
    name: 'Cụm sân cầu lông Green',
    address: 'Quận 3, TP. Hồ Chí Minh',
    sport: 'Cầu lông',
    courtType: 'Sân trong nhà',
    pricePerHour: 90000,
    rating: 4.7,
    description:
        'Không gian chơi cầu lông trong nhà, phù hợp cho tập luyện và giao lưu.',
    amenities: [
      'Bãi giữ xe',
      'Phòng thay đồ',
      'Nước uống',
    ],
  ),
  Venue(
    id: 'venue_003',
    name: 'CLB Tennis Lan Anh',
    address: 'Quận 10, TP. Hồ Chí Minh',
    sport: 'Tennis',
    courtType: 'Mặt sân cứng tiêu chuẩn',
    pricePerHour: 220000,
    rating: 4.9,
    description:
        'Sân ngoài trời có hệ thống đèn chiếu sáng cao áp, mặt sân phẳng chuẩn thi đấu.',
    amenities: [
      'Bãi đỗ ô tô',
      'Căng tin',
      'Tắm nước nóng',
      'Trọng tài',
    ],
  ),
  Venue(
    id: 'venue_004',
    name: 'Sân bóng rổ Dynamic Arena',
    address: 'Bình Thạnh, TP. Hồ Chí Minh',
    sport: 'Bóng rổ',
    courtType: 'Sân sàn gỗ trong nhà',
    pricePerHour: 280000,
    rating: 4.6,
    description:
        'Mặt sàn gỗ giảm chấn chấn thương, trụ rổ tiêu chuẩn điều chỉnh được độ cao.',
    amenities: [
      'Máy lạnh',
      'Bóng thi đấu',
      'Bãi giữ xe',
      'Khán đài mini',
    ],
  ),
  Venue(
    id: 'venue_005',
    name: 'Pickleball Point Club',
    address: 'Quận 7, TP. Hồ Chí Minh',
    sport: 'Pickleball',
    courtType: 'Sân ngoài trời có mái che',
    pricePerHour: 150000,
    rating: 4.8,
    description:
        'Cụm 4 sân Pickleball có mái che thông thoáng, cho thuê vợt và bóng đạt chuẩn.',
    amenities: [
      'Thuê vợt và bóng',
      'Khu vực nghỉ ngơi',
      'Wifi miễn phí',
      'Nước tăng lực',
    ],
  ),
];