import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

/// Estados disponibles como casillas en el filtro "Estado".
const statusFilterOptions = [
  SubjectFilter.habilitadas,
  SubjectFilter.pendientes,
  SubjectFilter.enCurso,
  SubjectFilter.aprobadas,
];

/// Combinación de año y periodo usada por el filtro unificado de cursada.
class SubjectYearPeriod {
  const SubjectYearPeriod({required this.year, required this.period});

  final String year;
  final String period;

  String get key => '${year.trim()}|${period.trim()}';

  String get label => formatSubjectYearPeriodLabel(year: year, period: period);

  bool matches(Subject subject) =>
      subjectYearKey(subject).trim() == year.trim() &&
      subjectPeriodKey(subject).trim() == period.trim();

  @override
  bool operator ==(Object other) =>
      other is SubjectYearPeriod &&
      other.year.trim() == year.trim() &&
      other.period.trim() == period.trim();

  @override
  int get hashCode => Object.hash(year.trim(), period.trim());
}

String formatSubjectYearPeriodLabel({
  required String year,
  required String period,
}) {
  final normalizedYear = year.trim();
  final normalizedPeriod = period.trim();
  if (normalizedYear.isEmpty && normalizedPeriod.isEmpty) {
    return 'Sin año/periodo';
  }
  final yearLabel = normalizedYear.isEmpty
      ? 'Sin año'
      : formatSubjectYearLabel(normalizedYear);
  final periodLabel = normalizedPeriod.isEmpty
      ? 'Sin periodo'
      : formatSubjectPeriodLabel(normalizedPeriod);
  return '$yearLabel - $periodLabel';
}

enum SubjectFilter {
  todas,
  habilitadas,
  pendientes,
  enCurso,
  aprobadas;

  String get label => switch (this) {
    SubjectFilter.todas => 'Todas',
    SubjectFilter.habilitadas => 'Habilitadas',
    SubjectFilter.aprobadas => 'Promocionadas',
    SubjectFilter.enCurso => 'Cursando',
    SubjectFilter.pendientes => 'Pendientes',
  };

  bool matches(Subject subject, List<Subject> catalog, {SubjectIndex? index}) =>
      switch (this) {
        SubjectFilter.todas => true,
        SubjectFilter.habilitadas => evaluateEnrollment(
          subject,
          catalog,
          index: index,
        ).enabled,
        SubjectFilter.aprobadas => subject.status == SubjectStatus.aprobado,
        SubjectFilter.enCurso => subject.status == SubjectStatus.enCurso,
        SubjectFilter.pendientes => subject.status == SubjectStatus.pendiente,
      };

  int count(List<Subject> catalog, {SubjectIndex? index}) => catalog
      .where((subject) => matches(subject, catalog, index: index))
      .length;
}
