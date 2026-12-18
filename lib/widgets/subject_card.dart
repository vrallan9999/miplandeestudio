import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

class SubjectCard extends StatelessWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    required this.evaluation,
    required this.prerequisitesText,
    required this.editMode,
    this.onCycle,
    this.onEdit,
    this.onPrerequisites,
    this.onDelete,
  });

  final Subject subject;
  final EnrollmentEvaluation evaluation;
  final String prerequisitesText;
  final bool editMode;
  final VoidCallback? onCycle;
  final VoidCallback? onEdit;
  final VoidCallback? onPrerequisites;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = _statusColors(subject.status);
    final card = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Badge(
                  label: subject.code,
                  foreground: const Color(0xFF071A36),
                  background: const Color(0xFFE4ECF8),
                  border: const Color(0xFF0A3D82),
                ),
                _Badge(
                  label: subject.status.label,
                  foreground: statusColors.foreground,
                  background: statusColors.background,
                  border: statusColors.foreground,
                ),
                _Badge(
                  label: subject.degreeLevel.label,
                  foreground: const Color(0xFF102033),
                  background: const Color(0xFFF4F7FB),
                  border: const Color(0xFF243246),
                ),
                _Badge(
                  label: subject.term,
                  foreground: const Color(0xFF243246),
                  background: const Color(0xFFF4F7FB),
                  border: const Color(0xFF5B6878),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subject.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              prerequisitesText,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13.5,
                height: 1.25,
                color: const Color(0xFF3A4654),
              ),
            ),
            if (evaluation.pending) ...[
              const SizedBox(height: 6),
              _GateBanner(evaluation: evaluation),
            ],
            if (editMode) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _CardAction(
                    icon: Icons.edit_outlined,
                    label: 'Editar',
                    onPressed: onEdit,
                  ),
                  _CardAction(
                    icon: Icons.account_tree_outlined,
                    label: 'Correlativas',
                    onPressed: onPrerequisites,
                  ),
                  _CardAction(
                    icon: Icons.delete_outline,
                    label: 'Eliminar',
                    onPressed: onDelete,
                    danger: true,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    if (editMode) {
      return card;
    }

    return Semantics(
      button: true,
      label:
          '${subject.name}. ${subject.status.label}. Tocá para cambiar el estado.',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('cycle-${subject.code}'),
          borderRadius: BorderRadius.circular(16),
          onTap: onCycle,
          child: card,
        ),
      ),
    );
  }
}

class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        iconSize: 17,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        foregroundColor: danger ? const Color(0xFF8E1212) : null,
        side: danger ? const BorderSide(color: Color(0xFF8E1212)) : null,
      ),
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _GateBanner extends StatelessWidget {
  const _GateBanner({required this.evaluation});

  final EnrollmentEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final blocked = evaluation.blocked;
    final foreground = blocked
        ? const Color(0xFF6F1010)
        : const Color(0xFF085C32);
    final background = blocked
        ? const Color(0xFFFDECEC)
        : const Color(0xFFE5F6EC);
    final title = blocked ? 'Bloqueada' : 'Habilitada para cursar';
    final detail = blocked
        ? 'Falta aprobar: ${evaluation.missingLabel}.'
        : 'Todas las correlativas están aprobadas.';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: foreground, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            blocked ? Icons.lock_outline : Icons.lock_open_outlined,
            color: foreground,
            size: 18,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.2,
                  ),
                ),
                Text(
                  detail,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 13,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.foreground,
    required this.background,
    required this.border,
  });

  final String label;
  final Color foreground;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
          height: 1.2,
        ),
      ),
    );
  }
}

class _StatusColors {
  const _StatusColors({required this.foreground, required this.background});

  final Color foreground;
  final Color background;
}

_StatusColors _statusColors(SubjectStatus status) => switch (status) {
  SubjectStatus.aprobado => const _StatusColors(
    foreground: Color(0xFF085C32),
    background: Color(0xFFE5F6EC),
  ),
  SubjectStatus.enCurso => const _StatusColors(
    foreground: Color(0xFF0A2F66),
    background: Color(0xFFE4ECF8),
  ),
  SubjectStatus.pendiente => const _StatusColors(
    foreground: Color(0xFF5C3B00),
    background: Color(0xFFFFF3D6),
  ),
};
