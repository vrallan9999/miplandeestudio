import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

/// Selector compacto de modo: solo íconos con tooltip descriptivo, pensado
/// para compartir la fila superior con el nombre de la carrera.
class ModeSwitch extends StatelessWidget {
  const ModeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final editMode = context.select<SubjectProvider, bool>(
      (provider) => provider.editMode,
    );
    final scheme = Theme.of(context).colorScheme;
    return SegmentedButton<bool>(
      key: const ValueKey('mode-switch'),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        selectedBackgroundColor: scheme.onPrimary,
        selectedForegroundColor: scheme.primary,
        side: BorderSide(color: scheme.onPrimary, width: 1.4),
        minimumSize: const Size(42, 38),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: const [
        ButtonSegment<bool>(
          value: false,
          icon: Icon(Icons.visibility_outlined, semanticLabel: 'Solo Lectura'),
          tooltip: 'Solo Lectura',
        ),
        ButtonSegment<bool>(
          value: true,
          icon: Icon(Icons.edit_outlined, semanticLabel: 'Edición'),
          tooltip: 'Edición',
        ),
      ],
      selected: {editMode},
      onSelectionChanged: (selection) {
        context.read<SubjectProvider>().setEditMode(selection.first);
      },
    );
  }
}
