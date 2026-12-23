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
    SubjectStatus.enCurso => 'Cursando',
    SubjectStatus.aprobado => 'Promocionado',
  };

  String get storageValue => switch (this) {
    SubjectStatus.pendiente => 'pendiente',
    SubjectStatus.enCurso => 'en_curso',
    SubjectStatus.aprobado => 'aprobado',
  };

  static SubjectStatus parse(String? value) =>
      switch (value?.trim().toLowerCase()) {
        'en_curso' || 'encurso' || 'cursando' => SubjectStatus.enCurso,
        'aprobado' || 'promocionado' => SubjectStatus.aprobado,
        _ => SubjectStatus.pendiente,
      };
}

enum DegreeLevel {
  pregrado,
  licenciatura,
  optativas;

  String get label => switch (this) {
    DegreeLevel.pregrado => 'Pregrado',
    DegreeLevel.licenciatura => 'Licenciatura',
    DegreeLevel.optativas => 'Optativas',
  };

  String get storageValue => name;

  static DegreeLevel parse(String? value) =>
      switch (value?.trim().toLowerCase()) {
        'licenciatura' => DegreeLevel.licenciatura,
        'optativas' || 'optativa' => DegreeLevel.optativas,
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
final RegExp _yearAfterPattern = RegExp(
  r'(\d+)\s*°?\s*a[ñn]o',
  caseSensitive: false,
);
final RegExp _yearBeforePattern = RegExp(
  r'a[ñn]o\s*(\d+)',
  caseSensitive: false,
);
final RegExp _periodAfterPattern = RegExp(
  r'(\d+)\s*°?\s*(?:periodo|cuatrimestre)',
  caseSensitive: false,
);
final RegExp _periodBeforePattern = RegExp(
  r'(?:periodo|cuatrimestre)\s*(\d+)',
  caseSensitive: false,
);

/// Ubicación temporal de una materia separada en año y periodo.
///
/// El modelo sigue guardando un único `term` de texto para conservar
/// compatibilidad con los datos existentes.
class SubjectTermParts {
  const SubjectTermParts({required this.year, required this.period});

  final String year;
  final String period;
}

SubjectTermParts parseSubjectTerm(String term) {
  final yearMatch =
      _yearAfterPattern.firstMatch(term) ?? _yearBeforePattern.firstMatch(term);
  final periodMatch =
      _periodAfterPattern.firstMatch(term) ??
      _periodBeforePattern.firstMatch(term);

  final yearNumber = yearMatch?.group(1);
  final periodNumber = periodMatch?.group(1);
  final hasPeriodWord = RegExp(
    r'periodo|cuatrimestre',
    caseSensitive: false,
  ).hasMatch(term);

  if (yearNumber != null || periodNumber != null) {
    // Los términos antiguos "1° Cuatrimestre" no tenían año explícito:
    // se interpretan como primer año para poder editarlos sin perder datos.
    final year = yearNumber ?? (hasPeriodWord ? '1' : '');
    return SubjectTermParts(year: year, period: periodNumber ?? '');
  }

  final match = _termNumberPattern.firstMatch(term);
  if (match != null) {
    return SubjectTermParts(year: match.group(0)!, period: '');
  }
  return const SubjectTermParts(year: '', period: '');
}

/// Año de cursada de una materia ("1", "2", ...). Vacío si el término no
/// tiene un año identificable.
String subjectYearKey(Subject subject) =>
    parseSubjectTerm(subject.term).year.trim();

String formatSubjectYearLabel(String year) {
  final normalized = year.trim();
  if (normalized.isEmpty) {
    return 'Sin año';
  }
  return '$normalizedº Año';
}

/// Ordena años numéricamente (1, 2, 3, 10) y deja al final los no numéricos
/// o vacíos.
int compareSubjectYears(String a, String b) {
  final aNumber = int.tryParse(a.trim());
  final bNumber = int.tryParse(b.trim());
  if (aNumber != null && bNumber != null) {
    return aNumber.compareTo(bNumber);
  }
  if (aNumber != null) {
    return -1;
  }
  if (bNumber != null) {
    return 1;
  }
  final aEmpty = a.trim().isEmpty;
  final bEmpty = b.trim().isEmpty;
  if (aEmpty != bEmpty) {
    return aEmpty ? 1 : -1;
  }
  return a.compareTo(b);
}

String formatSubjectTerm({required String year, required String period}) {
  final normalizedYear = year.trim();
  final normalizedPeriod = period.trim();
  if (normalizedYear.isEmpty && normalizedPeriod.isEmpty) {
    return '';
  }
  if (normalizedYear.isEmpty) {
    return 'Periodo $normalizedPeriod';
  }
  if (normalizedPeriod.isEmpty) {
    return 'Año $normalizedYear';
  }
  return 'Año $normalizedYear · Periodo $normalizedPeriod';
}

int? subjectTermNumber(String term) {
  final parts = parseSubjectTerm(term);
  final year = int.tryParse(parts.year);
  final period = int.tryParse(parts.period);
  if (year != null && period != null) {
    return year * 100 + period;
  }
  if (year != null) {
    return year * 100;
  }
  if (period != null) {
    return period;
  }
  final match = _termNumberPattern.firstMatch(term);
  if (match == null) {
    return null;
  }
  return int.tryParse(match.group(0)!);
}

/// Ordena por año y periodo ascendente y deja al final las materias sin
/// número. El desempate es estable: conserva el índice de origen de la lista
/// recibida (orden de importación o creación manual).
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
      term: 'Año 1 · Periodo 1',
      status: SubjectStatus.aprobado,
      degreeLevel: DegreeLevel.pregrado,
    ),
    Subject(
      id: 'seed-mat102',
      code: 'MAT102',
      name: 'Matemática II',
      term: 'Año 1 · Periodo 2',
      status: SubjectStatus.enCurso,
      degreeLevel: DegreeLevel.pregrado,
      prerequisites: const ['MAT101'],
    ),
    Subject(
      id: 'seed-fis101',
      code: 'FIS101',
      name: 'Física I',
      term: 'Año 1 · Periodo 1',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.pregrado,
      prerequisites: const ['MAT101'],
    ),
    Subject(
      id: 'seed-inf101',
      code: 'INF101',
      name: 'Introducción a la Programación',
      term: 'Año 1 · Periodo 1',
      status: SubjectStatus.aprobado,
      degreeLevel: DegreeLevel.pregrado,
    ),
    Subject(
      id: 'seed-inf201',
      code: 'INF201',
      name: 'Estructuras de Datos',
      term: 'Año 1 · Periodo 2',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.licenciatura,
      prerequisites: const ['INF101'],
    ),
    Subject(
      id: 'seed-fis201',
      code: 'FIS201',
      name: 'Física II',
      term: 'Año 1 · Periodo 2',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.licenciatura,
      prerequisites: const ['FIS101', 'MAT102'],
    ),
  ];
}
