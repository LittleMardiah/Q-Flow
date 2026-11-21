import 'package:flutter/material.dart';

/// Route ringan 200 ms: fade + slide kecil, tanpa efek berlapis.
///
/// Durasi singkat dipilih agar tetap nyaman di perangkat T3 dan test widget
/// yang memakai durasi pump tetap.
class QFlowPageRoute<T> extends PageRouteBuilder<T> {
  QFlowPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog,
  }) : super(
         transitionDuration: const Duration(milliseconds: 200),
         reverseTransitionDuration: const Duration(milliseconds: 180),
         pageBuilder: (
           BuildContext context,
           Animation<double> animation,
           Animation<double> secondaryAnimation,
         ) => builder(context),
         transitionsBuilder:
             (
               BuildContext context,
               Animation<double> animation,
               Animation<double> secondaryAnimation,
               Widget child,
             ) {
               final Animation<double> curved = CurvedAnimation(
                 parent: animation,
                 curve: Curves.easeOutCubic,
                 reverseCurve: Curves.easeInCubic,
               );
               return FadeTransition(
                 opacity: curved,
                 child: SlideTransition(
                   position: Tween<Offset>(
                     begin: const Offset(0.025, 0),
                     end: Offset.zero,
                   ).animate(curved),
                   child: child,
                 ),
               );
             },
       );
}
