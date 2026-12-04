import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

class ModeSwitch extends StatelessWidget {
  const ModeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            selectedBackgroundColor: scheme.onPrimary,
            selectedForegroundColor: scheme.primary,
            side: BorderSide(color: scheme.onPrimary, width: 1.6),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            minimumSize: const Size(48, 44),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          segments: [
            ButtonSegment<bool>(
              value: false,
              label: const Text('Solo Lectura'),
              icon: const Icon(Icons.visibility_outlined),
              tooltip: 'Solo Lectura',
            ),
            ButtonSegment<bool>(
              value: true,
              label: const Text('Edición'),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edición',
            ),
          ],
          selected: {provider.editMode},
          onSelectionChanged: (selection) {
            provider.setEditMode(selection.first);
          },
        ),
      ),
    );
  }
}
