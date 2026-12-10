import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

FirebaseAuth get auth => FirebaseAuth.instance;

const bookingApi = String.fromEnvironment('PAYMENT_API');


typedef SportSession = ({String uid, String role, bool isAdmin, bool isOwner});


String resolveApiUrl(String path) {
  if (path.isEmpty) return '';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  final base = Uri.tryParse(bookingApi);
  if (base == null || base.host.isEmpty) return path;
  return base.resolve(path).toString();
}


final sportSessions = auth.idTokenChanges().asyncMap<SportSession?>((user) async {
  if (user == null || !user.emailVerified) return null;

  final token = await user.getIdTokenResult();
  final claimRole = token.claims?['sport_role'] as String?;
  String role = claimRole == 'admin'
      ? 'admin'
      : (claimRole == 'owner' ? 'owner' : 'customer');


  if (role != 'admin') {
    try {
      final me = await bookingRequest('me', {});
      final serverRole = me['role'] as String?;
      if (serverRole == 'admin' || serverRole == 'owner' || serverRole == 'customer') {
        role = serverRole!;
      }
    } catch (_) {
      // Nếu server tạm chưa chạy, giữ nguyên role từ Firebase claim.
    }
  }

  return (
    uid: user.uid,
    role: role,
    isAdmin: role == 'admin',
    isOwner: role == 'owner',
  );
}).distinct();

class ApiError implements Exception {
  const ApiError(this.message);

  final String message;

  @override
  String toString() => message;
}

String errorText(Object error) {
  if (error is ApiError) return error.message;
  if (error is StateError) return error.message;

  if (error is TimeoutException) {
    return 'Máy chủ phản hồi quá chậm. Vui lòng thử lại.';
  }

  if (error is FirebaseAuthException) {
    return error.message ?? 'Không lấy được thông tin đăng nhập.';
  }

  return 'Chưa kết nối được máy chủ. Vui lòng thử lại.';
}

bool isAllowedApiUrl(Uri? uri) {
  if (uri == null || uri.host.isEmpty) return false;
  if (uri.scheme == 'https') return true;

  return kDebugMode &&
      uri.scheme == 'http' &&
      const {'10.0.2.2', 'localhost', '127.0.0.1'}.contains(uri.host);
}

Future bookingRequest(
  String action,
  Map<String, dynamic> body,
) async {
  final user = auth.currentUser;
  if (user == null) {
    throw const ApiError('Bạn cần đăng nhập.');
  }

  final base = Uri.tryParse(bookingApi);
  if (!isAllowedApiUrl(base)) {
    throw const ApiError('Hãy kiểm tra PAYMENT_API trong config.team.json.');
  }

  final token = await user.getIdToken();
  if (token == null || token.isEmpty) {
    throw const ApiError('Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại.');
  }

  final response = await http.post(
    base!.resolve('/api/$action'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: jsonEncode(body),
  ).timeout(const Duration(seconds: 30));

  final text = utf8.decode(response.bodyBytes);

  if (response.statusCode != 200) {
    var message = 'Máy chủ trả lỗi ${response.statusCode}.';

    try {
      final data = jsonDecode(text);
      if (data is Map && data['error'] is String) {
        message = data['error'] as String;
      }
    } on FormatException {
      // Flask hoặc máy chủ trung gian có thể trả về HTML.
    }

    throw ApiError(message);
  }

  return Map<String, dynamic>.from(jsonDecode(text) as Map);
}