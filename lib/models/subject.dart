enum SubjectStatus {
  pendiente,
  enCurso,
  aprobado;

  SubjectStatus get next => switch (this) {
    SubjectStatus.pendiente => SubjectStatus.enCurso,
    SubjectStatus.enCurso => SubjectStatus.aprobado,
    SubjectStatus.aprobado => SubjectStatus.pendiente,
  };

  String get label => switch (this) {
    SubjectStatus.pendiente => 'Pendiente',
    SubjectStatus.enCurso => 'En curso',
    SubjectStatus.aprobado => 'Aprobado',
  };

  String get storageValue => switch (this) {
    SubjectStatus.pendiente => 'pendiente',
    SubjectStatus.enCurso => 'en_curso',
    SubjectStatus.aprobado => 'aprobado',
  };

  static SubjectStatus parse(String? value) => switch (value) {
    'en_curso' => SubjectStatus.enCurso,
    'aprobado' => SubjectStatus.aprobado,
    _ => SubjectStatus.pendiente,
  };
}

enum DegreeLevel {
  pregrado,
  licenciatura;

  String get label => switch (this) {
    DegreeLevel.pregrado => 'Pregrado',
    DegreeLevel.licenciatura => 'Licenciatura',
  };

  String get storageValue => name;

  static DegreeLevel parse(String? value) => switch (value) {
    'licenciatura' => DegreeLevel.licenciatura,
    _ => DegreeLevel.pregrado,
  };
}

class Subject {
  Subject({
    required this.id,
    required this.code,
    required this.name,
    required this.term,
    required this.status,
    required this.degreeLevel,
    List<String> prerequisites = const [],
  }) : prerequisites = List.unmodifiable(prerequisites);

  final String id;
  final String code;
  final String name;
  final String term;
  final SubjectStatus status;
  final DegreeLevel degreeLevel;
  final List<String> prerequisites;

  Subject copyWith({
    String? id,
    String? code,
    String? name,
    String? term,
    SubjectStatus? status,
    DegreeLevel? degreeLevel,
    List<String>? prerequisites,
  }) {
    return Subject(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      term: term ?? this.term,
      status: status ?? this.status,
      degreeLevel: degreeLevel ?? this.degreeLevel,
      prerequisites: prerequisites ?? this.prerequisites,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'term': term,
    'status': status.storageValue,
    'degreeLevel': degreeLevel.storageValue,
    'prerequisites': prerequisites,
  };

  factory Subject.fromJson(Map<String, dynamic> json) {
    final rawPrerequisites = json['prerequisites'];
    return Subject(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : (json['code'] as String? ?? '').trim(),
      code: (json['code'] as String? ?? '').trim().toUpperCase(),
      name: (json['name'] as String? ?? '').trim(),
      term: (json['term'] as String? ?? '').trim(),
      status: SubjectStatus.parse(json['status'] as String?),
      degreeLevel: DegreeLevel.parse(json['degreeLevel'] as String?),
      prerequisites: rawPrerequisites is List
          ? rawPrerequisites
                .map((code) => code.toString().trim().toUpperCase())
                .where((code) => code.isNotEmpty)
                .toList()
          : const [],
    );
  }
}

final RegExp _termNumberPattern = RegExp(r'\d+');

int? subjectTermNumber(String term) {
  final match = _termNumberPattern.firstMatch(term);
  if (match == null) {
    return null;
  }
  return int.tryParse(match.group(0)!);
}

/// Ordena por número de cuatrimestre ascendente y deja al final las materias
/// sin número. El desempate es estable: conserva el índice de origen de la
/// lista recibida (orden de importación, respaldo o creación manual).
List<Subject> sortSubjectsByTerm(List<Subject> subjects) {
  final indexed = [
    for (var index = 0; index < subjects.length; index++)
      (origin: index, subject: subjects[index]),
  ];
  indexed.sort((a, b) {
    final aNumber = subjectTermNumber(a.subject.term);
    final bNumber = subjectTermNumber(b.subject.term);
    if (aNumber != bNumber) {
      if (aNumber == null) {
        return 1;
      }
      if (bNumber == null) {
        return -1;
      }
      final byTerm = aNumber.compareTo(bNumber);
      if (byTerm != 0) {
        return byTerm;
      }
    }
    return a.origin.compareTo(b.origin);
  });
  return [for (final entry in indexed) entry.subject];
}

List<Subject> createSeedSubjects() {
  return [
    Subject(
      id: 'seed-mat101',
      code: 'MAT101',
      name: 'Matemática I',
      term: '1° Cuatrimestre',
      status: SubjectStatus.aprobado,
      degreeLevel: DegreeLevel.pregrado,
    ),
    Subject(
      id: 'seed-mat102',
      code: 'MAT102',
      name: 'Matemática II',
      term: '2° Cuatrimestre',
      status: SubjectStatus.enCurso,
      degreeLevel: DegreeLevel.pregrado,
      prerequisites: const ['MAT101'],
    ),
    Subject(
      id: 'seed-fis101',
      code: 'FIS101',
      name: 'Física I',
      term: '1° Cuatrimestre',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.pregrado,
      prerequisites: const ['MAT101'],
    ),
    Subject(
      id: 'seed-inf101',
      code: 'INF101',
      name: 'Introducción a la Programación',
      term: '1° Cuatrimestre',
      status: SubjectStatus.aprobado,
      degreeLevel: DegreeLevel.pregrado,
    ),
    Subject(
      id: 'seed-inf201',
      code: 'INF201',
      name: 'Estructuras de Datos',
      term: '2° Cuatrimestre',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.licenciatura,
      prerequisites: const ['INF101'],
    ),
    Subject(
      id: 'seed-fis201',
      code: 'FIS201',
      name: 'Física II',
      term: '2° Cuatrimestre',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.licenciatura,
      prerequisites: const ['FIS101', 'MAT102'],
    ),
  ];
}
