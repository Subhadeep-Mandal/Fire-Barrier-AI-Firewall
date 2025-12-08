import 'package:flutter/material.dart';

enum AppBadgeVariant { success, warning, destructive, secondary }

class AppBadge extends StatelessWidget {
  final String text;
  final AppBadgeVariant variant;
  final EdgeInsetsGeometry padding;

  const AppBadge(this.text, {Key? key, this.variant = AppBadgeVariant.success, this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4)}) : super(key: key);

  Color _bgColor() {
    switch (variant) {
      case AppBadgeVariant.success:
        return Colors.green.shade800;
      case AppBadgeVariant.warning:
        return Colors.orange.shade900;
      case AppBadgeVariant.destructive:
        return Colors.red.shade700;
      case AppBadgeVariant.secondary:
      default:
        return Colors.grey.shade800;
    }
  }

  Color _textColor() => Colors.white;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(color: _bgColor(), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(color: _textColor(), fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
