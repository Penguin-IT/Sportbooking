import '../../core/session_api.dart';
import 'promotion_model.dart';

class PromotionRepository {
  static String? preferredCode;

  List<Promotion> _parse(Map<String, dynamic> data) => [
    for (final item in data['rows'] as List)
      Promotion.fromMap(Map<String, dynamic>.from(item as Map)),
  ];
  Future<List<Promotion>> getPromotions() async =>
      _parse(await bookingRequest('my_coupons', {}));

  Future<List<Promotion>> getAdminPromotions() async =>
      _parse(await bookingRequest('coupon_list', {}));

  Future<void> savePromotion({
    required String code,
    required String title,
    required String description,
    required int percent,
    required int maxDiscount,
    required int minOrder,
    required DateTime expires,
    required String audience,
    required int perUser,
  }) async {
    await bookingRequest('coupon_save', {
      'code': code,
      'title': title,
      'description': description,
      'percent': percent,
      'maxDiscount': maxDiscount,
      'minOrder': minOrder,
      'expires': expires.toIso8601String().substring(0, 10),
      'audience': audience,
      'perUser': perUser,
    });
  }

  Future<void> toggleActive(String code, bool active) async {
    await bookingRequest('coupon_toggle', {'code': code, 'active': active});
  }

  Future<void> deletePromotion(String code) async {
    await bookingRequest('coupon_delete', {'code': code});
  }

  Future<void> grant(String code, String email, int uses) async {
    await bookingRequest('coupon_grant', {
      'code': code,
      'email': email,
      'uses': uses,
    });
  }
}