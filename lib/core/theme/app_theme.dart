
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
class AppTheme {
  static const navy = Color(0xFF142820);
  static const green = Color(0xFF26734D);
  static const background = Color(0xFFF7F8F4);
  static const muted = Color(0xFF748078);

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: const PageTransitionsTheme(
  builders: { 
    TargetPlatform.android: SportPageTransition(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.windows: SportPageTransition(),
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.linux: SportPageTransition(),
  },
),
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
      ),
      fontFamily: 'Roboto',
    );
  }
}
class SportPageTransition extends PageTransitionsBuilder {
  const SportPageTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));

    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: curve.drive(
          Tween<Offset>(
            begin: const Offset(0.045, 0),
            end: Offset.zero,
          ),
        ),
        child: child,
      ),
    );
  }
}