import 'package:flutter_test/flutter_test.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/subject_storage.dart';

void main() {
  test('una materia pendiente queda habilitada si sus correlativas están aprobadas', () {
    final catalog = createSeedSubjects();
    final fisica = catalog.firstWhere((subject) => subject.code == 'FIS101');
    final evaluation = evaluateEnrollment(fisica, catalog);

    expect(evaluation.enabled, isTrue);
    expect(evaluation.blocked, isFalse);
    expect(evaluation.missing, isEmpty);
  });

  test('una materia pendiente queda bloqueada y detalla las correlativas faltantes', () {
    final catalog = createSeedSubjects();
    final fisica = catalog.firstWhere((subject) => subject.code == 'FIS201');
    final evaluation = evaluateEnrollment(fisica, catalog);

    expect(evaluation.blocked, isTrue);
    expect(
      evaluation.missing.map((item) => item.code),
      ['FIS101', 'MAT102'],
    );
    expect(evaluation.missingLabel, contains('Física I'));
    expect(evaluation.missingLabel, contains('Matemática II'));
  });

  test('detecta ciclos entre correlativas', () {
    final catalog = createSeedSubjects();
    final cycle = prerequisitesCreateCycle(
      code: 'MAT101',
      prerequisites: const ['MAT102'],
      catalog: catalog,
    );

    expect(cycle, isTrue);
  });

  test('el primer inicio precarga seis materias y las guarda', () async {
    final storage = MemorySubjectStorage();
    final provider = SubjectProvider(storage);

    await provider.load();
    await provider.flush();

    expect(provider.subjects, hasLength(6));
    expect(storage.writes, 1);
    expect(storage.stored, hasLength(6));
  });

  test('no avanza una materia bloqueada y sí avanza una habilitada', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    final blocked = provider.cycleStatus('seed-fis201');
    final fisicaDos = provider.subjects.firstWhere((subject) => subject.code == 'FIS201');
    expect(blocked, contains('falta aprobar'));
    expect(fisicaDos.status, SubjectStatus.pendiente);

    final enabled = provider.cycleStatus('seed-fis101');
    final fisicaUno = provider.subjects.firstWhere((subject) => subject.code == 'FIS101');
    expect(enabled, isNull);
    expect(fisicaUno.status, SubjectStatus.enCurso);
  });

  test('volver a pendiente una aprobada destraba en cadena a sus dependientes', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    final message = provider.cycleStatus('seed-mat101');
    final matematica = provider.subjects.firstWhere((subject) => subject.code == 'MAT101');
    final matematicaDos = provider.subjects.firstWhere((subject) => subject.code == 'MAT102');

    expect(matematica.status, SubjectStatus.pendiente);
    expect(matematicaDos.status, SubjectStatus.pendiente);
    expect(message, contains('Matemática II'));
  });

  test('el filtro de habilitadas muestra solo materias pendientes destrabadas', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();
    provider.setFilter(SubjectFilter.habilitadas);

    expect(
      provider.visibleSubjects.map((subject) => subject.code),
      ['FIS101', 'INF201'],
    );
  });

  test('relee el plan guardado sin volver a insertar el ejemplo', () async {
    final storage = MemorySubjectStorage()
      ..stored = [
        Subject(
          id: 'custom-1',
          code: 'HIS101',
          name: 'Historia',
          term: '1° año',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.licenciatura,
        ),
      ];
    final provider = SubjectProvider(storage);

    await provider.load();

    expect(provider.subjects, hasLength(1));
    expect(provider.subjects.single.code, 'HIS101');
    expect(storage.writes, 0);
  });
}

class MemorySubjectStorage implements SubjectRepository {
  List<Subject>? stored;
  int writes = 0;

  @override
  Future<List<Subject>?> read() async {
    final snapshot = stored;
    if (snapshot == null) {
      return null;
    }
    return snapshot.map((subject) => subject.copyWith()).toList();
  }

  @override
  Future<void> write(List<Subject> subjects) async {
    writes += 1;
    stored = subjects.map((subject) => subject.copyWith()).toList();
  }
}
