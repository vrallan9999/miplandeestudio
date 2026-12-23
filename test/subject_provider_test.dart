import 'package:flutter_test/flutter_test.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/plan_settings_storage.dart';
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
    expect(evaluation.missing.map((item) => item.code), ['FIS101', 'MAT102']);
    expect(evaluation.missingLabel, contains('Física I'));
    expect(evaluation.missingLabel, contains('Matemática II'));
  });

  test('describe el estado de cada correlativa para las tarjetas', () {
    final catalog = createSeedSubjects();

    final fisicaDos = catalog.firstWhere((subject) => subject.code == 'FIS201');
    final bloqueadas = evaluatePrerequisites(fisicaDos, catalog);
    expect(bloqueadas.map((item) => item.code), ['FIS101', 'MAT102']);
    expect(bloqueadas.map((item) => item.approved), [false, false]);
    expect(bloqueadas.first.name, 'Física I');

    final fisicaUno = catalog.firstWhere((subject) => subject.code == 'FIS101');
    final aprobada = evaluatePrerequisites(fisicaUno, catalog).single;
    expect(aprobada.code, 'MAT101');
    expect(aprobada.approved, isTrue);
    expect(aprobada.name, 'Matemática I');
  });

  test('una correlativa que no está en el plan figura como no aprobada', () {
    final subject = Subject(
      id: 'custom-1',
      code: 'CUS101',
      name: 'Custom',
      term: '1° Cuatrimestre',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.pregrado,
      prerequisites: const ['ZZZ999'],
    );

    final statuses = evaluatePrerequisites(subject, const []);
    expect(statuses.single.code, 'ZZZ999');
    expect(statuses.single.name, isNull);
    expect(statuses.single.approved, isFalse);
  });

  test('el plan de ejemplo se muestra ordenado por cuatrimestre', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'MAT101',
      'FIS101',
      'INF101',
      'MAT102',
      'INF201',
      'FIS201',
    ]);
    // El orden de origen se conserva en el catálogo y al guardar.
    expect(provider.subjects.map((subject) => subject.code), [
      'MAT101',
      'MAT102',
      'FIS101',
      'INF101',
      'INF201',
      'FIS201',
    ]);
  });

  test(
    'ordenar por cuatrimestre usa desempate estable y deja sin número al final',
    () {
      Subject make(String code, String term) => Subject(
        id: code,
        code: code,
        name: code,
        term: term,
        status: SubjectStatus.pendiente,
        degreeLevel: DegreeLevel.pregrado,
      );
      final ordered = sortSubjectsByTerm([
        make('SIN', 'Taller optativo'),
        make('C2A', '2° Cuatrimestre'),
        make('C1A', '1° Cuatrimestre'),
        make('C10', '10° Cuatrimestre'),
        make('C1B', '1° Cuatrimestre'),
        make('C2B', '2° Cuatrimestre'),
        make('A2P1', 'Año 2 · Periodo 1'),
        make('A1P2', 'Año 1 · Periodo 2'),
      ]);

      expect(ordered.map((subject) => subject.code), [
        'C1A',
        'C1B',
        'C2A',
        'C2B',
        'A1P2',
        'C10',
        'A2P1',
        'SIN',
      ]);
    },
  );

  test(
    'la importación conserva el orden de origen dentro de cada cuatrimestre',
    () async {
      final provider = SubjectProvider(MemorySubjectStorage());
      await provider.load();
      provider.importSubjects([
        Subject(
          id: 'import-1',
          code: 'ZZZ201',
          name: 'Z',
          term: '2° Cuatrimestre',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'import-2',
          code: 'AAA101',
          name: 'A',
          term: '1° Cuatrimestre',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'import-3',
          code: 'BBB101',
          name: 'B',
          term: '1° Cuatrimestre',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
      ], mode: SubjectImportMode.replace);

      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'AAA101',
        'BBB101',
        'ZZZ201',
      ]);
      expect(provider.subjects.map((subject) => subject.code), [
        'ZZZ201',
        'AAA101',
        'BBB101',
      ]);
    },
  );

  test('lee y formatea Año y Periodo manteniendo compatibilidad', () {
    final legacy = parseSubjectTerm('2° Cuatrimestre');
    expect(legacy.year, '1');
    expect(legacy.period, '2');

    final canonical = parseSubjectTerm('Año 2 · Periodo 3');
    expect(canonical.year, '2');
    expect(canonical.period, '3');
    expect(formatSubjectTerm(year: '2', period: '3'), 'Año 2 · Periodo 3');

    final onlyYear = parseSubjectTerm('1° año');
    expect(onlyYear.year, '1');
    expect(onlyYear.period, '');

    expect(SubjectStatus.parse('en_curso'), SubjectStatus.enCurso);
    expect(SubjectStatus.parse('aprobado'), SubjectStatus.aprobado);
    expect(SubjectStatus.parse('cursando'), SubjectStatus.enCurso);
    expect(DegreeLevel.parse('optativas'), DegreeLevel.optativas);
    expect(DegreeLevel.parse('Optativa'), DegreeLevel.optativas);
    expect(SubjectStatus.parse('promocionado'), SubjectStatus.aprobado);
    expect(SubjectStatus.enCurso.label, 'Cursando');
    expect(SubjectStatus.aprobado.label, 'Promocionado');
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
    final fisicaDos = provider.subjects.firstWhere(
      (subject) => subject.code == 'FIS201',
    );
    expect(blocked, contains('falta aprobar'));
    expect(fisicaDos.status, SubjectStatus.pendiente);

    final enabled = provider.cycleStatus('seed-fis101');
    final fisicaUno = provider.subjects.firstWhere(
      (subject) => subject.code == 'FIS101',
    );
    expect(enabled, isNull);
    expect(fisicaUno.status, SubjectStatus.enCurso);
  });

  test(
    'volver a pendiente una aprobada destraba en cadena a sus dependientes',
    () async {
      final provider = SubjectProvider(MemorySubjectStorage());
      await provider.load();

      final message = provider.cycleStatus('seed-mat101');
      final matematica = provider.subjects.firstWhere(
        (subject) => subject.code == 'MAT101',
      );
      final matematicaDos = provider.subjects.firstWhere(
        (subject) => subject.code == 'MAT102',
      );

      expect(matematica.status, SubjectStatus.pendiente);
      expect(matematicaDos.status, SubjectStatus.pendiente);
      expect(message, contains('Matemática II'));
    },
  );

  test(
    'el filtro de habilitadas muestra solo materias pendientes destrabadas',
    () async {
      final provider = SubjectProvider(MemorySubjectStorage());
      await provider.load();
      provider.toggleStatusFilter(SubjectFilter.pendientes);
      provider.toggleStatusFilter(SubjectFilter.enCurso);
      provider.toggleStatusFilter(SubjectFilter.aprobadas);
      expect(provider.selectedStatusFilters, {SubjectFilter.habilitadas});
      expect(provider.allStatusFiltersSelected, isFalse);

      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'FIS101',
        'INF201',
      ]);
    },
  );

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

  test('los filtros cuentan las materias actuales', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    expect(provider.countFor(SubjectFilter.todas), 6);
    expect(provider.countFor(SubjectFilter.habilitadas), 2);
    expect(provider.countFor(SubjectFilter.aprobadas), 2);
    expect(provider.countFor(SubjectFilter.enCurso), 1);
    expect(provider.countFor(SubjectFilter.pendientes), 3);
    expect(provider.availableLevels, [
      DegreeLevel.pregrado,
      DegreeLevel.licenciatura,
      DegreeLevel.optativas,
    ]);
    expect(provider.availableYears, ['1']);

    provider.cycleStatus('seed-fis101');
    expect(provider.countFor(SubjectFilter.habilitadas), 1);
    expect(provider.countFor(SubjectFilter.enCurso), 2);
    expect(provider.countFor(SubjectFilter.pendientes), 2);

    provider.importSubjects([
      Subject(
        id: 'extra',
        code: 'HIS101',
        name: 'Historia',
        term: '1° año',
        status: SubjectStatus.pendiente,
        degreeLevel: DegreeLevel.licenciatura,
      ),
    ]);
    expect(provider.countFor(SubjectFilter.todas), 7);
    expect(provider.countFor(SubjectFilter.pendientes), 3);
  });

  test(
    'Nivel, Año y Estado se combinan con intersección y contadores del cruce',
    () async {
      Subject make(
        String code,
        String term,
        DegreeLevel level,
        SubjectStatus status,
      ) => Subject(
        id: code,
        code: code,
        name: code,
        term: term,
        status: status,
        degreeLevel: level,
      );

      final storage = MemorySubjectStorage()
        ..stored = [
          make(
            'P1A',
            'Año 1 · Periodo 1',
            DegreeLevel.pregrado,
            SubjectStatus.aprobado,
          ),
          make(
            'L1C',
            'Año 1 · Periodo 2',
            DegreeLevel.licenciatura,
            SubjectStatus.enCurso,
          ),
          make(
            'O2P',
            'Año 2 · Periodo 1',
            DegreeLevel.optativas,
            SubjectStatus.pendiente,
          ),
          make(
            'P3P',
            'Año 3 · Periodo 1',
            DegreeLevel.pregrado,
            SubjectStatus.pendiente,
          ),
          make(
            'L10P',
            'Año 10 · Periodo 1',
            DegreeLevel.licenciatura,
            SubjectStatus.pendiente,
          ),
        ];
      final provider = SubjectProvider(storage);
      await provider.load();

      // Años ordenados numéricamente (10 va después de 3).
      expect(provider.availableYears, ['1', '2', '3', '10']);
      expect(formatSubjectYearLabel('1'), '1º Año');
      expect(formatSubjectYearLabel(''), 'Sin año');
      expect(provider.allLevelsSelected, isTrue);
      expect(provider.allYearsSelected, isTrue);

      // Excluir Licenciatura deja Pregrado + Optativas.
      provider.toggleLevel(DegreeLevel.licenciatura);
      expect(provider.selectedLevels, [
        DegreeLevel.pregrado,
        DegreeLevel.optativas,
      ]);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1A',
        'O2P',
        'P3P',
      ]);
      expect(provider.countFor(SubjectFilter.aprobadas), 1);
      expect(provider.countFor(SubjectFilter.enCurso), 0);
      expect(provider.countFor(SubjectFilter.pendientes), 2);

      // Excluir Año 2 interseca con el nivel elegido.
      provider.toggleYear('2');
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1A',
        'P3P',
      ]);
      expect(provider.countFor(SubjectFilter.pendientes), 1);
      expect(provider.countFor(SubjectFilter.aprobadas), 1);

      // El estado se interseca con Nivel + Año como selección múltiple.
      expect(provider.allStatusFiltersSelected, isTrue);
      provider.toggleStatusFilter(SubjectFilter.habilitadas);
      provider.toggleStatusFilter(SubjectFilter.pendientes);
      provider.toggleStatusFilter(SubjectFilter.enCurso);
      expect(provider.selectedStatusFilters, {SubjectFilter.aprobadas});
      expect(provider.visibleSubjects.map((subject) => subject.code), ['P1A']);
      provider.toggleStatusFilter(SubjectFilter.aprobadas);
      expect(provider.selectedStatusFilters, isEmpty);
      expect(provider.visibleSubjects, isEmpty);
      for (final filter in statusFilterOptions) {
        provider.toggleStatusFilter(filter);
      }
      expect(provider.allStatusFiltersSelected, isTrue);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1A',
        'P3P',
      ]);

      // Volver a marcar todo restaura todas las materias.
      provider.toggleLevel(DegreeLevel.licenciatura);
      provider.toggleYear('2');
      expect(provider.allLevelsSelected, isTrue);
      expect(provider.allYearsSelected, isTrue);
      expect(provider.visibleSubjects, hasLength(5));

      // Con dos estados marcados se muestran ambas categorías.
      provider.toggleStatusFilter(SubjectFilter.habilitadas);
      provider.toggleStatusFilter(SubjectFilter.pendientes);
      expect(provider.selectedStatusFilters, {
        SubjectFilter.enCurso,
        SubjectFilter.aprobadas,
      });
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1A',
        'L1C',
      ]);
    },
  );

  test('el nombre de la carrera se guarda y se recupera', () async {
    final settings = MemoryPlanSettings();
    final provider = SubjectProvider(
      MemorySubjectStorage(),
      settings: settings,
    );
    await provider.load();

    expect(provider.careerName, SubjectProvider.defaultCareerName);

    provider.setCareerName('  Licenciatura en Sistemas  ');
    await provider.flush();

    expect(provider.careerName, 'Licenciatura en Sistemas');
    expect(settings.storedName, 'Licenciatura en Sistemas');

    final reloaded = SubjectProvider(
      MemorySubjectStorage(),
      settings: settings,
    );
    await reloaded.load();
    expect(reloaded.careerName, 'Licenciatura en Sistemas');
  });
}

class MemoryPlanSettings implements PlanSettingsRepository {
  String? storedName;

  @override
  Future<String?> readCareerName() async => storedName;

  @override
  Future<void> writeCareerName(String name) async {
    storedName = name;
  }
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
