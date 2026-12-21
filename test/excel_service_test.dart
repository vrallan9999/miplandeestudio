import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/excel_service.dart';
import 'package:miplanestudio/services/subject_storage.dart';

void main() {
  test('la plantilla tiene las columnas exactas con Año y 3 filas válidas', () {
    final service = ExcelService();
    final bytes = service.buildTemplateBytes();
    final result = service.parseBytes(bytes);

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
    expect(result.subjects[1].status, SubjectStatus.enCurso);
    expect(result.subjects[1].term, 'Año 1 · Periodo 2');
    expect(result.subjects[1].prerequisites, ['HIS101']);
    expect(result.subjects[2].degreeLevel, DegreeLevel.licenciatura);
    expect(result.subjects[2].term, 'Año 1 · Periodo 2');
    expect(result.subjects[2].prerequisites, ['HIS101', 'HIS102']);

    final decoded = Excel.decodeBytes(bytes);
    final sheet = decoded.tables[ExcelService.sheetName]!;
    final header = sheet.rows.first
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(header, ExcelService.columns);
    expect(ExcelService.columns, contains('Año'));
    final firstRow = sheet.rows[1]
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();
    expect(firstRow[ExcelService.columns.indexOf('Año')], '1');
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
      TextCellValue('1'),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('Aprobado'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('mal codigo!'),
      TextCellValue('Materia inválida'),
      TextCellValue('1'),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('Pendiente'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('MAT102'),
      TextCellValue(''),
      TextCellValue('1'),
      TextCellValue('2'),
      TextCellValue('Doctorado'),
      TextCellValue('Egresado'),
      TextCellValue('MAT101'),
    ]);

    final result = ExcelService().parseBytes(excel.encode()!);

    expect(result.validRows, 1);
    expect(result.subjects.single.code, 'MAT101');
    expect(result.rejectedRows, 2);
    expect(result.errors.map((error) => error.row), [3, 4]);
    expect(result.errors.first.message, contains('Código inválido'));
    expect(result.errors.last.message, contains('nombre'));
    expect(result.errors.last.message, contains('Nivel inválido'));
    expect(result.errors.last.message, contains('Estado inválido'));
  });

  test('exporta el plan a Excel y se puede volver a importar', () {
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
    final yearIndex = ExcelService.columns.indexOf('Año');
    expect(yearIndex, isNonNegative);
    expect(sheet.rows[1][yearIndex]?.value?.toString(), '1');
    expect(sheet.rows[2][yearIndex]?.value?.toString(), '1');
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

  test('acepta estados nuevos y antiguos en Excel', () {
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
      TextCellValue('1'),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('En curso'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('OLD102'),
      TextCellValue('Antigua II'),
      TextCellValue('1'),
      TextCellValue('2'),
      TextCellValue('Pregrado'),
      TextCellValue('Aprobado'),
      TextCellValue('OLD101'),
    ]);
    sheet.appendRow([
      TextCellValue('NEW101'),
      TextCellValue('Nueva I'),
      TextCellValue('2'),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('Cursando'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('NEW102'),
      TextCellValue('Nueva II'),
      TextCellValue('2'),
      TextCellValue('2'),
      TextCellValue('Pregrado'),
      TextCellValue('Promocionado'),
      TextCellValue('NEW101'),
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
      'Año 2 · Periodo 1',
      'Año 2 · Periodo 2',
    ]);
  });

  test('rechaza Año o Cuatrimestre vacíos o inválidos en el formato nuevo', () {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet()!;
    excel.rename(defaultSheet, ExcelService.sheetName);
    final sheet = excel[ExcelService.sheetName];
    sheet.appendRow([
      for (final column in ExcelService.columns) TextCellValue(column),
    ]);
    sheet.appendRow([
      TextCellValue('BAD101'),
      TextCellValue('Sin año'),
      TextCellValue(''),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('Pendiente'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('BAD102'),
      TextCellValue('Año inválido'),
      TextCellValue('uno'),
      TextCellValue('1'),
      TextCellValue('Pregrado'),
      TextCellValue('Pendiente'),
      TextCellValue(''),
    ]);
    sheet.appendRow([
      TextCellValue('BAD103'),
      TextCellValue('Cuatrimestre inválido'),
      TextCellValue('1'),
      TextCellValue(''),
      TextCellValue('Pregrado'),
      TextCellValue('Pendiente'),
      TextCellValue(''),
    ]);

    final result = ExcelService().parseBytes(excel.encode()!);

    expect(result.validRows, 0);
    expect(result.rejectedRows, 3);
    expect(result.errors[0].message, contains('año está vacío'));
    expect(result.errors[1].message, contains('Año inválido'));
    expect(result.errors[2].message, contains('cuatrimestre está vacío'));
  });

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
