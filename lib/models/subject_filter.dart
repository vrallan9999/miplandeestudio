import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

/// Estados disponibles como casillas en el filtro "Estado".
const statusFilterOptions = [
  SubjectFilter.habilitadas,
  SubjectFilter.pendientes,
  SubjectFilter.enCurso,
  SubjectFilter.aprobadas,
];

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

  bool matches(Subject subject, List<Subject> catalog) => switch (this) {
    SubjectFilter.todas => true,
    SubjectFilter.habilitadas => evaluateEnrollment(subject, catalog).enabled,
    SubjectFilter.aprobadas => subject.status == SubjectStatus.aprobado,
    SubjectFilter.enCurso => subject.status == SubjectStatus.enCurso,
    SubjectFilter.pendientes => subject.status == SubjectStatus.pendiente,
  };

  int count(List<Subject> catalog) =>
      catalog.where((subject) => matches(subject, catalog)).length;
}
