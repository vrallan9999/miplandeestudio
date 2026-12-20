import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:miplanestudio/models/subject.dart';

class ExcelRowError {
  const ExcelRowError({required this.row, required this.message});

  /// Número de fila en la hoja de Excel (la fila 1 es el encabezado).
  final int row;
  final String message;

  @override
  String toString() => 'Fila $row: $message';
}

class ExcelImportResult {
  const ExcelImportResult({
    required this.subjects,
    required this.errors,
    required this.totalRows,
  });

  final List<Subject> subjects;
  final List<ExcelRowError> errors;
  final int totalRows;

  int get validRows => subjects.length;
  int get rejectedRows => errors.length;
  bool get hasErrors => errors.isNotEmpty;
}

class ExcelService {
  static const sheetName = 'Materias';

  static const columns = <String>[
    'Codigo',
    'Materia',
    'Cuatrimestre',
    'Nivel',
    'Estado',
    'Correlativas',
  ];

  static final RegExp codePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$');

  /// Genera la plantilla .xlsx con los encabezados y tres filas de ejemplo.
  Uint8List buildTemplateBytes() {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetName) {
      excel.rename(defaultSheet, sheetName);
    }
    final sheet = excel[sheetName];

    final headerStyle = CellStyle(bold: true);
    for (var column = 0; column < columns.length; column++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
      );
      cell.value = TextCellValue(columns[column]);
      cell.cellStyle = headerStyle;
    }

    const exampleRows = <List<String>>[
      [
        'HIS101',
        'Historia I',
        'Año 1 · Periodo 1',
        'Pregrado',
        'Promocionado',
        '',
      ],
      [
        'HIS102',
        'Historia II',
        'Año 1 · Periodo 2',
        'Pregrado',
        'Cursando',
        'HIS101',
      ],
      [
        'HIS201',
        'Historia III',
        'Año 1 · Periodo 2',
        'Licenciatura',
        'Pendiente',
        'HIS101, HIS102',
      ],
    ];

    for (var row = 0; row < exampleRows.length; row++) {
      for (var column = 0; column < columns.length; column++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row + 1),
        );
        cell.value = TextCellValue(exampleRows[row][column]);
      }
    }

    sheet.setColumnWidth(0, 14);
    sheet.setColumnWidth(1, 32);
    sheet.setColumnWidth(2, 20);
    sheet.setColumnWidth(3, 16);
    sheet.setColumnWidth(4, 14);
    sheet.setColumnWidth(5, 28);

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('No se pudo generar el archivo Excel.');
    }
    return Uint8List.fromList(bytes);
  }

  /// Genera un .xlsx con el plan de materias actual usando las mismas
  /// columnas de la plantilla, para poder exportar e importar sin pérdidas.
  Uint8List buildExportBytes(List<Subject> subjects) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetName) {
      excel.rename(defaultSheet, sheetName);
    }
    final sheet = excel[sheetName];

    final headerStyle = CellStyle(bold: true);
    for (var column = 0; column < columns.length; column++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
      );
      cell.value = TextCellValue(columns[column]);
      cell.cellStyle = headerStyle;
    }

    for (var index = 0; index < subjects.length; index++) {
      final subject = subjects[index];
      final values = <String>[
        subject.code,
        subject.name,
        subject.term,
        subject.degreeLevel.label,
        subject.status.label,
        subject.prerequisites.join(', '),
      ];
      for (var column = 0; column < columns.length; column++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: column, rowIndex: index + 1),
        );
        cell.value = TextCellValue(values[column]);
      }
    }

    sheet.setColumnWidth(0, 14);
    sheet.setColumnWidth(1, 32);
    sheet.setColumnWidth(2, 24);
    sheet.setColumnWidth(3, 16);
    sheet.setColumnWidth(4, 16);
    sheet.setColumnWidth(5, 28);

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('No se pudo generar el archivo Excel.');
    }
    return Uint8List.fromList(bytes);
  }

  /// Lee un .xlsx y devuelve las materias válidas junto con los errores de formato.
  ExcelImportResult parseBytes(List<int> bytes) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (_) {
      throw const FormatException(
        'El archivo no es un Excel (.xlsx) válido o está dañado.',
      );
    }

    final tables = excel.tables;
    if (tables.isEmpty) {
      throw const FormatException('El archivo Excel no contiene hojas.');
    }
    final sheet = tables[sheetName] ?? tables.values.first;
    final rows = sheet.rows;
    if (rows.isEmpty) {
      throw const FormatException('La hoja de Excel está vacía.');
    }

    final header = List<String>.generate(
      columns.length,
      (column) => _cellText(rows.first, column),
    );
    if (!_isValidHeader(header)) {
      throw FormatException(
        'Los encabezados deben ser: ${columns.join(', ')}.',
      );
    }

    final subjects = <Subject>[];
    final errors = <ExcelRowError>[];
    final seenCodes = <String>{};
    var totalRows = 0;

    for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      if (_isBlankRow(row)) {
        continue;
      }
      totalRows++;
      final rowNumber = rowIndex + 1;

      final messages = <String>[];
      final code = _cellText(row, 0).toUpperCase();
      if (code.isEmpty) {
        messages.add('El código está vacío.');
      } else if (!codePattern.hasMatch(code)) {
        messages.add(
          'Código inválido "$code": usá de 2 a 16 letras o números, por ejemplo MAT101.',
        );
      } else if (seenCodes.contains(code)) {
        messages.add('El código $code está repetido en el archivo.');
      }

      final name = _cellText(row, 1);
      if (name.isEmpty) {
        messages.add('El nombre de la materia está vacío.');
      }

      final term = _cellText(row, 2);
      if (term.isEmpty) {
        messages.add('El cuatrimestre o año está vacío.');
      }

      final levelText = _cellText(row, 3);
      final degreeLevel = _parseDegreeLevel(levelText);
      if (degreeLevel == null) {
        messages.add(
          levelText.isEmpty
              ? 'El nivel está vacío.'
              : 'Nivel inválido "$levelText": usá Pregrado o Licenciatura.',
        );
      }

      final statusText = _cellText(row, 4);
      final status = _parseStatus(statusText);
      if (status == null) {
        messages.add(
          statusText.isEmpty
              ? 'El estado está vacío.'
              : 'Estado inválido "$statusText": usá Pendiente, Cursando o Promocionado.',
        );
      }

      final prerequisites = <String>[];
      final prerequisitesText = _cellText(row, 5);
      if (prerequisitesText.isNotEmpty) {
        for (final rawCode in prerequisitesText.split(',')) {
          final prerequisiteCode = rawCode.trim().toUpperCase();
          if (prerequisiteCode.isEmpty) {
            continue;
          }
          if (!codePattern.hasMatch(prerequisiteCode)) {
            messages.add('Correlativa inválida "$prerequisiteCode".');
            continue;
          }
          if (code.isNotEmpty && prerequisiteCode == code) {
            messages.add('La materia no puede ser correlativa de sí misma.');
            continue;
          }
          if (!prerequisites.contains(prerequisiteCode)) {
            prerequisites.add(prerequisiteCode);
          }
        }
      }

      if (messages.isNotEmpty) {
        errors.add(ExcelRowError(row: rowNumber, message: messages.join(' ')));
        continue;
      }

      seenCodes.add(code);
      subjects.add(
        Subject(
          id: 'excel-${code.toLowerCase()}',
          code: code,
          name: name,
          term: term,
          status: status!,
          degreeLevel: degreeLevel!,
          prerequisites: prerequisites,
        ),
      );
    }

    return ExcelImportResult(
      subjects: List.unmodifiable(subjects),
      errors: List.unmodifiable(errors),
      totalRows: totalRows,
    );
  }

  String _cellText(List<Data?> row, int column) {
    if (column >= row.length) {
      return '';
    }
    final value = row[column]?.value;
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }

  bool _isBlankRow(List<Data?> row) {
    for (var column = 0; column < columns.length; column++) {
      if (_cellText(row, column).isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  bool _isValidHeader(List<String> header) {
    for (var i = 0; i < columns.length; i++) {
      if (_normalize(header[i]) != _normalize(columns[i])) {
        return false;
      }
    }
    return true;
  }

  DegreeLevel? _parseDegreeLevel(String value) {
    return switch (_normalize(value)) {
      'pregrado' => DegreeLevel.pregrado,
      'licenciatura' => DegreeLevel.licenciatura,
      _ => null,
    };
  }

  SubjectStatus? _parseStatus(String value) {
    final normalized = _normalize(value).replaceAll('_', '');
    return switch (normalized) {
      'pendiente' => SubjectStatus.pendiente,
      'encurso' || 'cursando' => SubjectStatus.enCurso,
      'aprobado' || 'promocionado' => SubjectStatus.aprobado,
      _ => null,
    };
  }

  String _normalize(String value) {
    final lower = value.trim().toLowerCase();
    return lower
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll(' ', '');
  }
}
