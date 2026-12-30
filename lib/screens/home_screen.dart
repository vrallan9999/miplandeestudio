import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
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
    final state = context
        .select<SubjectProvider, ({String careerName, bool loaded})>(
          (provider) =>
              (careerName: provider.careerName, loaded: provider.loaded),
        );
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: _CareerTitle(
          name: state.careerName,
          onEdit: () => _editCareerName(context),
        ),
        actions: [
          const _EditActions(),
          const Padding(
            padding: EdgeInsets.only(left: 4, right: 12),
            child: Center(child: ModeSwitch()),
          ),
        ],
      ),
      body: state.loaded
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
    final state = context
        .select<
          SubjectProvider,
          ({
            String? loadError,
            String? saveError,
            List<Subject> visibleSubjects,
            SubjectIndex catalogIndex,
          })
        >(
          (provider) => (
            loadError: provider.loadError,
            saveError: provider.saveError,
            visibleSubjects: provider.visibleSubjects,
            catalogIndex: provider.catalogIndex,
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FilterBar(),
        if (state.loadError != null || state.saveError != null)
          _MessageBanner(message: state.saveError ?? state.loadError!),
        const _AddSubjectBar(),
        Expanded(
          child: _SubjectBoard(
            subjects: state.visibleSubjects,
            catalogIndex: state.catalogIndex,
          ),
        ),
      ],
    );
  }
}

/// Acciones del AppBar que dependen del modo. Vive en una posición fija para
/// que activar/desactivar el modo no recree al resto de los widgets vecinos.
class _EditActions extends StatelessWidget {
  const _EditActions();

  @override
  Widget build(BuildContext context) {
    final editMode = context.select<SubjectProvider, bool>(
      (provider) => provider.editMode,
    );
    if (!editMode) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('excel-template-button'),
          tooltip: 'Exportar Plan',
          icon: const Icon(Icons.download_outlined),
          onPressed: () => _downloadTemplate(context),
        ),
        IconButton(
          key: const ValueKey('excel-import-button'),
          tooltip: 'Importar Plan',
          icon: const Icon(Icons.upload_file_outlined),
          onPressed: () => _importFromExcel(context),
        ),
      ],
    );
  }
}

/// Barra exclusiva del modo edición. Mantenerla siempre en la misma posición
/// evita que el tablero y las tarjetas se desmonten al alternar el modo.
class _AddSubjectBar extends StatelessWidget {
  const _AddSubjectBar();

  @override
  Widget build(BuildContext context) {
    final editMode = context.select<SubjectProvider, bool>(
      (provider) => provider.editMode,
    );
    if (!editMode) {
      return const SizedBox.shrink();
    }
    return Padding(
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
    );
  }
}

class _SubjectBoard extends StatelessWidget {
  const _SubjectBoard({required this.subjects, required this.catalogIndex});

  static const _lazyThreshold = 8;

  final List<Subject> subjects;
  final SubjectIndex catalogIndex;

  Widget _buildCard(BuildContext context, Subject subject, double cardWidth) {
    return SizedBox(
      key: ValueKey('subject-slot-${subject.code}'),
      width: cardWidth,
      child: SubjectCard(
        key: ValueKey('subject-${subject.code}'),
        subject: subject,
        evaluation: catalogIndex.evaluateEnrollment(subject),
        prerequisites: catalogIndex.evaluatePrerequisites(subject),
        onStatusChanged: (status) => _setStatus(context, subject.id, status),
        onEdit: () => _edit(context, subject),
        onPrerequisites: () => _editPrerequisites(context, subject),
        onDelete: () => _delete(context, subject),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    if (subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No hay materias para este filtro.'),
        ),
      );
    }

    const spacing = 12.0;
    // Usamos el ancho de la ventana en lugar de LayoutBuilder para que los
    // cambios de alto (como mostrar la barra de edición) no reconstruyan las
    // tarjetas ni recalculen sus correlativas.
    final viewWidth = MediaQuery.sizeOf(context).width;
    // En Android el primer frame puede llegar con ancho 0 antes de que la
    // ventana publique sus métricas. Evitamos calcular anchos negativos.
    final availableWidth = viewWidth - 24;
    if (availableWidth <= 0) {
      return const SizedBox.shrink();
    }
    final wide = viewWidth >= 900;
    final contentWidth = wide
        ? availableWidth.clamp(0.0, 1120.0).toDouble()
        : availableWidth;
    final columns = contentWidth >= 760 ? 2 : 1;
    final cardWidth = columns == 1
        ? contentWidth
        : (contentWidth - spacing) / 2;
    final padding = EdgeInsets.fromLTRB(12, 4, 12, bottomInset + 28.0);

    // Para planes chicos conservamos un scroll simple; con planes grandes
    // construimos solo las filas visibles y evaluamos sus correlativas al
    // vuelo, evitando armar decenas de tarjetas en cada cambio de estado.
    if (subjects.length <= _lazyThreshold) {
      return Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: padding,
          child: Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              for (final subject in subjects)
                _buildCard(context, subject, cardWidth),
            ],
          ),
        ),
      );
    }

    final rowCount = (subjects.length + columns - 1) ~/ columns;
    return ListView.builder(
      key: const PageStorageKey('subject-board-list'),
      padding: padding,
      itemCount: rowCount,
      itemBuilder: (_, rowIndex) {
        final start = rowIndex * columns;
        final end = (start + columns).clamp(0, subjects.length);
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: rowIndex == rowCount - 1 ? 0 : spacing,
            ),
            child: SizedBox(
              width: contentWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = start; index < end; index++) ...[
                    if (index > start) SizedBox(width: spacing),
                    _buildCard(context, subjects[index], cardWidth),
                  ],
                ],
              ),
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
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _CareerTitle extends StatelessWidget {
  const _CareerTitle({required this.name, required this.onEdit});

  final String name;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final editable = context.select<SubjectProvider, bool>(
      (provider) => provider.editMode,
    );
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

void _setStatus(BuildContext context, String id, SubjectStatus status) {
  final message = context.read<SubjectProvider>().setStatus(id, status);
  _showMessage(context, message);
}

Future<void> _downloadTemplate(BuildContext context) async {
  final provider = context.read<SubjectProvider>();
  final service = ExcelService();
  try {
    // La plantilla descargable es el plan actual completo, con las mismas
    // columnas que usa la importación.
    final bytes = service.buildExportBytes(provider.subjects);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Guardar plantilla Excel',
      fileName: ExcelService.exportFileName(DateTime.now()),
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
        fontWeight: FontWeight.w500,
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

void _showMessage(BuildContext context, String? message) {
  if (message == null || !context.mounted) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
