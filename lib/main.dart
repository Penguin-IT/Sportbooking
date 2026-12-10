import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/session_api.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/favorites/favorites_store.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final app = await Firebase.initializeApp();
  debugPrint('Firebase project: ${app.options.projectId}');

  runApp(const SportBookingApp());
}

class SportBookingApp extends StatelessWidget {
  const SportBookingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SportSession?>(
      stream: sportSessions,
      builder: (context, snapshot) {
        final session = snapshot.data;
        final Widget home;

        if (snapshot.connectionState == ConnectionState.waiting) {
          home = const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else if (snapshot.hasError) {
          home = Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorText(snapshot.error!)),
                  TextButton(
                    onPressed: () => auth.signOut(),
                    child: const Text('Quay lại đăng nhập'),
                  ),
                ],
              ),
            ),
          );
        } else if (session == null) {
          home = const AuthScreen();
        } else {
          home = _SignedInHome(
            isAdmin: session.isAdmin,
            isOwner: session.isOwner,
          );
        }

        return MaterialApp(
          key: ValueKey(session),
          title: 'SportBooking',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: home,
        );
      },
    );
  }
}

class _SignedInHome extends StatefulWidget {
  const _SignedInHome({required this.isAdmin, required this.isOwner});

  final bool isAdmin;
  final bool isOwner;

  @override
  State<_SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<_SignedInHome> {
  late final Future<void> ready = FavoritesStore.init();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: ready,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(child: Text('${snapshot.error}')),
          );
        }

        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return HomeScreen(
          isAdmin: widget.isAdmin,
          isOwner: widget.isOwner,
        );
      },
    );
  }
}