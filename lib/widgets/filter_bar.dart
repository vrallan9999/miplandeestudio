import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final levels = provider.availableLevels;
    final years = provider.availableYears;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _CheckboxDropdown<DegreeLevel>(
                buttonKey: const ValueKey('level-dropdown-button'),
                label: 'Nivel',
                allSelected: provider.allLevelsSelected,
                selectedCount: provider.selectedLevels.length,
                options: [
                  for (final level in levels)
                    _DropdownOption(
                      value: level,
                      label: level.label,
                      selected: provider.isLevelSelected(level),
                      key: ValueKey('level-option-${level.name}'),
                    ),
                ],
                onToggle: provider.toggleLevel,
              ),
              _CheckboxDropdown<String>(
                buttonKey: const ValueKey('year-dropdown-button'),
                label: 'Año',
                allSelected: provider.allYearsSelected,
                selectedCount: provider.selectedYears.length,
                options: [
                  for (final year in years)
                    _DropdownOption(
                      value: year,
                      label: formatSubjectYearLabel(year),
                      selected: provider.isYearSelected(year),
                      key: ValueKey('year-option-$year'),
                    ),
                ],
                onToggle: provider.toggleYear,
              ),
              _CheckboxDropdown<SubjectFilter>(
                buttonKey: const ValueKey('status-dropdown-button'),
                label: 'Estado',
                allSelected: provider.allStatusFiltersSelected,
                selectedCount: provider.selectedStatusFilters.length,
                options: [
                  for (final filter in statusFilterOptions)
                    _DropdownOption(
                      value: filter,
                      label: '${filter.label} (${provider.countFor(filter)})',
                      selected: provider.isStatusFilterSelected(filter),
                      key: ValueKey('status-option-${filter.name}'),
                    ),
                ],
                onToggle: provider.toggleStatusFilter,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DropdownOption<T> {
  const _DropdownOption({
    required this.value,
    required this.label,
    required this.selected,
    required this.key,
  });

  final T value;
  final String label;
  final bool selected;
  final Key key;
}

class _CheckboxDropdown<T> extends StatelessWidget {
  const _CheckboxDropdown({
    required this.buttonKey,
    required this.label,
    required this.allSelected,
    required this.selectedCount,
    required this.options,
    required this.onToggle,
  });

  final Key buttonKey;
  final String label;
  final bool allSelected;
  final int selectedCount;
  final List<_DropdownOption<T>> options;
  final ValueChanged<T> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0xFFD8DEE6)),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      menuChildren: [
        for (final option in options)
          KeyedSubtree(
            key: option.key,
            child: CheckboxMenuButton(
              value: option.selected,
              closeOnActivate: false,
              onChanged: (_) => onToggle(option.value),
              child: Text(option.label),
            ),
          ),
      ],
      builder: (context, controller, child) {
        return OutlinedButton(
          key: buttonKey,
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: const Color(0xFF101418),
            textStyle: theme.textTheme.labelLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
            side: const BorderSide(color: Color(0xFF101418), width: 1.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, maxLines: 1, softWrap: false),
              const SizedBox(width: 4),
              Text(
                allSelected ? 'Todos' : '$selectedCount/${options.length}',
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: allSelected ? scheme.primary : const Color(0xFF44505E),
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                controller.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 18,
              ),
            ],
          ),
        );
      },
    );
  }
}
