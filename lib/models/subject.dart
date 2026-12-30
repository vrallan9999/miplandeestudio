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

enum SubjectType {
  obligatoria,
  optativa;

  String get label => switch (this) {
    SubjectType.obligatoria => 'Obligatoria',
    SubjectType.optativa => 'Optativa',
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

  bool get isOptative => degreeLevel == DegreeLevel.optativas;

  SubjectType get type =>
      isOptative ? SubjectType.optativa : SubjectType.obligatoria;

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
final RegExp _digitsPattern = RegExp(r'^\d+$');
final RegExp _yearAfterPattern = RegExp(
  r'(\d+)\s*°?\s*a[ñn]o',
  caseSensitive: false,
);
final RegExp _yearBeforePattern = RegExp(
  r'a[ñn]o\s*(\d+)',
  caseSensitive: false,
);
final RegExp _periodAfterPattern = RegExp(
  r'(\d+)\s*(?:°|º|er|ro|do|to|mo|vo|no)?\s*(?:periodo|cuatrimestre)',
  caseSensitive: false,
);
final RegExp _periodBeforePattern = RegExp(
  r'(?:periodo|cuatrimestre)\s*(\d+)',
  caseSensitive: false,
);
final RegExp _periodWordPattern = RegExp(
  r'\b(primer|primero|segundo|tercer|tercero|cuarto|quinto|sexto|septimo|octavo|noveno|decimo)\s+(?:periodo|cuatrimestre)\b',
);
final RegExp _periodWordPresencePattern = RegExp(
  r'peri[oó]do|cuatrimestre',
  caseSensitive: false,
);
const Map<String, int> _periodWordNumbers = {
  'primer': 1,
  'primero': 1,
  'segundo': 2,
  'tercer': 3,
  'tercero': 3,
  'cuarto': 4,
  'quinto': 5,
  'sexto': 6,
  'septimo': 7,
  'octavo': 8,
  'noveno': 9,
  'decimo': 10,
};
const Map<int, String> _subjectPeriodNames = {
  1: 'Primer Cuatrimestre',
  2: 'Segundo Cuatrimestre',
  3: 'Tercer Cuatrimestre',
  4: 'Cuarto Cuatrimestre',
  5: 'Quinto Cuatrimestre',
  6: 'Sexto Cuatrimestre',
  7: 'Séptimo Cuatrimestre',
  8: 'Octavo Cuatrimestre',
  9: 'Noveno Cuatrimestre',
  10: 'Décimo Cuatrimestre',
};

String _normalizeTermLookup(String value) {
  var lower = value.trim().toLowerCase();
  lower = lower
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u');
  return lower;
}

String _periodNumberFromText(String term) {
  final numericMatch =
      _periodAfterPattern.firstMatch(term) ??
      _periodBeforePattern.firstMatch(term);
  if (numericMatch != null) {
    return numericMatch.group(1)!;
  }
  final normalized = _normalizeTermLookup(term);
  final wordMatch = _periodWordPattern.firstMatch(normalized);
  if (wordMatch != null) {
    return _periodWordNumbers[wordMatch.group(1)!]!.toString();
  }
  return '';
}

/// Convierte el valor textual de una columna Periodo ("Primer Cuatrimestre",
/// "3° Cuatrimestre", "10mo Cuatrimestre" o "3") al número de periodo.
String parsePeriodKey(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    return '';
  }
  if (_digitsPattern.hasMatch(normalized)) {
    return normalized;
  }
  return _periodNumberFromText(normalized);
}

/// Ubicación temporal de una materia separada en año y periodo.
///
/// El modelo sigue guardando un único `term` de texto para conservar
/// compatibilidad con los datos existentes.
class SubjectTermParts {
  const SubjectTermParts({required this.year, required this.period});

  final String year;
  final String period;
}

final Map<String, SubjectTermParts> _subjectTermCache = {};

SubjectTermParts parseSubjectTerm(String term) {
  final cached = _subjectTermCache[term];
  if (cached != null) {
    return cached;
  }
  final yearMatch =
      _yearAfterPattern.firstMatch(term) ?? _yearBeforePattern.firstMatch(term);

  final yearNumber = yearMatch?.group(1);
  final periodNumber = _periodNumberFromText(term);
  final hasPeriodWord = _periodWordPresencePattern.hasMatch(term);

  final SubjectTermParts parsed;
  if (yearNumber != null || periodNumber.isNotEmpty) {
    // Los términos antiguos "1° Cuatrimestre" no tenían año explícito:
    // se interpretan como primer año para poder editarlos sin perder datos.
    final year = yearNumber ?? (hasPeriodWord ? '1' : '');
    parsed = SubjectTermParts(year: year, period: periodNumber);
  } else {
    final match = _termNumberPattern.firstMatch(term);
    parsed = match != null
        ? SubjectTermParts(year: match.group(0)!, period: '')
        : const SubjectTermParts(year: '', period: '');
  }
  return _subjectTermCache[term] = parsed;
}

/// Año de cursada de una materia ("1", "2", ...). Vacío si el término no
/// tiene un año identificable.
String subjectYearKey(Subject subject) =>
    parseSubjectTerm(subject.term).year.trim();

/// Periodo de cursada de una materia ("1" ... "10"). Vacío para optativas o
/// materias sin periodo.
String subjectPeriodKey(Subject subject) =>
    parseSubjectTerm(subject.term).period.trim();

/// Nivel fijo de una materia. Las optativas no tienen un nivel fijo y
/// devuelven null para no quedar atrapadas por el filtro de Nivel cuando no
/// está restringido.
DegreeLevel? subjectLevelKey(Subject subject) =>
    subject.degreeLevel == DegreeLevel.optativas ? null : subject.degreeLevel;

String formatSubjectYearLabel(String year) {
  final normalized = year.trim();
  if (normalized.isEmpty) {
    return 'Sin año';
  }
  return '$normalizedº Año';
}

/// Nombre de un periodo con el mismo formato que usa el Excel:
/// "Primer Cuatrimestre" ... "Décimo Cuatrimestre".
String formatSubjectPeriodName(String period) {
  final normalized = period.trim();
  if (normalized.isEmpty) {
    return '';
  }
  final number = int.tryParse(normalized);
  if (number != null) {
    return _subjectPeriodNames[number] ?? normalized;
  }
  final parsed = int.tryParse(parsePeriodKey(normalized));
  if (parsed != null) {
    return _subjectPeriodNames[parsed] ?? normalized;
  }
  return normalized;
}

/// Etiqueta legible del periodo para filtros y diálogos.
String formatSubjectPeriodLabel(String period) {
  final normalized = period.trim();
  if (normalized.isEmpty) {
    return 'Sin periodo';
  }
  final number = int.tryParse(parsePeriodKey(normalized))?.toString();
  return '${number ?? normalized}º Cuatrimestre';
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

/// Ordena periodos numéricamente (1 ... 10) y deja al final los vacíos o sin
/// periodo.
int compareSubjectPeriods(String a, String b) => compareSubjectYears(a, b);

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

/// Prioridad de estado usada al resolver duplicados de una misma materia.
int subjectStatusPriority(SubjectStatus status) => switch (status) {
  SubjectStatus.pendiente => 0,
  SubjectStatus.enCurso => 1,
  SubjectStatus.aprobado => 2,
};

/// Puntaje de completitud usado al resolver duplicados de una misma materia.
int subjectCompletenessScore(Subject subject, {bool includeName = true}) {
  var score = 0;
  final termParts = parseSubjectTerm(subject.term);
  if (termParts.year.isNotEmpty) {
    score += 20;
  }
  if (termParts.period.isNotEmpty) {
    score += 20;
  }
  if (subject.prerequisites.isNotEmpty) {
    score += 100 + subject.prerequisites.length * 10;
  }
  if (includeName && subject.name.trim().isNotEmpty) {
    score += 1;
  }
  return score;
}

/// Decide si [candidate] reemplaza a [current] cuando ambos comparten código.
bool isBetterSubjectDuplicate(
  Subject candidate,
  Subject current, {
  bool includeName = true,
}) {
  final byStatus = subjectStatusPriority(candidate.status)
      .compareTo(subjectStatusPriority(current.status));
  if (byStatus != 0) {
    return byStatus > 0;
  }
  return subjectCompletenessScore(candidate, includeName: includeName) >
      subjectCompletenessScore(current, includeName: includeName);
}

/// Ordena por año y periodo ascendente y deja al final las materias sin
/// número. El desempate es estable: conserva el índice de origen de la lista
/// recibida (orden de importación o creación manual).
List<Subject> sortSubjectsByTerm(List<Subject> subjects) {
  final indexed = [
    for (var index = 0; index < subjects.length; index++)
      (
        origin: index,
        subject: subjects[index],
        optative: subjects[index].isOptative,
        termNumber: subjectTermNumber(subjects[index].term),
      ),
  ];
  indexed.sort((a, b) {
    if (a.optative != b.optative) {
      return a.optative ? 1 : -1;
    }
    final aNumber = a.termNumber;
    final bNumber = b.termNumber;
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
