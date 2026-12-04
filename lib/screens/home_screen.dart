import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/widgets/filter_bar.dart';
import 'package:miplanestudio/widgets/mode_switch.dart';
import 'package:miplanestudio/widgets/prerequisites_dialog.dart';
import 'package:miplanestudio/widgets/subject_card.dart';
import 'package:miplanestudio/widgets/subject_editor_dialog.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Plan de Estudio'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(64),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ModeSwitch(),
          ),
        ),
      ),
      body: provider.loaded
          ? const _PlanBody()
          : const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Cargando plan de estudio'),
                ],
              ),
            ),
    );
  }
}

class _PlanBody extends StatelessWidget {
  const _PlanBody();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FilterBar(),
        if (provider.loadError != null || provider.saveError != null)
          _MessageBanner(
            message: provider.saveError ?? provider.loadError!,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Text(
                provider.editMode
                    ? 'En Edición podés agregar materias, cambiar sus datos, elegir correlativas o eliminarlas.'
                    : 'En Solo Lectura, tocá o hacé clic en una materia para cambiar su estado: Pendiente, En curso y Aprobado.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ),
        ),
        if (provider.editMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    key: const ValueKey('add-subject'),
                    onPressed: () => _addSubject(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar materia'),
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: _SubjectBoard(
            subjects: provider.visibleSubjects,
            catalog: provider.subjects,
            editMode: provider.editMode,
          ),
        ),
      ],
    );
  }
}

class _SubjectBoard extends StatelessWidget {
  const _SubjectBoard({
    required this.subjects,
    required this.catalog,
    required this.editMode,
  });

  final List<Subject> subjects;
  final List<Subject> catalog;
  final bool editMode;

  @override
  Widget build(BuildContext context) {
    if (subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No hay materias para este filtro.'),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final wide = constraints.maxWidth >= 900;
        final contentWidth = wide
            ? (constraints.maxWidth - 32).clamp(0, 1120).toDouble()
            : constraints.maxWidth - 32;
        final columns = contentWidth >= 760 ? 2 : 1;
        final cardWidth = columns == 1
            ? contentWidth
            : (contentWidth - spacing) / 2;
        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final subject in subjects)
                  SizedBox(
                    width: cardWidth,
                    child: SubjectCard(
                      key: ValueKey('subject-${subject.code}'),
                      subject: subject,
                      evaluation: evaluateEnrollment(subject, catalog),
                      prerequisitesText: prerequisitesLabel(subject, catalog),
                      editMode: editMode,
                      onCycle: () => _cycle(context, subject.id),
                      onEdit: () => _edit(context, subject),
                      onPrerequisites: () => _editPrerequisites(context, subject),
                      onDelete: () => _delete(context, subject),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF5C3B00)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFF3D2800),
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _addSubject(BuildContext context) async {
  final draft = await showSubjectEditorDialog(context: context);
  if (draft == null || !context.mounted) {
    return;
  }
  final message = context.read<SubjectProvider>().addSubject(draft);
  _showMessage(context, message);
}

Future<void> _edit(BuildContext context, Subject subject) async {
  final draft = await showSubjectEditorDialog(context: context, subject: subject);
  if (draft == null || !context.mounted) {
    return;
  }
  final message = context.read<SubjectProvider>().updateSubject(subject.id, draft);
  _showMessage(context, message);
}

Future<void> _editPrerequisites(BuildContext context, Subject subject) async {
  final provider = context.read<SubjectProvider>();
  final selected = await showPrerequisitesDialog(
    context: context,
    subject: subject,
    catalog: provider.subjects,
  );
  if (selected == null || !context.mounted) {
    return;
  }
  final message = context.read<SubjectProvider>().updatePrerequisites(
    subject.id,
    selected,
  );
  _showMessage(context, message);
}

Future<void> _delete(BuildContext context, Subject subject) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Eliminar materia'),
        content: Text(
          '¿Eliminar ${subject.code} — ${subject.name}? También se quitará de las correlativas de las demás materias.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      );
    },
  );
  if (confirmed == true && context.mounted) {
    context.read<SubjectProvider>().deleteSubject(subject.id);
  }
}

void _cycle(BuildContext context, String id) {
  final message = context.read<SubjectProvider>().cycleStatus(id);
  _showMessage(context, message);
}

void _showMessage(BuildContext context, String? message) {
  if (message == null || !context.mounted) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
