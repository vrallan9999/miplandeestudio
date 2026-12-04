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
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: SubjectFilter.values.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = SubjectFilter.values[index];
          final selected = provider.filter == filter;
          return FilterChip(
            key: ValueKey('filter-${filter.name}'),
            label: Text(filter.label),
            selected: selected,
            showCheckmark: false,
            labelStyle: TextStyle(
              color: selected ? scheme.onPrimary : const Color(0xFF101418),
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
            selectedColor: scheme.primary,
            backgroundColor: scheme.surface,
            side: BorderSide(
              color: selected ? scheme.primary : const Color(0xFF101418),
              width: 1.4,
            ),
            onSelected: (_) => provider.setFilter(filter),
          );
        },
      ),
    );
  }
}
