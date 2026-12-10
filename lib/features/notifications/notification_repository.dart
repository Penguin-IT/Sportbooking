import '../../core/session_api.dart';
import 'notification_model.dart';


class NotificationRepository {
  Future<List<AppNotification>> getNotifications() async {
    final data = await bookingRequest('notifications', {});
    return [
      for (final item in data['rows'] as List)
        AppNotification.fromMap(Map<String, dynamic>.from(item as Map)),
    ];
  }

  Future<int> unreadCount() async {
    final data = await bookingRequest('unread', {});
    return data['count'] as int;
  }

  Future<void> markAllAsRead() async {
    await bookingRequest('notifications_read', {});
  }
}