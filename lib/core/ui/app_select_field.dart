import 'package:material_ui/material_ui.dart';

import '../l10n/account_strings.dart';
import 'app_theme.dart';

Widget _choiceLabel(Widget child) => child is Text
    ? Text(
  child.data ?? child.textSpan?.toPlainText() ?? '',
  style: child.style,
  textAlign: child.textAlign,
  softWrap: true,
)
    : child;

/// Single-choice buttons that wrap instead of squeezing or clipping labels.
class AppChoiceGroup<T> extends StatelessWidget {
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  const AppChoiceGroup({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
  });
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in segments)
        ChoiceChip(
          key: ValueKey('choice-option:${option.value}'),
          avatar: option.icon,
          label: _choiceLabel(option.label ?? Text('${option.value}')),
          showCheckmark: false,
          selected: selected.contains(option.value),
          onSelected: onSelectionChanged == null || !option.enabled
              ? null
              : (_) => onSelectionChanged!({option.value}),
        ),
    ],
  );
}

/// A form-aware picker with a separate label and a scrollable, full-width list.
/// Parent value changes, reset, disabled states and validation stay in sync.
class AppSelectField<T> extends FormField<T> {
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final String lang;

  AppSelectField({
    super.key,
    super.initialValue,
    required this.items,
    required this.onChanged,
    required this.lang,
    this.decoration = const InputDecoration(),
    FormFieldValidator<T>? validator,
    super.onSaved,
    bool enabled = true,
  }) : super(
    enabled: enabled && onChanged != null,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (value) =>
    value != null && !items.any((item) => item.value == value)
        ? accountText(
      lang,
      'Choose an available option.',
      'Válassz az elérhető lehetőségek közül.',
      'Alege o opțiune disponibilă.',
    )
        : validator?.call(value),
    builder: (state) => (state as _AppSelectFieldState<T>).buildField(),
  );

  @override
  FormFieldState<T> createState() => _AppSelectFieldState<T>();
}

class _AppSelectFieldState<T> extends FormFieldState<T> {
  bool _opening = false;
  AppSelectField<T> get field => widget as AppSelectField<T>;

  @override
  void didUpdateWidget(covariant AppSelectField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != field.initialValue)
      setValue(field.initialValue);
  }

  Future<void> _open() async {
    if (_opening || !field.enabled || field.items.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _opening = true);
    try {
      final selected = await showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => _ChoiceSheet<T>(
          label:
          field.decoration.label ?? Text(field.decoration.labelText ?? ''),
          items: List.of(field.items),
          selected: value,
          lang: field.lang,
        ),
      );
      if (!mounted ||
          selected == null ||
          !field.enabled ||
          !field.items.any((item) => item.value == selected && item.enabled))
        return;
      didChange(selected);
      field.onChanged?.call(selected);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Widget buildField() {
    final matches = field.items.where((item) => item.value == value);
    final selected = matches.isEmpty ? null : matches.first;
    final label =
        field.decoration.label ??
            (field.decoration.labelText == null
                ? null
                : Text(field.decoration.labelText!));
    final hint = accountText(field.lang, 'Choose…', 'Válassz…', 'Alege…');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ...[
            DefaultTextStyle.merge(
              style: const TextStyle(fontWeight: FontWeight.w600),
              child: label,
            ),
            const SizedBox(height: 8),
          ],
          Semantics(
            button: true,
            enabled: field.enabled,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('select-field-button'),
                onTap: field.enabled && !_opening && field.items.isNotEmpty
                    ? _open
                    : null,
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  isEmpty: false,
                  decoration: field.decoration.copyWith(
                    labelText: field.decoration.label == null ? '' : null,
                    label: field.decoration.label == null
                        ? null
                        : const SizedBox.shrink(),
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    enabled: field.enabled,
                    errorText: errorText,
                    errorMaxLines: 5,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            color: field.enabled && selected != null
                                ? NutriColors.foreground
                                : NutriColors.muted,
                          ),
                          child: selected == null
                              ? Text(hint)
                              : _choiceLabel(selected.child),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.expand_more_rounded,
                        color: NutriColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceSheet<T> extends StatelessWidget {
  final Widget label;
  final List<DropdownMenuItem<T>> items;
  final T? selected;
  final String lang;
  const _ChoiceSheet({
    required this.label,
    required this.items,
    required this.selected,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
        maxWidth: 560,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: DefaultTextStyle.merge(
                    style: Theme.of(context).textTheme.titleLarge,
                    child: label,
                  ),
                ),
                IconButton(
                  key: const Key('close-selection'),
                  tooltip: accountText(lang, 'Close', 'Bezárás', 'Închide'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              key: const Key('selection-options'),
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = items[index], active = item.value == selected;
                return Semantics(
                  selected: active,
                  checked: active,
                  inMutuallyExclusiveGroup: true,
                  enabled: item.enabled,
                  child: Material(
                    color: active
                        ? NutriColors.primary.withValues(alpha: .12)
                        : NutriColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      key: ValueKey('selection-option:${item.value}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: item.enabled
                          ? () => Navigator.pop(context, item.value)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: DefaultTextStyle.merge(
                                style: TextStyle(
                                  color: item.enabled
                                      ? NutriColors.foreground
                                      : NutriColors.muted,
                                ),
                                child: _choiceLabel(item.child),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(
                              active
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: active
                                  ? NutriColors.primary
                                  : NutriColors.muted,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
