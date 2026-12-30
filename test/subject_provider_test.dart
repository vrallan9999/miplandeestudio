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

    expect(parsePeriodKey('Primer Cuatrimestre'), '1');
    expect(parsePeriodKey('Segundo Cuatrimestre'), '2');
    expect(parsePeriodKey('Tercer Cuatrimestre'), '3');
    expect(parsePeriodKey('Cuarto Cuatrimestre'), '4');
    expect(parsePeriodKey('Quinto Cuatrimestre'), '5');
    expect(parsePeriodKey('Sexto Cuatrimestre'), '6');
    expect(parsePeriodKey('Séptimo Cuatrimestre'), '7');
    expect(parsePeriodKey('Octavo Cuatrimestre'), '8');
    expect(parsePeriodKey('Noveno Cuatrimestre'), '9');
    expect(parsePeriodKey('Décimo Cuatrimestre'), '10');
    expect(parsePeriodKey('3er Cuatrimestre'), '3');
    expect(parsePeriodKey('10mo Cuatrimestre'), '10');
    expect(formatSubjectPeriodName('3'), 'Tercer Cuatrimestre');
    expect(formatSubjectPeriodName('10'), 'Décimo Cuatrimestre');
    expect(formatSubjectPeriodLabel('1'), '1º Cuatrimestre');
    expect(formatSubjectPeriodLabel('3'), '3º Cuatrimestre');
    expect(formatSubjectPeriodLabel('10mo Cuatrimestre'), '10º Cuatrimestre');
    expect(formatSubjectPeriodLabel(''), 'Sin periodo');
    expect(parseSubjectTerm('Tercer Cuatrimestre').period, '3');
    expect(parseSubjectTerm('Año 2 · Décimo Cuatrimestre').year, '2');
    expect(parseSubjectTerm('Año 2 · Décimo Cuatrimestre').period, '10');

    expect(SubjectStatus.parse('en_curso'), SubjectStatus.enCurso);
    expect(SubjectStatus.parse('aprobado'), SubjectStatus.aprobado);
    expect(SubjectStatus.parse('cursando'), SubjectStatus.enCurso);
    expect(DegreeLevel.parse('optativas'), DegreeLevel.optativas);
    expect(DegreeLevel.parse('Optativa'), DegreeLevel.optativas);
    expect(SubjectStatus.parse('promocionado'), SubjectStatus.aprobado);
    expect(SubjectStatus.enCurso.label, 'Cursando');
    expect(SubjectStatus.aprobado.label, 'Promocionado');
  });

  test('ordena periodos textuales del 1 al 10 y deja sin periodo al final', () {
    Subject make(String code, String term) => Subject(
      id: code,
      code: code,
      name: code,
      term: term,
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.pregrado,
    );
    final ordered = sortSubjectsByTerm([
      make('SIN', ''),
      make('C10', 'Décimo Cuatrimestre'),
      make('C4', 'Cuarto Cuatrimestre'),
      make('C1', 'Primer Cuatrimestre'),
      make('C3', 'Tercer Cuatrimestre'),
      make('C2', 'Segundo Cuatrimestre'),
      make('C10B', '10° Cuatrimestre'),
      make('C9', 'Noveno Cuatrimestre'),
      make('C5', 'Quinto Cuatrimestre'),
      make('C6', 'Sexto Cuatrimestre'),
      make('C7', 'Séptimo Cuatrimestre'),
      make('C8', 'Octavo Cuatrimestre'),
    ]);

    expect(ordered.map((subject) => subject.code), [
      'C1',
      'C2',
      'C3',
      'C4',
      'C5',
      'C6',
      'C7',
      'C8',
      'C9',
      'C10',
      'C10B',
      'SIN',
    ]);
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

  test('setStatus asigna un estado explícito y respeta correlativas', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    // FIS101 está habilitada: puede pasar directo a Promocionado sin pasar
    // por Cursando.
    expect(provider.setStatus('seed-fis101', SubjectStatus.aprobado), isNull);
    expect(
      provider.subjects
          .firstWhere((subject) => subject.code == 'FIS101')
          .status,
      SubjectStatus.aprobado,
    );

    // FIS201 sigue bloqueada y no puede pasar a Cursando.
    final blocked = provider.setStatus('seed-fis201', SubjectStatus.enCurso);
    expect(blocked, contains('falta aprobar'));
    expect(
      provider.subjects
          .firstWhere((subject) => subject.code == 'FIS201')
          .status,
      SubjectStatus.pendiente,
    );

    // Volver directo a Pendiente funciona y revierte dependientes.
    final reverted = provider.setStatus('seed-mat101', SubjectStatus.pendiente);
    expect(reverted, contains('Matemática II'));
    expect(
      provider.subjects
          .firstWhere((subject) => subject.code == 'MAT102')
          .status,
      SubjectStatus.pendiente,
    );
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
    expect(provider.availableTypes, [
      SubjectType.obligatoria,
      SubjectType.optativa,
    ]);
    expect(provider.availableLevels, [
      DegreeLevel.pregrado,
      DegreeLevel.licenciatura,
    ]);
    expect(provider.availableYearPeriods.map((option) => option.key), [
      '1|1',
      '1|2',
    ]);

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
    'ordena obligatorias por Año y Periodo y deja las optativas al final',
    () {
      Subject make(
        String code,
        String term, {
        DegreeLevel level = DegreeLevel.pregrado,
      }) => Subject(
        id: code,
        code: code,
        name: code,
        term: term,
        status: SubjectStatus.pendiente,
        degreeLevel: level,
      );

      final ordered = sortSubjectsByTerm([
        make('OPT1', 'Año 1 · Periodo 1', level: DegreeLevel.optativas),
        make('OBL2', 'Año 2 · Periodo 1'),
        make('OPTSIN', '', level: DegreeLevel.optativas),
        make('OBL1B', 'Año 1 · Periodo 2'),
        make('OBL1A', 'Año 1 · Periodo 1'),
      ]);

      expect(ordered.map((subject) => subject.code), [
        'OBL1A',
        'OBL1B',
        'OBL2',
        'OPT1',
        'OPTSIN',
      ]);
    },
  );

  test('Tipo, Nivel, Año y Estado se combinan con AND respetando optativas sin datos', () async {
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
        make('OSIN', '', DegreeLevel.optativas, SubjectStatus.pendiente),
      ];
    final provider = SubjectProvider(storage);
    await provider.load();

    // Combinaciones de Año y Periodo ordenadas cronológicamente y con
    // "Sin año/periodo" al final.
    expect(provider.availableYearPeriods.map((option) => option.label), [
      '1º Año - 1º Cuatrimestre',
      '1º Año - 2º Cuatrimestre',
      '2º Año - 1º Cuatrimestre',
      '3º Año - 1º Cuatrimestre',
      '10º Año - 1º Cuatrimestre',
      'Sin año/periodo',
    ]);
    expect(formatSubjectYearLabel('1'), '1º Año');
    expect(formatSubjectYearLabel(''), 'Sin año');
    expect(
      formatSubjectYearPeriodLabel(year: '2', period: '3'),
      '2º Año - 3º Cuatrimestre',
    );
    expect(
      formatSubjectYearPeriodLabel(year: '', period: ''),
      'Sin año/periodo',
    );
    expect(provider.allTypesSelected, isTrue);
    expect(provider.allLevelsSelected, isTrue);
    expect(provider.allYearPeriodsSelected, isTrue);

    // Por defecto las optativas sin Año, Periodo ni Nivel fijo siguen
    // visibles y siempre quedan al final del orden.
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'L1C',
      'P3P',
      'L10P',
      'O2P',
      'OSIN',
    ]);

    // Acotar Tipo a Obligatoria oculta todas las optativas.
    provider.toggleType(SubjectType.optativa);
    expect(provider.selectedTypes, {SubjectType.obligatoria});
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'L1C',
      'P3P',
      'L10P',
    ]);
    provider.toggleType(SubjectType.optativa);
    expect(provider.allTypesSelected, isTrue);

    // Acotar Nivel a Pregrado oculta licenciatura y también las optativas
    // porque el filtro de Nivel sí está restringiendo.
    provider.toggleLevel(DegreeLevel.licenciatura);
    expect(provider.selectedLevels, {DegreeLevel.pregrado});
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'P3P',
    ]);
    provider.toggleLevel(DegreeLevel.licenciatura);
    expect(provider.allLevelsSelected, isTrue);
    expect(provider.visibleSubjects, hasLength(6));

    // Excluir Año 2 - Periodo 1 mantiene visible la optativa sin año/periodo
    // porque esa casilla sigue marcada.
    const year2Period1 = SubjectYearPeriod(year: '2', period: '1');
    const withoutYearOrPeriod = SubjectYearPeriod(year: '', period: '');
    provider.toggleYearPeriod(year2Period1);
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'L1C',
      'P3P',
      'L10P',
      'OSIN',
    ]);
    provider.toggleYearPeriod(year2Period1);
    provider.toggleYearPeriod(withoutYearOrPeriod);
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'L1C',
      'P3P',
      'L10P',
      'O2P',
    ]);
    provider.toggleYearPeriod(withoutYearOrPeriod);
    expect(provider.allYearPeriodsSelected, isTrue);

    // Tipo, Nivel y Año/Periodo se intersecan en AND.
    provider.toggleType(SubjectType.optativa);
    provider.toggleLevel(DegreeLevel.licenciatura);
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'P1A',
      'P3P',
    ]);
    expect(provider.countFor(SubjectFilter.aprobadas), 1);
    expect(provider.countFor(SubjectFilter.pendientes), 1);

    // Un estado restringido continúa aplicándose en AND.
    provider.toggleStatusFilter(SubjectFilter.aprobadas);
    expect(
      provider.selectedStatusFilters,
      isNot(contains(SubjectFilter.aprobadas)),
    );
    expect(provider.visibleSubjects.map((subject) => subject.code), ['P3P']);
    provider.toggleStatusFilter(SubjectFilter.aprobadas);
    expect(provider.allStatusFiltersSelected, isTrue);

    // Volver a marcar todo restaura todas las materias.
    provider.toggleType(SubjectType.optativa);
    provider.toggleLevel(DegreeLevel.licenciatura);
    expect(provider.allTypesSelected, isTrue);
    expect(provider.allLevelsSelected, isTrue);
    expect(provider.visibleSubjects, hasLength(6));

    // Filtrar solo Optativas respeta Tipo y mantiene las que no tienen datos.
    provider.toggleType(SubjectType.obligatoria);
    expect(provider.selectedTypes, {SubjectType.optativa});
    expect(provider.visibleSubjects.map((subject) => subject.code), [
      'O2P',
      'OSIN',
    ]);
  });

  test(
    'Año y Periodo combinados se ordenan, incluyen sin datos y combinan en AND',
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
            'P1',
            'Año 1 · Periodo 1',
            DegreeLevel.pregrado,
            SubjectStatus.aprobado,
          ),
          make(
            'P2',
            'Año 1 · Periodo 2',
            DegreeLevel.pregrado,
            SubjectStatus.enCurso,
          ),
          make(
            'P3',
            'Año 2 · Tercer Cuatrimestre',
            DegreeLevel.licenciatura,
            SubjectStatus.pendiente,
          ),
          make(
            'P4',
            'Año 2 · Periodo 4',
            DegreeLevel.licenciatura,
            SubjectStatus.pendiente,
          ),
          make(
            'P10',
            'Año 5 · Décimo Cuatrimestre',
            DegreeLevel.pregrado,
            SubjectStatus.pendiente,
          ),
          make('NO', '', DegreeLevel.optativas, SubjectStatus.pendiente),
        ];
      final provider = SubjectProvider(storage);
      await provider.load();

      expect(provider.availableYearPeriods.map((option) => option.label), [
        '1º Año - 1º Cuatrimestre',
        '1º Año - 2º Cuatrimestre',
        '2º Año - 3º Cuatrimestre',
        '2º Año - 4º Cuatrimestre',
        '5º Año - 10º Cuatrimestre',
        'Sin año/periodo',
      ]);
      expect(provider.allYearPeriodsSelected, isTrue);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P3',
        'P4',
        'P10',
        'NO',
      ]);

      // Excluir Año 2 - Periodo 3 lo quita del cruce y de los contadores.
      const year2Period3 = SubjectYearPeriod(year: '2', period: '3');
      provider.toggleYearPeriod(year2Period3);
      expect(provider.selectedYearPeriods, isNot(contains(year2Period3)));
      expect(provider.selectedYearPeriods, hasLength(5));
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P4',
        'P10',
        'NO',
      ]);
      expect(provider.countFor(SubjectFilter.pendientes), 3);

      // Se interseca con Nivel, Año/Periodo y Estado. Al restringir Nivel
      // también se excluyen las optativas sin nivel fijo.
      provider.toggleLevel(DegreeLevel.licenciatura);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P10',
      ]);
      provider.toggleStatusFilter(SubjectFilter.habilitadas);
      provider.toggleStatusFilter(SubjectFilter.pendientes);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
      ]);

      // Excluir las dos combinaciones de Año 1 oculta P1 y P2, que quedan en
      // el plan aunque no coincidan con el filtro.
      const year1Period1 = SubjectYearPeriod(year: '1', period: '1');
      const year1Period2 = SubjectYearPeriod(year: '1', period: '2');
      provider.toggleYearPeriod(year1Period1);
      provider.toggleYearPeriod(year1Period2);
      expect(provider.visibleSubjects, isEmpty);
      provider.toggleYearPeriod(year1Period1);
      provider.toggleYearPeriod(year1Period2);
      provider.toggleStatusFilter(SubjectFilter.habilitadas);
      provider.toggleStatusFilter(SubjectFilter.pendientes);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P10',
      ]);

      // Excluir las combinaciones de los periodos 1 y 10 deja P2; para el
      // Nivel Licenciatura solo queda P2 (P4 ya estaba excluida).
      const year5Period10 = SubjectYearPeriod(year: '5', period: '10');
      provider.toggleYearPeriod(year1Period1);
      provider.toggleYearPeriod(year5Period10);
      expect(provider.visibleSubjects.map((subject) => subject.code), ['P2']);
      provider.toggleYearPeriod(year1Period2);
      expect(provider.visibleSubjects, isEmpty);
      provider.toggleYearPeriod(const SubjectYearPeriod(year: '', period: ''));
      expect(provider.visibleSubjects, isEmpty);

      // Volver a marcar todas las combinaciones restaura la vista.
      for (final option in provider.availableYearPeriods) {
        if (!provider.isYearPeriodSelected(option)) {
          provider.toggleYearPeriod(option);
        }
      }
      expect(provider.allYearPeriodsSelected, isTrue);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P10',
      ]);

      // Al quitar la restricción de Nivel vuelve la optativa sin periodo.
      provider.toggleLevel(DegreeLevel.licenciatura);
      expect(provider.allLevelsSelected, isTrue);
      expect(provider.visibleSubjects.map((subject) => subject.code), [
        'P1',
        'P2',
        'P3',
        'P4',
        'P10',
        'NO',
      ]);
    },
  );

  test('SubjectIndex resuelve correlativas y estados por código', () {
    final catalog = createSeedSubjects();
    final index = SubjectIndex(catalog);

    expect(index.findByCode(' mat101 ')?.code, 'MAT101');
    expect(index.findByCode('NOEXISTE'), isNull);

    final fis201 = index.findByCode('FIS201')!;
    final indexedEvaluation = index.evaluateEnrollment(fis201);
    final listedEvaluation = evaluateEnrollment(fis201, catalog);
    expect(indexedEvaluation.enabled, listedEvaluation.enabled);
    expect(indexedEvaluation.blocked, listedEvaluation.blocked);
    expect(
      indexedEvaluation.missing.map((item) => item.code),
      listedEvaluation.missing.map((item) => item.code),
    );
    expect(index.evaluatePrerequisites(fis201).map((item) => item.code), [
      'FIS101',
      'MAT102',
    ]);

    final mat101 = index.findByCode('MAT101')!;
    index.update(mat101.copyWith(status: SubjectStatus.pendiente));
    final fis101 = index.findByCode('FIS101')!;
    expect(index.evaluateEnrollment(fis101).missing.map((item) => item.code), [
      'MAT101',
    ]);
  });

  test('PrerequisiteGraph y las funciones de reglas coinciden', () {
    final catalog = createSeedSubjects();
    final graph = PrerequisiteGraph(catalog);

    expect(
      graph.createsCycle(code: 'MAT101', prerequisites: const ['MAT102']),
      isTrue,
    );
    expect(
      prerequisitesCreateCycle(
        code: 'MAT101',
        prerequisites: const ['MAT102'],
        catalog: catalog,
      ),
      isTrue,
    );
    expect(
      graph.createsCycle(code: 'MAT101', prerequisites: const ['INF101']),
      isFalse,
    );
    expect(
      prerequisitesCreateCycle(
        code: 'MAT101',
        prerequisites: const ['INF101'],
        catalog: catalog,
      ),
      isFalse,
    );
  });

  test('SubjectFilter.matches con índice conserva el resultado', () {
    final catalog = createSeedSubjects();
    final index = SubjectIndex(catalog);
    for (final filter in SubjectFilter.values) {
      for (final subject in catalog) {
        expect(
          filter.matches(subject, catalog, index: index),
          filter.matches(subject, catalog),
          reason: '${filter.name} sobre ${subject.code}',
        );
      }
    }
  });

  test('las cachés de filtros se reutilizan y se invalidan', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    final firstVisible = provider.visibleSubjects;
    final firstPeriods = provider.availableYearPeriods;
    final firstIndex = provider.catalogIndex;
    expect(identical(provider.visibleSubjects, firstVisible), isTrue);
    expect(identical(provider.availableYearPeriods, firstPeriods), isTrue);
    expect(identical(provider.catalogIndex, firstIndex), isTrue);

    final revision = provider.filterRevision;
    provider.setCareerName('Otra carrera');
    expect(provider.filterRevision, revision);
    expect(identical(provider.visibleSubjects, firstVisible), isTrue);

    provider.toggleStatusFilter(SubjectFilter.aprobadas);
    expect(provider.filterRevision, greaterThan(revision));
    expect(identical(provider.visibleSubjects, firstVisible), isFalse);
    expect(provider.countFor(SubjectFilter.enCurso), 1);

    provider.cycleStatus('seed-fis101');
    expect(identical(provider.visibleSubjects, firstVisible), isFalse);
    expect(provider.countFor(SubjectFilter.enCurso), 2);
    expect(provider.countFor(SubjectFilter.pendientes), 2);
  });

  test('cambiar un estado actualiza contadores sin invalidar filtros estructurales', () async {
    final provider = SubjectProvider(MemorySubjectStorage());
    await provider.load();

    final selectionRevision = provider.filterSelectionRevision;
    final periods = provider.availableYearPeriods;
    final index = provider.catalogIndex;
    final revision = provider.filterRevision;

    provider.cycleStatus('seed-fis101');

    expect(provider.filterRevision, greaterThan(revision));
    expect(provider.filterSelectionRevision, selectionRevision);
    expect(identical(provider.availableYearPeriods, periods), isTrue);
    expect(identical(provider.catalogIndex, index), isFalse);
    expect(provider.countFor(SubjectFilter.enCurso), 2);
  });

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
