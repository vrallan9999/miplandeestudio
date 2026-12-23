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
    'Año',
    'Cuatrimestre',
    'Nivel',
    'Estado',
    'Correlativas',
  ];

  /// Encabezados mínimos que también tenían los archivos anteriores a la
  /// columna Año. El importador acepta ambos formatos.
  static const _requiredColumns = <String>[
    'Codigo',
    'Materia',
    'Cuatrimestre',
    'Nivel',
    'Estado',
    'Correlativas',
  ];

  static final RegExp codePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$');
  static final RegExp _digitsPattern = RegExp(r'^\d+$');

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
      ['HIS101', 'Historia I', '1', '1', 'Pregrado', 'Promocionado', ''],
      ['HIS102', 'Historia II', '1', '2', 'Pregrado', 'Cursando', 'HIS101'],
      [
        'HIS201',
        'Historia III',
        '1',
        '2',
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
    sheet.setColumnWidth(2, 8);
    sheet.setColumnWidth(3, 16);
    sheet.setColumnWidth(4, 16);
    sheet.setColumnWidth(5, 16);
    sheet.setColumnWidth(6, 28);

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
      final termParts = parseSubjectTerm(subject.term);
      final values = <String>[
        subject.code,
        subject.name,
        termParts.year,
        termParts.period,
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
    sheet.setColumnWidth(2, 8);
    sheet.setColumnWidth(3, 16);
    sheet.setColumnWidth(4, 16);
    sheet.setColumnWidth(5, 16);
    sheet.setColumnWidth(6, 28);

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

    final headerColumns = _headerColumns(rows.first);
    if (headerColumns == null) {
      throw FormatException(
        'Los encabezados deben ser: ${columns.join(', ')}. '
        'También se acepta el formato anterior sin la columna Año.',
      );
    }
    final codeColumn = headerColumns[_normalize('Codigo')]!;
    final nameColumn = headerColumns[_normalize('Materia')]!;
    final yearColumn = headerColumns[_normalize('Año')];
    final termColumn = headerColumns[_normalize('Cuatrimestre')]!;
    final levelColumn = headerColumns[_normalize('Nivel')]!;
    final statusColumn = headerColumns[_normalize('Estado')]!;
    final prerequisitesColumn = headerColumns[_normalize('Correlativas')]!;

    final subjects = <Subject>[];
    final errors = <ExcelRowError>[];
    final seenCodes = <String>{};
    var totalRows = 0;

    for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      if (_isBlankRow(row, headerColumns.values)) {
        continue;
      }
      totalRows++;
      final rowNumber = rowIndex + 1;

      final messages = <String>[];
      final code = _cellText(row, codeColumn).toUpperCase();
      if (code.isEmpty) {
        messages.add('El código está vacío.');
      } else if (!codePattern.hasMatch(code)) {
        messages.add(
          'Código inválido "$code": usá de 2 a 16 letras o números, por ejemplo MAT101.',
        );
      } else if (seenCodes.contains(code)) {
        messages.add('El código $code está repetido en el archivo.');
      }

      final name = _cellText(row, nameColumn);
      if (name.isEmpty) {
        messages.add('El nombre de la materia está vacío.');
      }

      final termText = _cellText(row, termColumn);
      String term;
      if (yearColumn == null) {
        // Compatibilidad: los archivos viejos traen el término completo en
        // la columna Cuatrimestre y no tienen columna Año.
        term = termText;
        if (term.isEmpty) {
          messages.add('El cuatrimestre o año está vacío.');
        }
      } else {
        final yearText = _cellText(row, yearColumn);
        String? year;
        if (yearText.isEmpty) {
          messages.add('El año está vacío.');
        } else if (!_digitsPattern.hasMatch(yearText)) {
          messages.add(
            'Año inválido "$yearText": usá un número, por ejemplo 1.',
          );
        } else {
          year = yearText;
        }

        String? period;
        if (termText.isEmpty) {
          messages.add('El cuatrimestre está vacío.');
        } else if (_digitsPattern.hasMatch(termText)) {
          period = termText;
        } else {
          // También acepta textos como "2° Cuatrimestre" o
          // "Año 1 · Periodo 2" en la columna Cuatrimestre.
          final parsedPeriod = parseSubjectTerm(termText).period;
          if (parsedPeriod.isEmpty) {
            messages.add(
              'Cuatrimestre inválido "$termText": usá un número de periodo, por ejemplo 1.',
            );
          } else {
            period = parsedPeriod;
          }
        }

        term = year != null && period != null
            ? formatSubjectTerm(year: year, period: period)
            : '';
      }

      final levelText = _cellText(row, levelColumn);
      final degreeLevel = _parseDegreeLevel(levelText);
      if (degreeLevel == null) {
        messages.add(
          levelText.isEmpty
              ? 'El nivel está vacío.'
              : 'Nivel inválido "$levelText": usá Pregrado o Licenciatura.',
        );
      }

      final statusText = _cellText(row, statusColumn);
      final status = _parseStatus(statusText);
      if (status == null) {
        messages.add(
          statusText.isEmpty
              ? 'El estado está vacío.'
              : 'Estado inválido "$statusText": usá Pendiente, Cursando o Promocionado.',
        );
      }

      final prerequisites = <String>[];
      final prerequisitesText = _cellText(row, prerequisitesColumn);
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
    if (value is DoubleCellValue &&
        value.value == value.value.truncateToDouble()) {
      return value.value.toInt().toString();
    }
    return value.toString().trim();
  }

  bool _isBlankRow(List<Data?> row, Iterable<int> columns) {
    for (final column in columns) {
      if (_cellText(row, column).isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  /// Mapea los encabezados normalizados a su índice. Acepta el formato actual
  /// con Año y el formato anterior sin esa columna.
  Map<String, int>? _headerColumns(List<Data?> headerRow) {
    final header = <String, int>{};
    for (var column = 0; column < headerRow.length; column++) {
      final text = _cellText(headerRow, column);
      if (text.isEmpty) {
        continue;
      }
      final key = _normalize(text);
      if (header.containsKey(key)) {
        return null;
      }
      header[key] = column;
    }

    final requiredKeys = _requiredColumns.map(_normalize).toSet();
    final allowedKeys = {...requiredKeys, _normalize('Año')};
    if (header.keys.any((key) => !allowedKeys.contains(key))) {
      return null;
    }
    for (final key in requiredKeys) {
      if (!header.containsKey(key)) {
        return null;
      }
    }
    return header;
  }

  DegreeLevel? _parseDegreeLevel(String value) {
    return switch (_normalize(value)) {
      'pregrado' => DegreeLevel.pregrado,
      'licenciatura' => DegreeLevel.licenciatura,
      'optativas' || 'optativa' => DegreeLevel.optativas,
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
        .replaceAll('ñ', 'n')
        .replaceAll(' ', '');
  }
}
