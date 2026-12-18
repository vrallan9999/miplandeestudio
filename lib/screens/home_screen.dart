import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/backup_service.dart';
import 'package:miplanestudio/services/excel_service.dart';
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
        titleSpacing: 16,
        title: _CareerTitle(
          name: provider.careerName,
          editable: provider.editMode,
          onEdit: () => _editCareerName(context),
        ),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('backup-menu'),
            tooltip: 'Respaldo / Backup',
            icon: const Icon(Icons.backup_outlined),
            onSelected: (value) {
              if (value == 'export') {
                _exportBackup(context);
              } else if (value == 'restore') {
                _restoreBackup(context);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'export',
                child: Text('Exportar copia de seguridad'),
              ),
              PopupMenuItem(
                value: 'restore',
                child: Text('Restaurar copia de seguridad'),
              ),
            ],
          ),
          if (provider.editMode) ...[
            IconButton(
              key: const ValueKey('excel-template-button'),
              tooltip: 'Descargar plantilla Excel',
              icon: const Icon(Icons.download_outlined),
              onPressed: () => _downloadTemplate(context),
            ),
            IconButton(
              key: const ValueKey('excel-import-button'),
              tooltip: 'Importar desde Excel',
              icon: const Icon(Icons.upload_file_outlined),
              onPressed: () => _importFromExcel(context),
            ),
          ],
          const Padding(
            padding: EdgeInsets.only(left: 4, right: 12),
            child: Center(child: ModeSwitch()),
          ),
        ],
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
          _MessageBanner(message: provider.saveError ?? provider.loadError!),
        if (!provider.editMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Text(
                  'Tocá o hacé clic en una materia para cambiar su estado: Pendiente, En curso y Aprobado.',
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
                ),
              ),
            ),
          ),
        if (provider.editMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: FilledButton.icon(
                  key: const ValueKey('add-subject'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _addSubject(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Agregar materia'),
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
        const spacing = 12.0;
        final wide = constraints.maxWidth >= 900;
        final contentWidth = wide
            ? (constraints.maxWidth - 24).clamp(0, 1120).toDouble()
            : constraints.maxWidth - 24;
        final columns = contentWidth >= 760 ? 2 : 1;
        final cardWidth = columns == 1
            ? contentWidth
            : (contentWidth - spacing) / 2;
        return Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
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
                      onPrerequisites: () =>
                          _editPrerequisites(context, subject),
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
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF5C3B00)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFF3D2800),
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _CareerTitle extends StatelessWidget {
  const _CareerTitle({
    required this.name,
    required this.editable,
    required this.onEdit,
  });

  final String name;
  final bool editable;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final title = Text(name, maxLines: 1, overflow: TextOverflow.ellipsis);
    if (!editable) {
      return title;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Tooltip(
            message: 'Editar nombre de la carrera',
            child: InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: title,
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('edit-career-name'),
          tooltip: 'Editar nombre de la carrera',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.drive_file_rename_outline, size: 20),
          onPressed: onEdit,
        ),
      ],
    );
  }
}

Future<void> _editCareerName(BuildContext context) async {
  final provider = context.read<SubjectProvider>();
  var value = provider.careerName;
  final formKey = GlobalKey<FormState>();
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Nombre de la carrera'),
        scrollable: true,
        content: Form(
          key: formKey,
          child: TextFormField(
            key: const ValueKey('career-name-field'),
            initialValue: value,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Carrera',
              hintText: 'Ej. Licenciatura en Sistemas',
            ),
            onChanged: (text) => value = text,
            validator: (text) => (text ?? '').trim().isEmpty
                ? 'Escribí el nombre de la carrera.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('career-name-save'),
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(dialogContext).pop(value);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      );
    },
  );
  if (name == null || !context.mounted) {
    return;
  }
  provider.setCareerName(name);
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
  final draft = await showSubjectEditorDialog(
    context: context,
    subject: subject,
  );
  if (draft == null || !context.mounted) {
    return;
  }
  final message = context.read<SubjectProvider>().updateSubject(
    subject.id,
    draft,
  );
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

Future<void> _downloadTemplate(BuildContext context) async {
  final service = ExcelService();
  try {
    final bytes = service.buildTemplateBytes();
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Guardar plantilla Excel',
      fileName: 'plantilla_materias.xlsx',
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      bytes: bytes,
      windowsOptions: const WindowsOptions(saveExtensions: ['xlsx']),
    );
    if (savedUri == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Plantilla Excel descargada.')),
    );
  } catch (_) {
    if (context.mounted) {
      _showMessage(context, 'No se pudo guardar la plantilla Excel.');
    }
  }
}

Future<void> _importFromExcel(BuildContext context) async {
  final provider = context.read<SubjectProvider>();
  final service = ExcelService();
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile(
      dialogTitle: 'Elegir archivo Excel',
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
  } catch (_) {
    if (context.mounted) {
      _showMessage(context, 'No se pudo abrir el selector de archivos.');
    }
    return;
  }
  if (file == null || !context.mounted) {
    return;
  }

  final ExcelImportResult result;
  try {
    final bytes = await file.readAsBytes();
    result = service.parseBytes(bytes);
  } on FormatException catch (error) {
    if (context.mounted) {
      _showMessage(context, error.message.toString());
    }
    return;
  } catch (_) {
    if (context.mounted) {
      _showMessage(
        context,
        'No se pudo leer el archivo. Asegurate de que sea un Excel (.xlsx) válido.',
      );
    }
    return;
  }
  if (!context.mounted) {
    return;
  }

  if (result.subjects.isEmpty) {
    await _showImportErrorsDialog(context, result);
    return;
  }

  final mode = await _askImportMode(context, result);
  if (mode == null || !context.mounted) {
    return;
  }

  final report = provider.importSubjects(result.subjects, mode: mode);
  if (!context.mounted) {
    return;
  }
  await _showImportReportDialog(
    context,
    result: result,
    report: report,
    mode: mode,
  );
}

Future<SubjectImportMode?> _askImportMode(
  BuildContext context,
  ExcelImportResult result,
) {
  return showDialog<SubjectImportMode>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Importar desde Excel'),
        content: Text(
          'Se encontraron ${result.validRows} '
          '${result.validRows == 1 ? 'materia válida' : 'materias válidas'}'
          '${result.hasErrors ? ' y ${result.rejectedRows} '
                    '${result.rejectedRows == 1 ? 'fila con errores de formato que no se importará' : 'filas con errores de formato que no se importarán'}' : ''}. '
          '¿Qué querés hacer con el plan actual?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          OutlinedButton(
            key: const ValueKey('import-append'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(SubjectImportMode.append),
            child: const Text('Agregar a las materias existentes'),
          ),
          FilledButton(
            key: const ValueKey('import-replace'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(SubjectImportMode.replace),
            child: const Text('Reemplazar el plan actual'),
          ),
        ],
      );
    },
  );
}

Future<void> _showImportErrorsDialog(
  BuildContext context,
  ExcelImportResult result,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('No se importaron materias'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.hasErrors
                    ? 'Todas las filas tuvieron errores de formato:'
                    : 'El archivo no contiene filas de materias.',
              ),
              if (result.hasErrors) ...[
                const SizedBox(height: 8),
                for (final error in result.errors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $error'),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Aceptar'),
          ),
        ],
      );
    },
  );
}

Future<void> _showImportReportDialog(
  BuildContext context, {
  required ExcelImportResult result,
  required SubjectImportReport report,
  required SubjectImportMode mode,
}) {
  final warnings = <String>[];
  if (report.skippedDuplicates > 0) {
    warnings.add(
      'Se omitieron ${report.skippedDuplicates} '
      '${report.skippedDuplicates == 1 ? 'materia con un código que ya existía' : 'materias con códigos que ya existían'}.',
    );
  }
  for (final skipped in report.skippedInvalid) {
    warnings.add(skipped);
  }
  final modeLabel = mode == SubjectImportMode.replace
      ? 'reemplazando el plan anterior'
      : 'agregándolas a las materias existentes';

  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final warningStyle = theme.textTheme.bodyMedium?.copyWith(
        color: const Color(0xFF7A2E00),
        fontWeight: FontWeight.w700,
      );
      return AlertDialog(
        title: const Text('Importación completada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se importaron ${report.imported} '
                '${report.imported == 1 ? 'materia' : 'materias'} $modeLabel.',
              ),
              if (result.hasErrors) ...[
                const SizedBox(height: 12),
                Text(
                  'Filas con errores de formato (no se importaron):',
                  style: warningStyle,
                ),
                const SizedBox(height: 4),
                for (final error in result.errors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $error'),
                  ),
              ],
              if (warnings.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Avisos:', style: warningStyle),
                const SizedBox(height: 4),
                for (final warning in warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $warning', style: warningStyle),
                  ),
              ],
              if (report.reverted.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Volvieron a Pendiente por correlativas faltantes:',
                  style: warningStyle,
                ),
                const SizedBox(height: 4),
                for (final subject in report.reverted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $subject', style: warningStyle),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Aceptar'),
          ),
        ],
      );
    },
  );
}

Future<void> _exportBackup(BuildContext context) async {
  final provider = context.read<SubjectProvider>();
  final service = BackupService();
  try {
    final now = DateTime.now();
    final bytes = service.serialize(provider.subjects, now: now);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Guardar copia de seguridad',
      fileName: service.buildFileName(date: now),
      mimeType: 'application/json',
      bytes: bytes,
      windowsOptions: const WindowsOptions(saveExtensions: ['json']),
    );
    if (savedUri == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copia de seguridad exportada.')),
    );
  } catch (_) {
    if (context.mounted) {
      _showMessage(context, 'No se pudo exportar la copia de seguridad.');
    }
  }
}

Future<void> _restoreBackup(BuildContext context) async {
  final provider = context.read<SubjectProvider>();
  final service = BackupService();
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile(
      dialogTitle: 'Elegir copia de seguridad',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
  } catch (_) {
    if (context.mounted) {
      _showMessage(context, 'No se pudo abrir el selector de archivos.');
    }
    return;
  }
  if (file == null || !context.mounted) {
    return;
  }

  final List<Subject> subjects;
  try {
    final bytes = await file.readAsBytes();
    subjects = service.parseBytes(bytes);
  } on FormatException catch (error) {
    if (context.mounted) {
      _showMessage(context, error.message.toString());
    }
    return;
  } catch (_) {
    if (context.mounted) {
      _showMessage(
        context,
        'No se pudo leer el archivo. Asegurate de que sea una copia de seguridad válida.',
      );
    }
    return;
  }
  if (!context.mounted) {
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Restaurar copia de seguridad'),
        content: Text(
          'Se encontraron ${subjects.length} '
          '${subjects.length == 1 ? 'materia' : 'materias'} en "${file!.name}".\n\n'
          'Esto reemplazará el plan actual y no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('restore-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) {
    return;
  }

  final report = provider.importSubjects(
    subjects,
    mode: SubjectImportMode.replace,
  );
  if (!context.mounted) {
    return;
  }
  await _showRestoreReportDialog(context, report: report);
}

Future<void> _showRestoreReportDialog(
  BuildContext context, {
  required SubjectImportReport report,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final warningStyle = theme.textTheme.bodyMedium?.copyWith(
        color: const Color(0xFF7A2E00),
        fontWeight: FontWeight.w700,
      );
      return AlertDialog(
        title: const Text('Restauración completada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se restauraron ${report.imported} '
                '${report.imported == 1 ? 'materia' : 'materias'}.',
              ),
              if (report.skippedDuplicates > 0) ...[
                const SizedBox(height: 12),
                Text(
                  'Se omitieron ${report.skippedDuplicates} '
                  '${report.skippedDuplicates == 1 ? 'materia repetida' : 'materias repetidas'} del respaldo.',
                  style: warningStyle,
                ),
              ],
              if (report.skippedInvalid.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Materias omitidas:', style: warningStyle),
                const SizedBox(height: 4),
                for (final skipped in report.skippedInvalid)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $skipped', style: warningStyle),
                  ),
              ],
              if (report.reverted.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Volvieron a Pendiente por correlativas faltantes:',
                  style: warningStyle,
                ),
                const SizedBox(height: 4),
                for (final subject in report.reverted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $subject', style: warningStyle),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Aceptar'),
          ),
        ],
      );
    },
  );
}

void _showMessage(BuildContext context, String? message) {
  if (message == null || !context.mounted) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
