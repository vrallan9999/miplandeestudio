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

Subject? findSubjectByCode(List<Subject> catalog, String code) {
  final normalized = code.trim().toUpperCase();
  for (final subject in catalog) {
    if (subject.code == normalized) {
      return subject;
    }
  }
  return null;
}

EnrollmentEvaluation evaluateEnrollment(Subject subject, List<Subject> catalog) {
  final missing = <MissingPrerequisite>[];
  for (final code in subject.prerequisites) {
    final requiredSubject = findSubjectByCode(catalog, code);
    if (requiredSubject == null ||
        requiredSubject.status != SubjectStatus.aprobado) {
      missing.add(
        MissingPrerequisite(code: code, name: requiredSubject?.name),
      );
    }
  }
  final pending = subject.status == SubjectStatus.pendiente;
  return EnrollmentEvaluation(
    pending: pending,
    enabled: pending && missing.isEmpty,
    missing: List.unmodifiable(missing),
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

List<PrerequisiteStatus> evaluatePrerequisites(
  Subject subject,
  List<Subject> catalog,
) {
  final statuses = <PrerequisiteStatus>[];
  for (final code in subject.prerequisites) {
    final requiredSubject = findSubjectByCode(catalog, code);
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

bool prerequisitesCreateCycle({
  required String code,
  required List<String> prerequisites,
  required List<Subject> catalog,
}) {
  final normalizedCode = code.trim().toUpperCase();
  final graph = <String, List<String>>{
    for (final subject in catalog)
      subject.code: subject.prerequisites
          .map((item) => item.trim().toUpperCase())
          .toList(),
  };
  graph[normalizedCode] = prerequisites
      .map((item) => item.trim().toUpperCase())
      .toList();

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
    for (final next in graph[node] ?? const <String>[]) {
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
