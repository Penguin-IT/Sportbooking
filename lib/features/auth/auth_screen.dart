import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/session_api.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();

  bool register = false;
  bool busy = false;
  String message = '';

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
  if (busy) return;

  final mail = email.text.trim();
  final pass = password.text;

  if (!mail.contains('@') || pass.isEmpty || (register && pass.length < 8)) {
    setState(() {
      message = 'Nhập email hợp lệ. Mật khẩu mới cần ít nhất 8 ký tự.';
    });
    return;
  }

  setState(() {
    busy = true;
    message = '';
  });

  try {
    final UserCredential result;

    if (register) {
      result = await auth.createUserWithEmailAndPassword(
        email: mail,
        password: pass,
      );
    } else {
      result = await auth.signInWithEmailAndPassword(
        email: mail,
        password: pass,
      );
    }

    final user = result.user;
    if (user == null) {
      throw const ApiError('Không lấy được thông tin tài khoản.');
    }

    if (!user.emailVerified) {
      if (mounted) setState(() => register = false);

      try {
        await user.sendEmailVerification();
      } finally {
        await auth.signOut();
      }

      if (mounted) {
        setState(() {
          message = 'Đã gửi thư xác nhận đến $mail. '
              'Hãy mở thư rồi quay lại đăng nhập.';
        });
      }
    }

    
  } on FirebaseAuthException catch (e) {
    final text = switch (e.code) {
      'email-already-in-use' => 'Email này đã được đăng ký.',
      'invalid-email' => 'Địa chỉ email không hợp lệ.',
      'weak-password' => 'Mật khẩu chưa đủ mạnh.',
      'invalid-credential' || 'wrong-password' || 'user-not-found' =>
        'Email hoặc mật khẩu chưa đúng.',
      'too-many-requests' => 'Bạn thao tác quá nhiều lần. Hãy thử lại sau.',
      'network-request-failed' => 'Không kết nối được Firebase. Hãy kiểm tra mạng.',
      'operation-not-allowed' => 'Hãy bật Email/Password trong Firebase Console.',
      _ => e.message ?? 'Không thể xác thực tài khoản.',
    };

    if (mounted) setState(() => message = text);
  } catch (e) {
    if (mounted) setState(() => message = errorText(e));
  } finally {
    if (mounted) setState(() => busy = false);
  }
}

  @override
  Widget build(BuildContext context) {
    final title = register ? 'Tạo tài khoản' : 'Đăng nhập';
    return Scaffold(
      appBar: AppBar(title: const Text('SportBooking')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 20),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: password,
              obscureText: true,
              onSubmitted: (_) => submit(),
              decoration: const InputDecoration(labelText: 'Mật khẩu'),
            ),
            const SizedBox(height: 20),
            if (message.isNotEmpty) Text(message),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? 'Đang xử lý…' : title),
            ),
            TextButton(
              onPressed: busy ? null : () => setState(() {
                register = !register;
                message = '';
              }),
              child: Text(register ? 'Đã có tài khoản? Đăng nhập' : 'Tạo tài khoản mới'),
            ),
          ],
        ),
      ),
    );
  }
}