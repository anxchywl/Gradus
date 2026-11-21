import 'package:flutter/material.dart';
import 'package:numer_ui/compat.dart';

import '../domain/semester.dart';
import '../l10n/gradus_strings.dart';
import 'gradus_widgets.dart';

enum _Field { name }

class SemesterForm extends StatefulWidget {
  const SemesterForm({
    super.key,
    required this.nextPosition,
    this.existing,
    this.onDelete,
    this.canDelete = false,
  });

  final int nextPosition;
  final Semester? existing;

  // an edited semester is removed from the sheet that opened it
  final VoidCallback? onDelete;

  // a term still holding courses stays, and the sheet says so
  final bool canDelete;

  @override
  State<SemesterForm> createState() => _SemesterFormState();
}

class _SemesterFormState extends State<SemesterForm> {
  final _formKey = GlobalKey<FormState>();
  final NumerSheetFocusMode _focus = NumerSheetFocusMode();
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  bool _isSubmitting = false;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _dismiss() {
    final delete = widget.onDelete;
    Navigator.of(context).pop();
    // the confirmation belongs to the screen, which outlives this sheet
    if (widget.canDelete) delete?.call();
  }

  void _submit() {
    // a second tap while the first is still popping would return two semesters
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    _isSubmitting = true;

    final existing = widget.existing;
    Navigator.of(context).pop(
      existing == null
          ? Semester(
              id: 'semester_${DateTime.now().microsecondsSinceEpoch}',
              name: _name.text.trim(),
              position: widget.nextPosition,
            )
          : existing.copyWith(name: _name.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = GradusStrings.of(context);
    // the buttons depend on the keyboard, so the form follows it as well
    _focus.setKeyboardVisible(MediaQuery.viewInsetsOf(context).bottom > 0);
    return ListenableBuilder(
      listenable: _focus,
      builder: (context, _) => NumerSheetBody(
        title: widget.existing == null
            ? strings.addSemester
            : strings.editSemester,
        focusMode: _focus,
        // one field, so its own submit button stays while typing
        primaryAction: _actions(strings),
        builder: (context) => Form(
          key: _formKey,
          child: GradusField(
            label: strings.semesterName,
            child: TextFormField(
              controller: _name,
              focusNode: _focus.nodeFor(_Field.name),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? strings.semesterNameRequired
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  // deleting is not what the keyboard is for, so it folds with the rest
  Widget _actions(GradusStrings strings) {
    final offersDelete = widget.onDelete != null && !_focus.isTyping;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradusFormActions(
          primaryLabel: strings.save,
          onPrimary: _submit,
          secondaryLabel: offersDelete ? strings.delete : null,
          onSecondary: offersDelete ? _dismiss : null,
          isSecondaryDestructive: true,
          isSecondaryEnabled: widget.canDelete,
        ),
        if (offersDelete && !widget.canDelete) ...[
          AppSpacing.verticalSm,
          GradusNote(text: strings.deleteSemesterBlocked),
        ],
      ],
    );
  }
}
