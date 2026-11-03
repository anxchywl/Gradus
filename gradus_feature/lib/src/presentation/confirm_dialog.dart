import 'package:flutter/material.dart';
import 'package:numer_ui/compat.dart';

import '../l10n/gradus_strings.dart';

// dismissed means false, tapping outside is not agreement
Future<bool> confirmDestructiveAction(
  BuildContext context, {
  required String message,
}) {
  final strings = GradusStrings.of(context);
  return showNumerConfirm(
    context,
    title: message,
    confirmLabel: strings.delete,
    destructive: true,
  );
}
