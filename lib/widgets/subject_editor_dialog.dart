import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:provider/provider.dart';

Future<SubjectDraft?> showSubjectEditorDialog({
  required BuildContext context,
  Subject? subject,
}) {
  return showDialog<SubjectDraft>(
    context: context,
    builder: (context) => _SubjectEditorDialog(subject: subject),
  );
}

class _SubjectEditorDialog extends StatefulWidget {
  const _SubjectEditorDialog({this.subject});

  final Subject? subject;

  @override
  State<_SubjectEditorDialog> createState() => _SubjectEditorDialogState();
}

class _SubjectEditorDialogState extends State<_SubjectEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _yearController;
  late final TextEditingController _periodController;
  late SubjectStatus _status;
  late DegreeLevel _degreeLevel;

  @override
  void initState() {
    super.initState();
    final subject = widget.subject;
    _codeController = TextEditingController(text: subject?.code ?? '');
    _nameController = TextEditingController(text: subject?.name ?? '');
    final termParts = parseSubjectTerm(subject?.term ?? '');
    _yearController = TextEditingController(text: termParts.year);
    _periodController = TextEditingController(text: termParts.period);
    _status = subject?.status ?? SubjectStatus.pendiente;
    _degreeLevel = subject?.degreeLevel ?? DegreeLevel.pregrado;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _yearController.dispose();
    _periodController.dispose();
    super.dispose();
  }

  void _save() {
    if (_formKey.currentState?.validate() != true) {
      return;
    }
    Navigator.of(context).pop(
      SubjectDraft(
        code: _codeController.text,
        name: _nameController.text,
        term: formatSubjectTerm(
          year: _yearController.text,
          period: _periodController.text,
        ),
        status: _status,
        degreeLevel: _degreeLevel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.subject != null;
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(editing ? 'Editar materia' : 'Nueva materia'),
      // El contenido queda dentro del IntrinsicWidth de AlertDialog, así que
      // evitamos anidar viewports propios y usamos el scroll del diálogo.
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Código',
                hintText: 'MAT101',
              ),
              validator: (value) {
                final code = (value ?? '').trim().toUpperCase();
                if (!RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$').hasMatch(code)) {
                  return 'Usá de 2 a 16 letras o números. Ejemplo: MAT101.';
                }
                final taken = context.read<SubjectProvider>().subjects.any(
                  (subject) =>
                      subject.id != widget.subject?.id && subject.code == code,
                );
                if (taken) {
                  return 'Ya existe una materia con el código $code.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Escribí el nombre de la materia.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('subject-year-field'),
              controller: _yearController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Año',
                hintText: '1',
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Ingresá el año.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('subject-period-field'),
              controller: _periodController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Periodo',
                hintText: '1',
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Ingresá el periodo.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SubjectStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: [
                for (final status in SubjectStatus.values)
                  DropdownMenuItem(value: status, child: Text(status.label)),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _status = value);
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DegreeLevel>(
              initialValue: _degreeLevel,
              decoration: const InputDecoration(labelText: 'Nivel'),
              items: [
                for (final level in DegreeLevel.values)
                  DropdownMenuItem(value: level, child: Text(level.label)),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _degreeLevel = value);
                }
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Cursando y Promocionado solo se permiten si las correlativas ya están promocionadas.',
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
