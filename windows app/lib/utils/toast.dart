import 'package:flutter/material.dart';

/// Simple toast utility using [ScaffoldMessenger].
/// Use `showToast(context, 'message', success: true)` to show a success toast.
void showToast(BuildContext context, String message, {bool success = true, Duration? duration}) {
  final scaffold = ScaffoldMessenger.of(context);
  scaffold.hideCurrentSnackBar();
  scaffold.showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: success ? Colors.green.shade700 : Colors.red.shade700,
    duration: duration ?? const Duration(seconds: 3),
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  ));
}
