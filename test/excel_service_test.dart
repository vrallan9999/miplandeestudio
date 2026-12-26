import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/excel_service.dart';
import 'package:miplanestudio/services/subject_storage.dart';

void main() {
  test('genera el nombre de archivo exportado con fecha y hora 24h', () {
    expect(
      ExcelService.exportFileName(DateTime(2026, 12, 25, 17, 47)),
      'plan_de_estudio_exportado(2026-12-25-17-47).xlsx',
    );
    expect(
      ExcelService.exportFileName(DateTime(2026, 1, 2, 3, 4)),
      'plan_de_estudio_exportado(2026-01-02-03-04).xlsx',
    );
    expect(
      ExcelService.exportFileName(DateTime(2026, 12, 25, 0, 5)),
      'plan_de_estudio_exportado(2026-12-25-00-05).xlsx',
    );
  });

  test('la plantilla tiene hoja Plan, columnas exactas y 3 filas válidas', () {
    final service = ExcelService();
    final bytes = service.buildTemplateBytes();
    final result = service.parseBytes(bytes);

    expect(ExcelService.sheetName, 'Plan');
    expect(ExcelService.columns, [
      'Codigo',
      'Materia',
      'Estado',
      'Correlativas',
      'Tipo',
      'Nivel',
      'Año',
      'Periodo',
    ]);
    expect(result.errors, isEmpty);
    expect(result.totalRows, 3);
    expect(result.subjects, hasLength(3));
    expect(result.subjects.map((subject) => subject.code), [
      'HIS101',
      'HIS102',
      'HIS201',
    ]);
    expect(result.subjects[0].status, SubjectStatus.aprobado);
    expect(result.subjects[0].term, 'Año 1 · Periodo 1');
    expect(result.subjects[0].degreeLevel, DegreeLevel.pregrado);
    expect(result.subjects[0].prerequisites, isEmpty);
    expect(result.subjects[1].status, SubjectStatus.enCurso);
    expect(result.subjects[1].term, 'Año 1 · Periodo 2');
    expect(result.subjects[1].prerequisites, ['HIS101']);
    expect(result.subjects[2].status, SubjectStatus.pendiente);
    expect(result.subjects[2].degreeLevel, DegreeLevel.licenciatura);
    expect(result.subjects[2].term, 'Año 1 · Periodo 2');
    expect(result.subjects[2].prerequisites, ['HIS101', 'HIS102']);

    final decoded = Excel.decodeBytes(bytes);
    expect(decoded.tables.keys, contains('Plan'));
    final sheet = decoded.tables['Plan']!;
    final header = sheet.rows.first
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(header, ExcelService.columns);
    final firstRow = sheet.rows[1]
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(firstRow, [
      'HIS101',
      'Historia I',
      'Promocionado',
      '',
      'Obligatoria',
      'Pregrado',
      '1',
      'Primer Cuatrimestre',
    ]);
    expect(sheet.rows[2][7]?.value?.toString().trim(), 'Segundo Cuatrimestre');
  });

  test('informa filas con errores de formato y devuelve las válidas', () {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet()!;
    excel.rename(defaultSheet, ExcelService.sheetName);
    final sheet = excel[ExcelService.sheetName];
    sheet.appendRow([
      for (final column in ExcelService.columns) TextCellValue(column),
    ]);
    sheet.appendRow([
      TextCellValue('MAT101'),
      TextCellValue('Matemática I'),
      TextCellValue('Promocionado'),
      TextCellValue(''),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('1'),
      TextCellValue('Primer Cuatrimestre'),
    ]);
    sheet.appendRow([
      TextCellValue('mal codigo!'),
      TextCellValue('Materia inválida'),
      TextCellValue('Pendiente'),
      TextCellValue(''),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('1'),
      TextCellValue('Primer Cuatrimestre'),
    ]);
    sheet.appendRow([
      TextCellValue('MAT102'),
      TextCellValue(''),
      TextCellValue('Egresado'),
      TextCellValue('MAT101'),
      TextCellValue('Obligatoria'),
      TextCellValue('Doctorado'),
      TextCellValue('1'),
      TextCellValue('Segundo Cuatrimestre'),
    ]);

    final result = ExcelService().parseBytes(excel.encode()!);

    expect(result.validRows, 1);
    expect(result.subjects.single.code, 'MAT101');
    expect(result.subjects.single.status, SubjectStatus.aprobado);
    expect(result.subjects.single.term, 'Año 1 · Periodo 1');
    expect(result.rejectedRows, 2);
    expect(result.errors.map((error) => error.row), [3, 4]);
    expect(result.errors.first.message, contains('Código inválido'));
    expect(result.errors.last.message, contains('nombre'));
    expect(result.errors.last.message, contains('Nivel inválido'));
    expect(result.errors.last.message, contains('Estado inválido'));
  });

  test('exporta el plan con las 8 columnas y se puede volver a importar', () {
    final service = ExcelService();
    final subjects = [
      Subject(
        id: 'mat101',
        code: 'MAT101',
        name: 'Matemática I',
        term: 'Año 1 · Periodo 1',
        status: SubjectStatus.aprobado,
        degreeLevel: DegreeLevel.pregrado,
      ),
      Subject(
        id: 'mat102',
        code: 'MAT102',
        name: 'Matemática II',
        term: 'Año 1 · Periodo 2',
        status: SubjectStatus.enCurso,
        degreeLevel: DegreeLevel.licenciatura,
        prerequisites: const ['MAT101'],
      ),
    ];

    final bytes = service.buildExportBytes(subjects);
    final result = service.parseBytes(bytes);

    expect(result.errors, isEmpty);
    expect(result.subjects, hasLength(2));
    expect(result.subjects[0].code, 'MAT101');
    expect(result.subjects[0].term, 'Año 1 · Periodo 1');
    expect(result.subjects[0].status, SubjectStatus.aprobado);
    expect(result.subjects[0].degreeLevel, DegreeLevel.pregrado);
    expect(result.subjects[1].code, 'MAT102');
    expect(result.subjects[1].term, 'Año 1 · Periodo 2');
    expect(result.subjects[1].status, SubjectStatus.enCurso);
    expect(result.subjects[1].degreeLevel, DegreeLevel.licenciatura);
    expect(result.subjects[1].prerequisites, ['MAT101']);

    final decoded = Excel.decodeBytes(bytes);
    final sheet = decoded.tables[ExcelService.sheetName]!;
    final header = sheet.rows.first
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(header, ExcelService.columns);
    final firstRow = sheet.rows[1]
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(firstRow, [
      'MAT101',
      'Matemática I',
      'Promocionado',
      '',
      'Obligatoria',
      'Pregrado',
      '1',
      'Primer Cuatrimestre',
    ]);
    final secondRow = sheet.rows[2]
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(secondRow, [
      'MAT102',
      'Matemática II',
      'Cursando',
      'MAT101',
      'Obligatoria',
      'Licenciatura',
      '1',
      'Segundo Cuatrimestre',
    ]);
  });

  test('exporta e importa optativas con campos vacíos sin errores', () {
    final service = ExcelService();
    final subject = Subject(
      id: 'opt1',
      code: 'OPT101',
      name: 'Taller Optativo',
      term: '',
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.optativas,
      prerequisites: const [],
    );

    final bytes = service.buildExportBytes([subject]);
    final decoded = Excel.decodeBytes(bytes);
    final sheet = decoded.tables[ExcelService.sheetName]!;
    final row = sheet.rows[1]
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(row, [
      'OPT101',
      'Taller Optativo',
      'Pendiente',
      '',
      'Optativa',
      '',
      '',
      '',
    ]);

    final result = service.parseBytes(bytes);
    expect(result.errors, isEmpty);
    expect(result.subjects, hasLength(1));
    expect(result.subjects.single.degreeLevel, DegreeLevel.optativas);
    expect(result.subjects.single.term, '');
    expect(result.subjects.single.prerequisites, isEmpty);
  });

  test(
    'importa archivos viejos sin columna Año manteniendo compatibilidad',
    () {
      const legacyColumns = [
        'Codigo',
        'Materia',
        'Cuatrimestre',
        'Nivel',
        'Estado',
        'Correlativas',
      ];
      final excel = Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, ExcelService.sheetName);
      final sheet = excel[ExcelService.sheetName];
      sheet.appendRow([
        for (final column in legacyColumns) TextCellValue(column),
      ]);
      sheet.appendRow([
        TextCellValue('OLD101'),
        TextCellValue('Antigua I'),
        TextCellValue('1° Cuatrimestre'),
        TextCellValue('Pregrado'),
        TextCellValue('Aprobado'),
        TextCellValue(''),
      ]);
      sheet.appendRow([
        TextCellValue('OLD102'),
        TextCellValue('Antigua II'),
        TextCellValue('Año 1 · Periodo 2'),
        TextCellValue('Pregrado'),
        TextCellValue('En curso'),
        TextCellValue('OLD101'),
      ]);

      final result = ExcelService().parseBytes(excel.encode()!);

      expect(result.errors, isEmpty);
      expect(result.subjects, hasLength(2));
      expect(result.subjects[0].term, '1° Cuatrimestre');
      expect(result.subjects[1].term, 'Año 1 · Periodo 2');
      expect(result.subjects[1].status, SubjectStatus.enCurso);
    },
  );

  test('acepta estados nuevos y antiguos y periodos textuales', () {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet()!;
    excel.rename(defaultSheet, ExcelService.sheetName);
    final sheet = excel[ExcelService.sheetName];
    sheet.appendRow([
      for (final column in ExcelService.columns) TextCellValue(column),
    ]);
    sheet.appendRow([
      TextCellValue('OLD101'),
      TextCellValue('Antigua I'),
      TextCellValue('En curso'),
      TextCellValue(''),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('1'),
      TextCellValue('Primer Cuatrimestre'),
    ]);
    sheet.appendRow([
      TextCellValue('OLD102'),
      TextCellValue('Antigua II'),
      TextCellValue('Aprobado'),
      TextCellValue('OLD101'),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('1'),
      TextCellValue('Segundo Cuatrimestre'),
    ]);
    sheet.appendRow([
      TextCellValue('NEW101'),
      TextCellValue('Nueva I'),
      TextCellValue('Cursando'),
      TextCellValue(''),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('2'),
      TextCellValue('Tercer Cuatrimestre'),
    ]);
    sheet.appendRow([
      TextCellValue('NEW102'),
      TextCellValue('Nueva II'),
      TextCellValue('Promocionado'),
      TextCellValue('NEW101'),
      TextCellValue('Obligatoria'),
      TextCellValue('Pregrado'),
      TextCellValue('2'),
      TextCellValue('Décimo Cuatrimestre'),
    ]);

    final result = ExcelService().parseBytes(excel.encode()!);

    expect(result.errors, isEmpty);
    expect(result.subjects.map((subject) => subject.status), [
      SubjectStatus.enCurso,
      SubjectStatus.aprobado,
      SubjectStatus.enCurso,
      SubjectStatus.aprobado,
    ]);
    expect(result.subjects.map((subject) => subject.term), [
      'Año 1 · Periodo 1',
      'Año 1 · Periodo 2',
      'Año 2 · Periodo 3',
      'Año 2 · Periodo 10',
    ]);
  });

  test(
    'acepta Año, Periodo, Nivel y Correlativas vacíos y rechaza inválidos',
    () {
      final excel = Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, ExcelService.sheetName);
      final sheet = excel[ExcelService.sheetName];
      sheet.appendRow([
        for (final column in ExcelService.columns) TextCellValue(column),
      ]);
      sheet.appendRow([
        TextCellValue('BAD101'),
        TextCellValue('Año inválido'),
        TextCellValue('Pendiente'),
        TextCellValue(''),
        TextCellValue('Obligatoria'),
        TextCellValue('Pregrado'),
        TextCellValue('uno'),
        TextCellValue('Primer Cuatrimestre'),
      ]);
      sheet.appendRow([
        TextCellValue('BAD102'),
        TextCellValue('Periodo inválido'),
        TextCellValue('Pendiente'),
        TextCellValue(''),
        TextCellValue('Obligatoria'),
        TextCellValue('Pregrado'),
        TextCellValue('1'),
        TextCellValue('Periodo inexistente'),
      ]);
      sheet.appendRow([
        TextCellValue('OPT101'),
        TextCellValue('Optativa vacía'),
        TextCellValue('Pendiente'),
        TextCellValue(''),
        TextCellValue('Optativa'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
      ]);

      final result = ExcelService().parseBytes(excel.encode()!);

      expect(result.validRows, 1);
      expect(result.rejectedRows, 2);
      expect(result.errors[0].message, contains('Año inválido'));
      expect(result.errors[1].message, contains('Periodo inválido'));
      final optative = result.subjects.single;
      expect(optative.code, 'OPT101');
      expect(optative.degreeLevel, DegreeLevel.optativas);
      expect(optative.term, '');
      expect(optative.prerequisites, isEmpty);
    },
  );

  test(
    'deduplica optativas repetidas: de 92 filas con 7 duplicadas quedan 85',
    () async {
      final excel = Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, ExcelService.sheetName);
      final sheet = excel[ExcelService.sheetName];
      sheet.appendRow([
        for (final column in ExcelService.columns) TextCellValue(column),
      ]);

      const periodNames = [
        'Primer Cuatrimestre',
        'Segundo Cuatrimestre',
        'Tercer Cuatrimestre',
        'Cuarto Cuatrimestre',
        'Quinto Cuatrimestre',
        'Sexto Cuatrimestre',
        'Séptimo Cuatrimestre',
        'Octavo Cuatrimestre',
        'Noveno Cuatrimestre',
        'Décimo Cuatrimestre',
      ];

      // 78 materias obligatorias únicas.
      for (var index = 0; index < 78; index++) {
        final code = 'OBL${(index + 1).toString().padLeft(3, '0')}';
        final status = index == 0 ? 'Promocionado' : 'Pendiente';
        final period = periodNames[index % periodNames.length];
        sheet.appendRow([
          TextCellValue(code),
          TextCellValue('Obligatoria $index'),
          TextCellValue(status),
          TextCellValue(''),
          TextCellValue('Obligatoria'),
          TextCellValue('Pregrado'),
          TextCellValue('${(index % 5) + 1}'),
          TextCellValue(period),
        ]);
      }

      // 7 optativas repetidas (14 filas): total 92 filas, 85 únicas.
      for (var index = 0; index < 7; index++) {
        final code = 'OPT${(index + 1).toString().padLeft(3, '0')}';
        final firstStatus = index == 0 ? 'Pendiente' : 'Cursando';
        final secondStatus = index == 0 ? 'Promocionado' : 'Cursando';
        sheet.appendRow([
          TextCellValue(code),
          TextCellValue('Optativa $index'),
          TextCellValue(firstStatus),
          TextCellValue(''),
          TextCellValue('Optativa'),
          TextCellValue(''),
          TextCellValue(''),
          TextCellValue(''),
        ]);
        sheet.appendRow([
          TextCellValue(code),
          TextCellValue('Optativa $index'),
          TextCellValue(secondStatus),
          TextCellValue(index == 1 ? 'OBL001' : ''),
          TextCellValue('Optativa'),
          TextCellValue(''),
          TextCellValue(''),
          TextCellValue(''),
        ]);
      }

      final service = ExcelService();
      final result = service.parseBytes(excel.encode()!);

      expect(result.errors, isEmpty);
      expect(result.totalRows, 92);
      expect(result.subjects, hasLength(85));
      expect(
        result.subjects.map((subject) => subject.code).toSet(),
        hasLength(85),
      );
      final opt1 = result.subjects.singleWhere(
        (subject) => subject.code == 'OPT001',
      );
      expect(opt1.status, SubjectStatus.aprobado);
      final opt2 = result.subjects.singleWhere(
        (subject) => subject.code == 'OPT002',
      );
      expect(opt2.prerequisites, ['OBL001']);

      // La importación en la app también conserva exactamente 85 materias.
      final provider = SubjectProvider(MemorySubjectStorage());
      await provider.load();
      final report = provider.importSubjects(
        result.subjects,
        mode: SubjectImportMode.replace,
      );
      expect(report.imported, 85);
      expect(provider.subjects, hasLength(85));
    },
  );

  test(
    'reemplazar importa el plan nuevo y revierte estados sin correlativas',
    () async {
      final storage = MemorySubjectStorage();
      final provider = SubjectProvider(storage);
      await provider.load();
      await provider.flush();
      final writesBefore = storage.writes;

      final report = provider.importSubjects([
        Subject(
          id: 'x1',
          code: 'new101',
          name: ' Materia Nueva I ',
          term: ' 1° Cuatrimestre ',
          status: SubjectStatus.aprobado,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'x2',
          code: 'NEW102',
          name: 'Materia Nueva II',
          term: '2° Cuatrimestre',
          status: SubjectStatus.aprobado,
          degreeLevel: DegreeLevel.pregrado,
          prerequisites: const ['new101'],
        ),
        Subject(
          id: 'x3',
          code: 'NEW103',
          name: 'Materia Nueva III',
          term: '2° Cuatrimestre',
          status: SubjectStatus.enCurso,
          degreeLevel: DegreeLevel.pregrado,
          prerequisites: const ['NEW999'],
        ),
      ], mode: SubjectImportMode.replace);
      await provider.flush();

      expect(report.imported, 3);
      expect(report.reverted, hasLength(1));
      expect(report.reverted.single, contains('NEW103'));
      expect(provider.subjects.map((subject) => subject.code), [
        'NEW101',
        'NEW102',
        'NEW103',
      ]);
      expect(provider.subjects.first.code, 'NEW101');
      expect(provider.subjects.first.name, 'Materia Nueva I');
      expect(provider.subjects[1].status, SubjectStatus.aprobado);
      expect(provider.subjects[2].status, SubjectStatus.pendiente);
      expect(storage.writes, writesBefore + 1);
    },
  );

  test(
    'agregar omite códigos existentes y mantiene las materias actuales',
    () async {
      final provider = SubjectProvider(MemorySubjectStorage());
      await provider.load();

      final report = provider.importSubjects([
        Subject(
          id: 'dup',
          code: 'mat101',
          name: 'Duplicada',
          term: '1° Cuatrimestre',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'n1',
          code: 'his101',
          name: 'Historia I',
          term: '1° Cuatrimestre',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'n2',
          code: 'his102',
          name: 'Historia II',
          term: '2° Cuatrimestre',
          status: SubjectStatus.enCurso,
          degreeLevel: DegreeLevel.pregrado,
          prerequisites: const ['HIS101'],
        ),
      ], mode: SubjectImportMode.append);

      expect(report.imported, 2);
      expect(report.skippedDuplicates, 1);
      expect(report.reverted, hasLength(1));
      expect(report.reverted.single, contains('HIS102'));
      expect(provider.subjects, hasLength(8));
      expect(
        provider.subjects.where((subject) => subject.code == 'MAT101'),
        hasLength(1),
      );
      expect(
        provider.subjects
            .firstWhere((subject) => subject.code == 'HIS102')
            .status,
        SubjectStatus.pendiente,
      );
    },
  );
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
