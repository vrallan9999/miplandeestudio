import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

const _neutralBadgeForeground = Color(0xFF44505E);
const _neutralBadgeBackground = Color(0xFFF1F3F6);
const _neutralBadgeBorder = Color(0xFFD8DEE6);

const _gateBackground = Color(0xFFF7F8FA);
const _gateBorder = Color(0xFFDCE1E8);
const _gateForeground = Color(0xFF334155);

const _prerequisiteApprovedForeground = Color(0xFF334155);
const _prerequisiteApprovedBackground = Color(0xFFFFFFFF);
const _prerequisiteApprovedBorder = Color(0xFFCBD5E1);
const _prerequisitePendingForeground = Color(0xFF64748B);
const _prerequisitePendingBackground = Color(0xFFF1F5F9);
const _prerequisitePendingBorder = Color(0xFFE2E8F0);

const _deleteDangerForeground = Color(0xFF8E1212);
const _lockApprovedForeground = Color(0xFF085C32);
const _lockPendingForeground = Color(0xFF8E1212);

class SubjectCard extends StatefulWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    required this.evaluation,
    required this.prerequisites,
    required this.editMode,
    this.onCycle,
    this.onEdit,
    this.onPrerequisites,
    this.onDelete,
  });

  final Subject subject;
  final EnrollmentEvaluation evaluation;
  final List<PrerequisiteStatus> prerequisites;
  final bool editMode;
  final VoidCallback? onCycle;
  final VoidCallback? onEdit;
  final VoidCallback? onPrerequisites;
  final VoidCallback? onDelete;

  @override
  State<SubjectCard> createState() => _SubjectCardState();
}

class _SubjectCardState extends State<SubjectCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    final theme = Theme.of(context);
    final statusColors = _statusColors(subject.status);
    final hasPrerequisites = widget.prerequisites.isNotEmpty;
    final allApproved =
        hasPrerequisites &&
        widget.prerequisites.every((prerequisite) => prerequisite.approved);
    final card = Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColors.border, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Badge(
                  key: ValueKey('code-badge-${subject.code}'),
                  label: subject.code,
                  foreground: _neutralBadgeForeground,
                  background: _neutralBadgeBackground,
                  border: _neutralBadgeBorder,
                ),
                _Badge(
                  key: ValueKey('status-badge-${subject.code}'),
                  label: subject.status.label,
                  foreground: statusColors.foreground,
                  background: statusColors.background,
                  border: statusColors.foreground,
                ),
                _Badge(
                  key: ValueKey('level-badge-${subject.code}'),
                  label: subject.degreeLevel.label,
                  foreground: _neutralBadgeForeground,
                  background: _neutralBadgeBackground,
                  border: _neutralBadgeBorder,
                ),
                _Badge(
                  key: ValueKey('term-badge-${subject.code}'),
                  label: subject.term,
                  foreground: _neutralBadgeForeground,
                  background: _neutralBadgeBackground,
                  border: _neutralBadgeBorder,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    subject.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ),
                if (hasPrerequisites)
                  IconButton(
                    key: ValueKey('prerequisite-toggle-${subject.code}'),
                    tooltip: _expanded
                        ? 'Ocultar correlativas'
                        : 'Mostrar correlativas',
                    onPressed: () => setState(() => _expanded = !_expanded),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    icon: Icon(
                      _expanded ? Icons.lock_open_outlined : Icons.lock_outline,
                      color: allApproved
                          ? _lockApprovedForeground
                          : _lockPendingForeground,
                    ),
                  ),
              ],
            ),
            if (hasPrerequisites && _expanded) ...[
              const SizedBox(height: 5),
              _GateBanner(
                subjectCode: subject.code,
                evaluation: widget.evaluation,
                prerequisites: widget.prerequisites,
              ),
            ],
            if (widget.editMode) ...[
              const SizedBox(height: 5),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _CardAction(
                    icon: Icons.edit_outlined,
                    label: 'Editar',
                    onPressed: widget.onEdit,
                  ),
                  _CardAction(
                    icon: Icons.account_tree_outlined,
                    label: 'Correlativas',
                    onPressed: widget.onPrerequisites,
                  ),
                  _CardAction(
                    icon: Icons.delete_outline,
                    label: 'Eliminar',
                    onPressed: widget.onDelete,
                    danger: true,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    if (widget.editMode) {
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
          onTap: widget.onCycle,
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
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
        foregroundColor: danger ? _deleteDangerForeground : null,
        side: danger ? const BorderSide(color: _deleteDangerForeground) : null,
      ),
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class _GateBanner extends StatelessWidget {
  const _GateBanner({
    required this.subjectCode,
    required this.evaluation,
    required this.prerequisites,
  });

  final String subjectCode;
  final EnrollmentEvaluation evaluation;
  final List<PrerequisiteStatus> prerequisites;

  @override
  Widget build(BuildContext context) {
    final blocked = evaluation.blocked;
    final title = blocked ? 'Bloqueada' : 'Habilitada para cursar';
    return Container(
      key: ValueKey('gate-$subjectCode'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _gateBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gateBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                blocked ? Icons.lock_outline : Icons.lock_open_outlined,
                color: _gateForeground,
                size: 16,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _gateForeground,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          if (prerequisites.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final prerequisite in prerequisites)
                  _PrerequisiteChip(
                    key: ValueKey(
                      'prerequisite-$subjectCode-${prerequisite.code}',
                    ),
                    prerequisite: prerequisite,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PrerequisiteChip extends StatelessWidget {
  const _PrerequisiteChip({super.key, required this.prerequisite});

  final PrerequisiteStatus prerequisite;

  @override
  Widget build(BuildContext context) {
    final approved = prerequisite.approved;
    final foreground = approved
        ? _prerequisiteApprovedForeground
        : _prerequisitePendingForeground;
    final background = approved
        ? _prerequisiteApprovedBackground
        : _prerequisitePendingBackground;
    final border = approved
        ? _prerequisiteApprovedBorder
        : _prerequisitePendingBorder;
    final name = prerequisite.name;
    final displayLabel = name != null && name.trim().isNotEmpty
        ? name.trim()
        : prerequisite.code;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            approved ? Icons.check_circle_outline : Icons.lock_outline,
            color: foreground,
            size: 12,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w400,
                fontSize: 11.5,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) {
      return chip;
    }
    return Tooltip(
      message: '${name.trim()} (${prerequisite.code})',
      child: chip,
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    super.key,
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w400,
          fontSize: 12.5,
          height: 1.2,
        ),
      ),
    );
  }
}

class _StatusColors {
  const _StatusColors({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;
}

_StatusColors _statusColors(SubjectStatus status) => switch (status) {
  SubjectStatus.aprobado => const _StatusColors(
    foreground: Color(0xFF085C32),
    background: Color(0xFFE5F6EC),
    border: Color(0xFF7FB89A),
  ),
  SubjectStatus.enCurso => const _StatusColors(
    foreground: Color(0xFF0A2F66),
    background: Color(0xFFE4ECF8),
    border: Color(0xFF8CAAD6),
  ),
  SubjectStatus.pendiente => const _StatusColors(
    foreground: Color(0xFF5C3B00),
    background: Color(0xFFFFF3D6),
    border: Color(0xFFD9B25F),
  ),
};
