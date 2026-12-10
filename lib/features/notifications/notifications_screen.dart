import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'notification_model.dart';
import 'notification_repository.dart';
import '../../core/session_api.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _repository = NotificationRepository();
  List<AppNotification> _notifications = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final notifs = await _repository.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifs;
        _error = null;
        _isLoading = false;
      });
      if (notifs.any((n) => !n.isRead)) {
        await _repository.markAllAsRead();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Thông báo',
          style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.green))
          : RefreshIndicator(
              color: AppTheme.green,
              onRefresh: _loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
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
                            onPressed: _loadData,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  if (_notifications.isEmpty)
                    _emptyState()
                  else
                    ..._notifications.map(_notificationItem),
                ],
              ),
            ),
    );
  }
  Widget _notificationItem(AppNotification notif) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: notif.isRead ? Colors.white : const Color(0xFFF2F7F3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: notif.isRead ? const Color(0xFFE7EBE5) : const Color(0xFFC7E2CE),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFE5EFE6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.sports, color: AppTheme.green, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notif.title,
                  style: const TextStyle(
                    color: AppTheme.navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  notif.body,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${notif.createdAt.day.toString().padLeft(2, '0')}/${notif.createdAt.month.toString().padLeft(2, '0')} ${notif.createdAt.hour.toString().padLeft(2, '0')}:${notif.createdAt.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Text(
          'Không có thông báo mới nào.',
          style: TextStyle(color: AppTheme.muted),
        ),
      ),
    );
  }
}