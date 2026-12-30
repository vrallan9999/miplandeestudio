import 'package:miplanestudio/models/subject.dart';

class MissingPrerequisite {
  const MissingPrerequisite({required this.code, this.name});

  final String code;
  final String? name;
}

class EnrollmentEvaluation {
  const EnrollmentEvaluation({
    required this.pending,
    required this.enabled,
    required this.missing,
  });

  final bool pending;
  final bool enabled;
  final List<MissingPrerequisite> missing;

  bool get blocked => pending && !enabled;

  String get missingLabel {
    if (missing.isEmpty) {
      return '';
    }
    return missing
        .map((item) {
          final name = item.name;
          if (name == null || name.isEmpty) {
            return '${item.code} (no está en el plan)';
          }
          return '$name (${item.code})';
        })
        .join(', ');
  }
}

String _normalizeCode(String code) => code.trim().toUpperCase();

/// Índice de materias por código para resolver correlativas en O(1).
///
/// Conserva la primera materia encontrada para cada código, igual que el
/// recorrido lineal previo de [findSubjectByCode].
class SubjectIndex {
  SubjectIndex(Iterable<Subject> catalog) {
    for (final subject in catalog) {
      _byCode.putIfAbsent(_normalizeCode(subject.code), () => subject);
    }
  }

  final Map<String, Subject> _byCode = {};

  Subject? findByCode(String code) => _byCode[_normalizeCode(code)];

  /// Reemplaza la entrada de la materia (usado al revertir estados durante la
  /// normalización del catálogo).
  void update(Subject subject) {
    _byCode[_normalizeCode(subject.code)] = subject;
  }

  EnrollmentEvaluation evaluateEnrollment(Subject subject) =>
      _evaluateWithLookup(subject, findByCode);

  List<PrerequisiteStatus> evaluatePrerequisites(Subject subject) =>
      _evaluatePrerequisitesWithLookup(subject, findByCode);
}

Subject? findSubjectByCode(List<Subject> catalog, String code) {
  final normalized = _normalizeCode(code);
  for (final subject in catalog) {
    if (subject.code == normalized) {
      return subject;
    }
  }
  return null;
}

EnrollmentEvaluation _evaluateWithLookup(
  Subject subject,
  Subject? Function(String code) lookup,
) {
  final missing = <MissingPrerequisite>[];
  for (final code in subject.prerequisites) {
    final requiredSubject = lookup(code);
    if (requiredSubject == null ||
        requiredSubject.status != SubjectStatus.aprobado) {
      missing.add(MissingPrerequisite(code: code, name: requiredSubject?.name));
    }
  }
  final pending = subject.status == SubjectStatus.pendiente;
  return EnrollmentEvaluation(
    pending: pending,
    enabled: pending && missing.isEmpty,
    missing: List.unmodifiable(missing),
  );
}

EnrollmentEvaluation evaluateEnrollment(
  Subject subject,
  List<Subject> catalog, {
  SubjectIndex? index,
}) {
  if (index != null) {
    return index.evaluateEnrollment(subject);
  }
  return _evaluateWithLookup(
    subject,
    (code) => findSubjectByCode(catalog, code),
  );
}

class PrerequisiteStatus {
  const PrerequisiteStatus({
    required this.code,
    required this.approved,
    this.name,
  });

  final String code;
  final bool approved;
  final String? name;
}

List<PrerequisiteStatus> _evaluatePrerequisitesWithLookup(
  Subject subject,
  Subject? Function(String code) lookup,
) {
  final statuses = <PrerequisiteStatus>[];
  for (final code in subject.prerequisites) {
    final requiredSubject = lookup(code);
    statuses.add(
      PrerequisiteStatus(
        code: requiredSubject?.code ?? code,
        approved: requiredSubject?.status == SubjectStatus.aprobado,
        name: requiredSubject?.name,
      ),
    );
  }
  return List.unmodifiable(statuses);
}

List<PrerequisiteStatus> evaluatePrerequisites(
  Subject subject,
  List<Subject> catalog, {
  SubjectIndex? index,
}) {
  if (index != null) {
    return index.evaluatePrerequisites(subject);
  }
  return _evaluatePrerequisitesWithLookup(
    subject,
    (code) => findSubjectByCode(catalog, code),
  );
}

/// Grafo de correlativas reutilizable para validar ciclos sin reconstruirlo en
/// cada interacción del diálogo.
class PrerequisiteGraph {
  PrerequisiteGraph(Iterable<Subject> catalog)
    : _edges = {
        for (final subject in catalog)
          _normalizeCode(subject.code): [
            for (final prerequisite in subject.prerequisites)
              _normalizeCode(prerequisite),
          ],
      };

  final Map<String, List<String>> _edges;

  bool createsCycle({
    required String code,
    required List<String> prerequisites,
  }) {
    final normalizedCode = _normalizeCode(code);
    final newEdges = [
      for (final prerequisite in prerequisites) _normalizeCode(prerequisite),
    ];
    final visiting = <String>{};
    final visited = <String>{};

    bool reachesCycle(String node) {
      if (visiting.contains(node)) {
        return true;
      }
      if (visited.contains(node)) {
        return false;
      }
      visiting.add(node);
      final nextNodes = node == normalizedCode
          ? newEdges
          : (_edges[node] ?? const <String>[]);
      for (final next in nextNodes) {
        if (reachesCycle(next)) {
          return true;
        }
      }
      visiting.remove(node);
      visited.add(node);
      return false;
    }

    return reachesCycle(normalizedCode);
  }
}

bool prerequisitesCreateCycle({
  required String code,
  required List<String> prerequisites,
  required List<Subject> catalog,
}) {
  return PrerequisiteGraph(catalog)
      .createsCycle(code: code, prerequisites: prerequisites);
}
