
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_booking/main.dart';

void main() {
  testWidgets('SportBooking khởi chạy thành công', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SportBookingApp());

    expect(find.text('SportBooking'), findsWidgets);
  });
}
