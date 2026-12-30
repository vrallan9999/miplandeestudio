import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: const Wrap(
            spacing: 4,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _TypeLevelFilter(),
              _YearPeriodFilter(),
              _StatusFilter(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Los filtros de estructura solo se reconstruyen cuando cambian opciones o
/// selecciones, no cuando se actualiza el estado de una materia.
class _TypeLevelFilter extends StatelessWidget {
  const _TypeLevelFilter();

  @override
  Widget build(BuildContext context) {
    context.select<SubjectProvider, int>(
      (provider) => provider.filterSelectionRevision,
    );
    final provider = context.read<SubjectProvider>();
    final allSelected = provider.allTypesSelected && provider.allLevelsSelected;
    return _FilterMenu(
      buttonKey: const ValueKey('type-level-dropdown-button'),
      indicatorKey: const ValueKey('type-level-filter-active-indicator'),
      label: 'Tipo y Nivel',
      allSelected: allSelected,
      menuChildren: [
        for (final type in provider.availableTypes)
          KeyedSubtree(
            key: ValueKey('type-option-${type.name}'),
            child: CheckboxMenuButton(
              value: provider.isTypeSelected(type),
              closeOnActivate: false,
              onChanged: (_) => provider.toggleType(type),
              child: Text(type.label),
            ),
          ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFD8DEE6)),
        for (final level in provider.availableLevels)
          KeyedSubtree(
            key: ValueKey('level-option-${level.name}'),
            child: CheckboxMenuButton(
              value: provider.isLevelSelected(level),
              closeOnActivate: false,
              onChanged: (_) => provider.toggleLevel(level),
              child: Text(level.label),
            ),
          ),
      ],
    );
  }
}

class _YearPeriodFilter extends StatelessWidget {
  const _YearPeriodFilter();

  @override
  Widget build(BuildContext context) {
    context.select<SubjectProvider, int>(
      (provider) => provider.filterSelectionRevision,
    );
    final provider = context.read<SubjectProvider>();
    return _CheckboxDropdown<SubjectYearPeriod>(
      buttonKey: const ValueKey('year-period-dropdown-button'),
      indicatorKey: const ValueKey('year-period-filter-active-indicator'),
      label: 'Año y Periodo',
      allSelected: provider.allYearPeriodsSelected,
      options: [
        for (final option in provider.availableYearPeriods)
          _DropdownOption(
            value: option,
            label: option.label,
            selected: provider.isYearPeriodSelected(option),
            key: ValueKey(_yearPeriodOptionKey(option)),
          ),
      ],
      onToggle: provider.toggleYearPeriod,
    );
  }
}

/// Único desplegable que escucha los cambios de estado para refrescar los
/// contadores sin reconstruir los demás filtros.
class _StatusFilter extends StatelessWidget {
  const _StatusFilter();

  @override
  Widget build(BuildContext context) {
    context.select<SubjectProvider, int>((provider) => provider.filterRevision);
    final provider = context.read<SubjectProvider>();
    return _CheckboxDropdown<SubjectFilter>(
      buttonKey: const ValueKey('status-dropdown-button'),
      indicatorKey: const ValueKey('status-filter-active-indicator'),
      label: 'Estado',
      allSelected: provider.allStatusFiltersSelected,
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
    );
  }
}

String _yearPeriodOptionKey(SubjectYearPeriod option) {
  if (option.year.isEmpty && option.period.isEmpty) {
    return 'year-period-option-sin-ano-periodo';
  }
  final year = option.year.isEmpty ? 'sin-ano' : option.year;
  final period = option.period.isEmpty ? 'sin-periodo' : option.period;
  return 'year-period-option-$year-$period';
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
    required this.indicatorKey,
    required this.label,
    required this.allSelected,
    required this.options,
    required this.onToggle,
  });

  final Key buttonKey;
  final Key indicatorKey;
  final String label;
  final bool allSelected;
  final List<_DropdownOption<T>> options;
  final ValueChanged<T> onToggle;

  @override
  Widget build(BuildContext context) {
    return _FilterMenu(
      buttonKey: buttonKey,
      indicatorKey: indicatorKey,
      label: label,
      allSelected: allSelected,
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
    );
  }
}

class _FilterMenu extends StatelessWidget {
  const _FilterMenu({
    required this.buttonKey,
    required this.indicatorKey,
    required this.label,
    required this.allSelected,
    required this.menuChildren,
  });

  final Key buttonKey;
  final Key indicatorKey;
  final String label;
  final bool allSelected;
  final List<Widget> menuChildren;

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
      menuChildren: menuChildren,
      builder: (context, controller, child) {
        return OutlinedButton(
          key: buttonKey,
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 6),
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
              if (!allSelected)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Container(
                    key: indicatorKey,
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              const SizedBox(width: 1),
              Icon(
                controller.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 16,
              ),
            ],
          ),
        );
      },
    );
  }
}
