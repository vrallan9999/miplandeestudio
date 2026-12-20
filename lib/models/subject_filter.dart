import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';

enum SubjectFilter {
  todas,
  habilitadas,
  aprobadas,
  enCurso,
  pendientes,
  pregrado,
  licenciatura;

  String get label => switch (this) {
    SubjectFilter.todas => 'Todas',
    SubjectFilter.habilitadas => 'Habilitadas',
    SubjectFilter.aprobadas => 'Promocionadas',
    SubjectFilter.enCurso => 'Cursando',
    SubjectFilter.pendientes => 'Pendientes',
    SubjectFilter.pregrado => 'Pregrado',
    SubjectFilter.licenciatura => 'Licenciatura',
  };

  bool matches(Subject subject, List<Subject> catalog) => switch (this) {
    SubjectFilter.todas => true,
    SubjectFilter.habilitadas => evaluateEnrollment(subject, catalog).enabled,
    SubjectFilter.aprobadas => subject.status == SubjectStatus.aprobado,
    SubjectFilter.enCurso => subject.status == SubjectStatus.enCurso,
    SubjectFilter.pendientes => subject.status == SubjectStatus.pendiente,
    SubjectFilter.pregrado => subject.degreeLevel == DegreeLevel.pregrado,
    SubjectFilter.licenciatura =>
      subject.degreeLevel == DegreeLevel.licenciatura,
  };

  int count(List<Subject> catalog) =>
      catalog.where((subject) => matches(subject, catalog)).length;
}
