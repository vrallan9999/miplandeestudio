import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

Future<List<String>?> showPrerequisitesDialog({
  required BuildContext context,
  required Subject subject,
  required List<Subject> catalog,
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (context) =>
        _PrerequisitesDialog(subject: subject, catalog: catalog),
  );
}

class _PrerequisitesDialog extends StatefulWidget {
  const _PrerequisitesDialog({required this.subject, required this.catalog});

  final Subject subject;
  final List<Subject> catalog;

  @override
  State<_PrerequisitesDialog> createState() => _PrerequisitesDialogState();
}

class _PrerequisitesDialogState extends State<_PrerequisitesDialog> {
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.subject.prerequisites.toSet();
  }

  String? get _cycleMessage {
    if (!prerequisitesCreateCycle(
      code: widget.subject.code,
      prerequisites: _selected.toList(),
      catalog: widget.catalog,
    )) {
      return null;
    }
    return 'Esas correlativas forman un ciclo. Elegí otra combinación.';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final options = widget.catalog
        .where((subject) => subject.id != widget.subject.id)
        .toList();
    final cycleMessage = _cycleMessage;
    final screen = MediaQuery.sizeOf(context);
    return AlertDialog(
      title: Text('Correlativas de ${widget.subject.code}'),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: screen.height * 0.55,
        ),
        child: options.isEmpty
            ? const Text('Todavía no hay otras materias para elegir.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Marcá las materias que hay que aprobar antes de cursar esta.',
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final option in options)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _selected.contains(option.code),
                            title: Text('${option.code} · ${option.name}'),
                            subtitle: Text(
                              '${option.status.label} · ${option.degreeLevel.label}',
                            ),
                            onChanged: (checked) {
                              setState(() {
                                if (checked ?? false) {
                                  _selected.add(option.code);
                                } else {
                                  _selected.remove(option.code);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                  if (cycleMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      cycleMessage,
                      style: TextStyle(
                        color: scheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: cycleMessage == null
              ? () => Navigator.of(context).pop(_selected.toList())
              : null,
          child: const Text('Guardar correlativas'),
        ),
      ],
    );
  }
}
