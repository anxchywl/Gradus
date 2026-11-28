import 'package:flutter/material.dart';
import 'package:numer_ui/compat.dart';

import '../config/gradus_scope.dart';
import '../l10n/gradus_strings.dart';

// the sheet mounts on the root navigator, above both scopes, so each is re-exposed
Future<T?> showGradusFormSheet<T>(
  BuildContext context, {
  required WidgetBuilder form,
}) {
  final scope = GradusScope.of(context);
  return showNumerFormSheet<T>(
    context,
    builder: (context) => GradusStringsScope(
      child: GradusScope(
        session: scope.session,
        controller: scope.controller,
        child: form(context),
      ),
    ),
  );
}
