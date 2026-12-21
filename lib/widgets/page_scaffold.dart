import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.topPadding = 24,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final double topPadding;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.background,
    child: DefaultTextStyle.merge(
      style: const TextStyle(decoration: TextDecoration.none),
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          topPadding,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    ),
  );
}
