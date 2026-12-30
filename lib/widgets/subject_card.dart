import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/widgets/subject_name_callout.dart';
import 'package:provider/provider.dart';

const _neutralBadgeForeground = Color(0xFF44505E);
const _neutralBadgeBackground = Color(0xFFF1F3F6);
const _neutralBadgeBorder = Color(0xFFD8DEE6);

const _lockButtonBackground = Color(0xFFFFFFFF);
const _lockButtonBorder = Color(0xFFD8DEE6);

const _prerequisiteApprovedForeground = Color(0xFF334155);
const _prerequisiteApprovedBackground = Color(0xFFFFFFFF);
const _prerequisiteApprovedBorder = Color(0xFFCBD5E1);
const _prerequisitePendingForeground = Color(0xFF64748B);
const _prerequisitePendingBackground = Color(0xFFF1F5F9);
const _prerequisitePendingBorder = Color(0xFFE2E8F0);
const _prerequisiteApprovedIcon = Color(0xFF085C32);
const _prerequisitePendingIcon = Color(0xFF8E1212);

const _deleteDangerForeground = Color(0xFF8E1212);
const _lockApprovedForeground = Color(0xFF085C32);
const _lockPendingForeground = Color(0xFF8E1212);
const _pendingBlockedFill = Color(0xFFFEF0F0);

/// Etiqueta compacta de año para la tarjeta: "1º Año", "2º Año", etc.
String formatSubjectYearChip(Subject subject) {
  final year = subjectYearKey(subject).trim();
  if (year.isEmpty) {
    return 'SIN AÑO';
  }
  final number = int.tryParse(year);
  if (number == null) {
    return '${year.toUpperCase()} Año';
  }
  return '$numberº Año';
}

class SubjectCard extends StatefulWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    required this.evaluation,
    required this.prerequisites,
    this.onStatusChanged,
    this.onEdit,
    this.onPrerequisites,
    this.onDelete,
  });

  final Subject subject;
  final EnrollmentEvaluation evaluation;
  final List<PrerequisiteStatus> prerequisites;
  final ValueChanged<SubjectStatus>? onStatusChanged;
  final VoidCallback? onEdit;
  final VoidCallback? onPrerequisites;
  final VoidCallback? onDelete;

  @override
  State<SubjectCard> createState() => _SubjectCardState();
}

class _SubjectCardState extends State<SubjectCard> {
  bool _expanded = false;

  @override
  void dispose() {
    SubjectNameCallout.dismissForCode(widget.subject.code);
    super.dispose();
  }

  void _showFullName(BuildContext anchorContext) {
    if (!anchorContext.mounted) {
      return;
    }
    SubjectNameCallout.show(
      anchorContext: anchorContext,
      code: widget.subject.code,
      name: widget.subject.name,
    );
  }

  Future<void> _chooseStatus() async {
    final selected = await showDialog<SubjectStatus>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text('Elegir estado'),
          children: [
            for (final status in SubjectStatus.values)
              SimpleDialogOption(
                key: ValueKey('subject-status-option-${status.storageValue}'),
                onPressed: () => Navigator.of(dialogContext).pop(status),
                child: Row(
                  children: [
                    Icon(
                      status == widget.subject.status
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(status.label),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (selected == null || !mounted) {
      return;
    }
    widget.onStatusChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    final theme = Theme.of(context);
    final statusColors = _statusColors(subject.status);
    final blockedPending =
        subject.status == SubjectStatus.pendiente && widget.evaluation.blocked;
    final cardFill = blockedPending ? _pendingBlockedFill : statusColors.fill;
    final hasPrerequisites = widget.prerequisites.isNotEmpty;
    final allApproved =
        hasPrerequisites &&
        widget.prerequisites.every((prerequisite) => prerequisite.approved);
    final statusBadge = _Badge(
      key: ValueKey('status-badge-${subject.code}'),
      label: subject.status.label,
      foreground: statusColors.foreground,
      background: statusColors.background,
      border: statusColors.foreground,
    );
    final interactiveStatusBadge = widget.onStatusChanged == null
        ? statusBadge
        : Semantics(
            button: true,
            label:
                '${subject.status.label}. Tocá para elegir el estado de ${subject.name}.',
            child: InkWell(
              key: ValueKey('cycle-${subject.code}'),
              borderRadius: BorderRadius.circular(999),
              onTap: _chooseStatus,
              child: statusBadge,
            ),
          );
    final card = Card(
      margin: EdgeInsets.zero,
      color: cardFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColors.border, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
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
                          interactiveStatusBadge,
                          _Badge(
                            key: ValueKey('year-badge-${subject.code}'),
                            label: formatSubjectYearChip(subject),
                            foreground: _neutralBadgeForeground,
                            background: _neutralBadgeBackground,
                            border: _neutralBadgeBorder,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Altura fija para que las tarjetas colapsadas midan lo
                      // mismo con o sin el botón de correlativas.
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 24),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Builder(
                            builder: (titleContext) => InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => _showFullName(titleContext),
                              child: Text(
                                subject.name,
                                key: ValueKey('subject-title-${subject.code}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasPrerequisites)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: IconButton(
                      key: ValueKey('prerequisite-toggle-${subject.code}'),
                      tooltip: _expanded
                          ? 'Ocultar correlativas'
                          : 'Mostrar correlativas',
                      onPressed: () => setState(() => _expanded = !_expanded),
                      style: IconButton.styleFrom(
                        backgroundColor: _lockButtonBackground,
                        foregroundColor: allApproved
                            ? _lockApprovedForeground
                            : _lockPendingForeground,
                        side: const BorderSide(color: _lockButtonBorder),
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 48),
                        maximumSize: const Size(48, 48),
                        fixedSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.standard,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      iconSize: 26,
                      icon: Icon(
                        Icons.account_tree_outlined,
                        color: allApproved
                            ? _lockApprovedForeground
                            : _lockPendingForeground,
                      ),
                    ),
                  )
                else
                  // Reserva el mismo ancho que ocupa el botón de correlativas
                  // para que todas las tarjetas colapsadas midan lo mismo.
                  const SizedBox(width: 54),
              ],
            ),
            if (hasPrerequisites && _expanded) ...[
              const SizedBox(height: 5),
              _PrerequisiteChips(
                subjectCode: subject.code,
                prerequisites: widget.prerequisites,
              ),
            ],
            _CardEditActions(
              onEdit: widget.onEdit,
              onPrerequisites: widget.onPrerequisites,
              onDelete: widget.onDelete,
            ),
          ],
        ),
      ),
    );

    return card;
  }
}

/// Acciones de edición aisladas para que alternar el modo no reconstruya la
/// tarjeta completa ni recalcule sus correlativas.
class _CardEditActions extends StatelessWidget {
  const _CardEditActions({
    required this.onEdit,
    required this.onPrerequisites,
    required this.onDelete,
  });

  final VoidCallback? onEdit;
  final VoidCallback? onPrerequisites;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final editMode = context.select<SubjectProvider, bool>(
      (provider) => provider.editMode,
    );
    if (!editMode) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Wrap(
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

class _PrerequisiteChips extends StatelessWidget {
  const _PrerequisiteChips({
    required this.subjectCode,
    required this.prerequisites,
  });

  final String subjectCode;
  final List<PrerequisiteStatus> prerequisites;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      key: ValueKey('gate-$subjectCode'),
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final prerequisite in prerequisites)
          _PrerequisiteChip(
            key: ValueKey('prerequisite-$subjectCode-${prerequisite.code}'),
            prerequisite: prerequisite,
          ),
      ],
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
            approved ? Icons.check_circle : Icons.lock,
            color: approved
                ? _prerequisiteApprovedIcon
                : _prerequisitePendingIcon,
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
                fontSize: 10.5,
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
          fontSize: 11.5,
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
    required this.fill,
  });

  final Color foreground;
  final Color background;
  final Color border;
  final Color fill;
}

_StatusColors _statusColors(SubjectStatus status) => switch (status) {
  SubjectStatus.aprobado => const _StatusColors(
    foreground: Color(0xFF085C32),
    background: Color(0xFFE5F6EC),
    border: Color(0xFF7FB89A),
    fill: Color(0xFFF3FAF6),
  ),
  SubjectStatus.enCurso => const _StatusColors(
    foreground: Color(0xFF0A2F66),
    background: Color(0xFFE4ECF8),
    border: Color(0xFF8CAAD6),
    fill: Color(0xFFF3F8FE),
  ),
  SubjectStatus.pendiente => const _StatusColors(
    foreground: Color(0xFF5C3B00),
    background: Color(0xFFFFF3D6),
    border: Color(0xFFD9B25F),
    fill: Color(0xFFFFFAEE),
  ),
};
