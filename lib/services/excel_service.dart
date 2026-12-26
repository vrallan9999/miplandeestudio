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

class _PlanHeader {
  const _PlanHeader({
    required this.codeColumn,
    required this.nameColumn,
    required this.statusColumn,
    required this.prerequisitesColumn,
    this.typeColumn,
    this.levelColumn,
    this.yearColumn,
    this.periodColumn,
    this.cuatrimestreColumn,
  });

  final int codeColumn;
  final int nameColumn;
  final int statusColumn;
  final int prerequisitesColumn;
  final int? typeColumn;
  final int? levelColumn;
  final int? yearColumn;
  final int? periodColumn;
  final int? cuatrimestreColumn;

  bool get isLegacy => cuatrimestreColumn != null;

  Iterable<int> get allColumns sync* {
    yield codeColumn;
    yield nameColumn;
    yield statusColumn;
    yield prerequisitesColumn;
    if (typeColumn != null) yield typeColumn!;
    if (levelColumn != null) yield levelColumn!;
    if (yearColumn != null) yield yearColumn!;
    if (periodColumn != null) yield periodColumn!;
    if (cuatrimestreColumn != null) yield cuatrimestreColumn!;
  }
}

class _ParsedExcelRow {
  const _ParsedExcelRow({this.subject, required this.errors});

  final Subject? subject;
  final List<String> errors;
}

class ExcelService {
  static const sheetName = 'Plan';

  static const columns = <String>[
    'Codigo',
    'Materia',
    'Estado',
    'Correlativas',
    'Tipo',
    'Nivel',
    'Año',
    'Periodo',
  ];

  static final RegExp codePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$');
  static final RegExp _digitsPattern = RegExp(r'^\d+$');

  /// Nombre de archivo exportado con fecha y hora local en formato 24h:
  /// `plan_de_estudio_exportado(YYYY-MM-DD-HH-MM).xlsx`.
  static String exportFileName(DateTime dateTime) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final year = dateTime.year.toString().padLeft(4, '0');
    final month = twoDigits(dateTime.month);
    final day = twoDigits(dateTime.day);
    final hour = twoDigits(dateTime.hour);
    final minute = twoDigits(dateTime.minute);
    return 'plan_de_estudio_exportado($year-$month-$day-$hour-$minute).xlsx';
  }

  /// Genera la plantilla .xlsx con los encabezados y tres filas de ejemplo.
  Uint8List buildTemplateBytes() {
    const exampleRows = <List<String>>[
      [
        'HIS101',
        'Historia I',
        'Promocionado',
        '',
        'Obligatoria',
        'Pregrado',
        '1',
        'Primer Cuatrimestre',
      ],
      [
        'HIS102',
        'Historia II',
        'Cursando',
        'HIS101',
        'Obligatoria',
        'Pregrado',
        '1',
        'Segundo Cuatrimestre',
      ],
      [
        'HIS201',
        'Historia III',
        'Pendiente',
        'HIS101, HIS102',
        'Obligatoria',
        'Licenciatura',
        '1',
        'Segundo Cuatrimestre',
      ],
    ];
    return _encodeSheet(exampleRows);
  }

  /// Genera un .xlsx con el plan de materias actual usando exactamente el
  /// mismo esquema y formato de valores que la importación.
  Uint8List buildExportBytes(List<Subject> subjects) {
    final rows = <List<String>>[];
    for (final subject in subjects) {
      final termParts = parseSubjectTerm(subject.term);
      final isOptative = subject.degreeLevel == DegreeLevel.optativas;
      rows.add([
        subject.code,
        subject.name,
        subject.status.label,
        subject.prerequisites.join(', '),
        isOptative ? 'Optativa' : 'Obligatoria',
        isOptative ? '' : subject.degreeLevel.label,
        termParts.year,
        formatSubjectPeriodName(termParts.period),
      ]);
    }
    return _encodeSheet(rows);
  }

  Uint8List _encodeSheet(List<List<String>> rows) {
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

    for (var row = 0; row < rows.length; row++) {
      final values = rows[row];
      for (var column = 0; column < columns.length; column++) {
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row + 1),
        );
        cell.value = TextCellValue(
          column < values.length ? values[column] : '',
        );
      }
    }

    const widths = <double>[14, 32, 16, 28, 14, 14, 8, 20];
    for (var column = 0; column < widths.length; column++) {
      sheet.setColumnWidth(column, widths[column]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('No se pudo generar el archivo Excel.');
    }
    return Uint8List.fromList(bytes);
  }

  /// Lee un .xlsx y devuelve las materias válidas junto con los errores de
  /// formato. Si el mismo código aparece varias veces, conserva una única
  /// materia priorizando el estado más avanzado y los datos más completos.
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

    final header = _headerColumns(rows.first);
    if (header == null) {
      throw FormatException(
        'Los encabezados deben ser: ${columns.join(', ')}.',
      );
    }

    final subjects = <Subject>[];
    final indexByCode = <String, int>{};
    final errors = <ExcelRowError>[];
    var totalRows = 0;

    for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
      final row = rows[rowIndex];
      if (_isBlankRow(row, header.allColumns)) {
        continue;
      }
      totalRows++;
      final rowNumber = rowIndex + 1;

      final parsed = _parseRow(row, header);
      if (parsed.errors.isNotEmpty) {
        errors.add(
          ExcelRowError(row: rowNumber, message: parsed.errors.join(' ')),
        );
        continue;
      }

      final subject = parsed.subject!;
      final existingIndex = indexByCode[subject.code];
      if (existingIndex == null) {
        indexByCode[subject.code] = subjects.length;
        subjects.add(subject);
      } else if (_isBetterDuplicate(subject, subjects[existingIndex])) {
        subjects[existingIndex] = subject;
      }
    }

    return ExcelImportResult(
      subjects: List.unmodifiable(subjects),
      errors: List.unmodifiable(errors),
      totalRows: totalRows,
    );
  }

  _ParsedExcelRow _parseRow(List<Data?> row, _PlanHeader header) {
    final messages = <String>[];

    final code = _cellText(row, header.codeColumn).toUpperCase();
    if (code.isEmpty) {
      messages.add('El código está vacío.');
    } else if (!codePattern.hasMatch(code)) {
      messages.add(
        'Código inválido "$code": usá de 2 a 16 letras o números, por ejemplo MAT101.',
      );
    }

    final name = _cellText(row, header.nameColumn);
    if (name.isEmpty) {
      messages.add('El nombre de la materia está vacío.');
    }

    final statusText = _cellText(row, header.statusColumn);
    final status = _parseStatus(statusText);
    if (status == null) {
      messages.add(
        statusText.isEmpty
            ? 'El estado está vacío.'
            : 'Estado inválido "$statusText": usá Pendiente, Cursando o Promocionado.',
      );
    }

    final prerequisites = _parsePrerequisites(
      row,
      header.prerequisitesColumn,
      code,
      messages,
    );

    DegreeLevel? degreeLevel;
    String term;
    if (header.isLegacy) {
      final levelText = header.levelColumn == null
          ? ''
          : _cellText(row, header.levelColumn!);
      if (levelText.isEmpty) {
        degreeLevel = DegreeLevel.pregrado;
      } else {
        degreeLevel = _parseDegreeLevel(levelText);
        if (degreeLevel == null) {
          messages.add(
            'Nivel inválido "$levelText": usá Pregrado o Licenciatura.',
          );
        }
      }
      term = _parseLegacyTerm(row, header, messages);
    } else {
      final typeText = _cellText(row, header.typeColumn!);
      final levelText = _cellText(row, header.levelColumn!);
      degreeLevel = _resolveDegreeLevel(typeText, levelText, messages);
      term = _parseNewTerm(row, header, messages);
    }

    if (messages.isNotEmpty) {
      return _ParsedExcelRow(errors: messages);
    }

    return _ParsedExcelRow(
      errors: const [],
      subject: Subject(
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

  String _parseNewTerm(
    List<Data?> row,
    _PlanHeader header,
    List<String> messages,
  ) {
    final yearText = _cellText(row, header.yearColumn!);
    final periodText = _cellText(row, header.periodColumn!);

    String? year;
    if (yearText.isNotEmpty) {
      if (_digitsPattern.hasMatch(yearText)) {
        year = yearText;
      } else {
        final parsedYear = parseSubjectTerm(yearText).year;
        if (parsedYear.isEmpty) {
          messages.add(
            'Año inválido "$yearText": usá un número, por ejemplo 1.',
          );
        } else {
          year = parsedYear;
        }
      }
    }

    String? period;
    if (periodText.isNotEmpty) {
      final parsedPeriod = parsePeriodKey(periodText);
      if (parsedPeriod.isEmpty) {
        messages.add(
          'Periodo inválido "$periodText": usá Primer Cuatrimestre, Segundo Cuatrimestre, etc.',
        );
      } else {
        period = parsedPeriod;
      }
    }

    return formatSubjectTerm(year: year ?? '', period: period ?? '');
  }

  String _parseLegacyTerm(
    List<Data?> row,
    _PlanHeader header,
    List<String> messages,
  ) {
    final termText = _cellText(row, header.cuatrimestreColumn!);
    if (header.yearColumn == null) {
      if (termText.isEmpty) {
        messages.add('El cuatrimestre o año está vacío.');
      }
      return termText;
    }

    final yearText = _cellText(row, header.yearColumn!);
    String? year;
    if (yearText.isEmpty) {
      messages.add('El año está vacío.');
    } else if (!_digitsPattern.hasMatch(yearText)) {
      messages.add('Año inválido "$yearText": usá un número, por ejemplo 1.');
    } else {
      year = yearText;
    }

    String? period;
    if (termText.isEmpty) {
      messages.add('El cuatrimestre está vacío.');
    } else if (_digitsPattern.hasMatch(termText)) {
      period = termText;
    } else {
      final parsedPeriod = parseSubjectTerm(termText).period;
      if (parsedPeriod.isEmpty) {
        messages.add(
          'Cuatrimestre inválido "$termText": usá un número de periodo, por ejemplo 1.',
        );
      } else {
        period = parsedPeriod;
      }
    }

    return year != null && period != null
        ? formatSubjectTerm(year: year, period: period)
        : '';
  }

  DegreeLevel? _resolveDegreeLevel(
    String typeText,
    String levelText,
    List<String> messages,
  ) {
    final normalizedType = _normalize(typeText);
    final normalizedLevel = _normalize(levelText);
    final optativeType =
        normalizedType == 'optativa' ||
        normalizedType == 'optativas' ||
        normalizedType == 'optativo' ||
        normalizedType == 'optativos';
    final obligatoryType =
        normalizedType.isEmpty ||
        normalizedType == 'obligatoria' ||
        normalizedType == 'obligatorias' ||
        normalizedType == 'obligatorio' ||
        normalizedType == 'obligatorios';
    final optativeLevel =
        normalizedLevel == 'optativa' ||
        normalizedLevel == 'optativas' ||
        normalizedLevel == 'optativo' ||
        normalizedLevel == 'optativos';

    if (!optativeType && !obligatoryType) {
      messages.add('Tipo inválido "$typeText": usá Obligatoria u Optativa.');
    }
    if (optativeType || optativeLevel) {
      return DegreeLevel.optativas;
    }
    if (normalizedLevel.isEmpty) {
      return DegreeLevel.pregrado;
    }
    final level = _parseDegreeLevel(levelText);
    if (level == null) {
      messages.add('Nivel inválido "$levelText": usá Pregrado o Licenciatura.');
    }
    return level;
  }

  List<String> _parsePrerequisites(
    List<Data?> row,
    int column,
    String code,
    List<String> messages,
  ) {
    final prerequisites = <String>[];
    final prerequisitesText = _cellText(row, column);
    if (prerequisitesText.isEmpty) {
      return prerequisites;
    }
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
    return prerequisites;
  }

  bool _isBetterDuplicate(Subject candidate, Subject current) {
    final statusComparison = _statusPriority(candidate.status)
        .compareTo(_statusPriority(current.status));
    if (statusComparison != 0) {
      return statusComparison > 0;
    }
    return _completenessScore(candidate) > _completenessScore(current);
  }

  int _statusPriority(SubjectStatus status) => switch (status) {
    SubjectStatus.pendiente => 0,
    SubjectStatus.enCurso => 1,
    SubjectStatus.aprobado => 2,
  };

  int _completenessScore(Subject subject) {
    var score = 0;
    final termParts = parseSubjectTerm(subject.term);
    if (termParts.year.isNotEmpty) {
      score += 20;
    }
    if (termParts.period.isNotEmpty) {
      score += 20;
    }
    if (subject.prerequisites.isNotEmpty) {
      score += 100 + subject.prerequisites.length * 10;
    }
    if (subject.name.trim().isNotEmpty) {
      score += 1;
    }
    return score;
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

  /// Mapea los encabezados normalizados a su índice. Acepta el esquema actual
  /// con hoja "Plan" y también los formatos anteriores para no perder datos.
  _PlanHeader? _headerColumns(List<Data?> headerRow) {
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

    final knownKeys = <String>{
      for (final name in columns) _normalize(name),
      _normalize('Cuatrimestre'),
    };
    if (header.keys.any((key) => !knownKeys.contains(key))) {
      return null;
    }

    bool has(String name) => header.containsKey(_normalize(name));
    int? indexOf(String name) => header[_normalize(name)];

    if (!has('Codigo') ||
        !has('Materia') ||
        !has('Estado') ||
        !has('Correlativas')) {
      return null;
    }

    final hasNewFormat =
        has('Tipo') &&
        has('Nivel') &&
        has('Año') &&
        has('Periodo') &&
        !has('Cuatrimestre');
    if (hasNewFormat) {
      return _PlanHeader(
        codeColumn: indexOf('Codigo')!,
        nameColumn: indexOf('Materia')!,
        statusColumn: indexOf('Estado')!,
        prerequisitesColumn: indexOf('Correlativas')!,
        typeColumn: indexOf('Tipo')!,
        levelColumn: indexOf('Nivel')!,
        yearColumn: indexOf('Año')!,
        periodColumn: indexOf('Periodo')!,
      );
    }

    final hasLegacyFormat =
        has('Cuatrimestre') && has('Nivel') && !has('Tipo') && !has('Periodo');
    if (hasLegacyFormat) {
      return _PlanHeader(
        codeColumn: indexOf('Codigo')!,
        nameColumn: indexOf('Materia')!,
        statusColumn: indexOf('Estado')!,
        prerequisitesColumn: indexOf('Correlativas')!,
        levelColumn: indexOf('Nivel')!,
        yearColumn: indexOf('Año'),
        cuatrimestreColumn: indexOf('Cuatrimestre')!,
      );
    }

    return null;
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
