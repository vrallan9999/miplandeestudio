import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

const _statusFilters = [
  SubjectFilter.habilitadas,
  SubjectFilter.pendientes,
  SubjectFilter.enCurso,
  SubjectFilter.aprobadas,
];

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final scheme = Theme.of(context).colorScheme;
    final levels = provider.availableLevels;
    final years = provider.availableYears;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Wrap(
            spacing: 8,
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
                      key: ValueKey('level-option-${level.name}'),
                    ),
                ],
                isSelected: (provider, level) =>
                    provider.isLevelSelected(level),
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
                      key: ValueKey('year-option-$year'),
                    ),
                ],
                isSelected: (provider, year) => provider.isYearSelected(year),
                onToggle: provider.toggleYear,
              ),
              Container(
                key: const ValueKey('filter-separator'),
                width: 1,
                height: 28,
                color: const Color(0xFFCBD5E1),
              ),
              for (final filter in _statusFilters)
                FilterChip(
                  key: ValueKey('filter-${filter.name}'),
                  label: Text('${filter.label} (${provider.countFor(filter)})'),
                  selected: provider.filter == filter,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  labelStyle: TextStyle(
                    color: provider.filter == filter
                        ? scheme.onPrimary
                        : const Color(0xFF101418),
                    fontWeight: FontWeight.w400,
                    fontSize: 14,
                  ),
                  selectedColor: scheme.primary,
                  backgroundColor: scheme.surface,
                  side: BorderSide(
                    color: provider.filter == filter
                        ? scheme.primary
                        : const Color(0xFF101418),
                    width: 1.4,
                  ),
                  onSelected: (_) => provider.toggleFilter(filter),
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
    required this.key,
  });

  final T value;
  final String label;
  final Key key;
}

class _CheckboxDropdown<T> extends StatelessWidget {
  const _CheckboxDropdown({
    required this.buttonKey,
    required this.label,
    required this.allSelected,
    required this.selectedCount,
    required this.options,
    required this.isSelected,
    required this.onToggle,
  });

  final Key buttonKey;
  final String label;
  final bool allSelected;
  final int selectedCount;
  final List<_DropdownOption<T>> options;
  final bool Function(SubjectProvider provider, T value) isSelected;
  final ValueChanged<T> onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
          Builder(
            builder: (context) {
              final provider = context.watch<SubjectProvider>();
              return KeyedSubtree(
                key: option.key,
                child: CheckboxMenuButton(
                  value: isSelected(provider, option.value),
                  closeOnActivate: false,
                  onChanged: (_) => onToggle(option.value),
                  child: Text(option.label),
                ),
              );
            },
          ),
      ],
      builder: (context, controller, child) {
        return OutlinedButton(
          key: buttonKey,
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 38),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: const Color(0xFF101418),
            side: const BorderSide(color: Color(0xFF101418), width: 1.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(width: 6),
              Text(
                allSelected ? 'Todos' : '$selectedCount/${options.length}',
                style: TextStyle(
                  color: allSelected ? scheme.primary : const Color(0xFF44505E),
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                controller.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 20,
              ),
            ],
          ),
        );
      },
    );
  }
}
