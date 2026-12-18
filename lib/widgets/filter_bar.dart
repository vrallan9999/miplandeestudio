import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final filter in SubjectFilter.values)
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
                    fontWeight: FontWeight.w800,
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
                  onSelected: (_) => provider.setFilter(filter),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
