import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissions {
  AppPermissions._();

  static Future<bool> requestLocation(BuildContext context) {
    return _request(
      context,
      Permission.locationWhenInUse,
      title: 'Cần quyền truy cập vị trí',
      rationale: 'Ứng dụng cần quyền GPS để định vị vị trí của bạn và tính khoảng cách tới các sân thể thao gần nhất.',
    );
  }

  static Future<bool> requestCamera(BuildContext context) {
    return _request(
      context,
      Permission.camera,
      title: 'Cần quyền truy cập Camera',
      rationale: 'Ứng dụng cần quyền Camera để bạn chụp ảnh trực tiếp khu vực sân thể thao.',
    );
  }

  static Future<bool> requestPhotos(BuildContext context) async {
    final status = await Permission.photos.request();
    if (status.isGranted || status.isLimited) return true;

    final storageStatus = await Permission.storage.request();
    if (storageStatus.isGranted) return true;

    if ((status.isPermanentlyDenied || storageStatus.isPermanentlyDenied) &&
        context.mounted) {
      await _showSettingsDialog(
        context,
        title: 'Cần quyền Thư viện ảnh',
        message: 'Bạn đã từ chối quyền truy cập ảnh. Hãy mở Cài đặt để bật lại quyền cho SportBooking.',
      );
    }
    return false;
  }

  static Future<bool> _request(
    BuildContext context,
    Permission permission, {
    required String title,
    required String rationale,
  }) async {
    final current = await permission.status;
    if (current.isGranted) return true;

    final result = await permission.request();
    if (result.isGranted) return true;

    if (context.mounted) {
      if (result.isPermanentlyDenied) {
        await _showSettingsDialog(context, title: title, message: rationale);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$title. $rationale')),
        );
      }
    }
    return false;
  }

  static Future<void> _showSettingsDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Để sau'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Mở Cài đặt'),
          ),
        ],
      ),
    );
  }
}