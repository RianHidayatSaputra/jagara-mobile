import 'package:flutter/material.dart';

/// Keeps scrollable content above the system navigation bar.
class BottomSafeBody extends StatelessWidget {
  const BottomSafeBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(top: false, child: child);
}
