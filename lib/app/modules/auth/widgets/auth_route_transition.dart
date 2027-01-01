import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Smooth, luxury-feeling transition shared by every auth route
/// (`LOGIN`, `REGISTER`, `OTP`, `FOREGETPASSWORD`).
///
/// Pairs with the `Hero` tags inside `AuthScaffold` so the top hero image
/// cross-dissolves, the brand bar and rounded sheet stay locked in place, and
/// only the form content gently fades and glides horizontally.
class AuthRouteTransition extends CustomTransition {
  AuthRouteTransition();

  static const Duration duration = Duration(milliseconds: 360);

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.of(context).disableAnimations) {
      return child;
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubic,
      reverseCurve: Curves.easeInOutCubic,
    );

    final exitFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      ),
    );

    return FadeTransition(
      opacity: curved,
      child: FadeTransition(
        opacity: exitFade,
        child: child,
      ),
    );
  }
}
