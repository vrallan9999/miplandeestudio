import 'dart:convert';
import 'dart:typed_data';

import 'package:miplanestudio/models/subject.dart';

class BackupService {
  static const formatName = 'miplanestudio-backup';
  static const formatVersion = 1;
  static const appName = 'MiPlanEstudio';

  static final RegExp _codePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$');

  /// Nombre sugerido para la copia de seguridad, con la fecha en formato ISO.
  String buildFileName({DateTime? date}) {
    final value = date ?? DateTime.now();
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return 'backup_miplanestudio_$year-$month-$day.json';
  }

  /// Serializa las materias a un JSON legible con metadatos del respaldo.
  Uint8List serialize(List<Subject> subjects, {DateTime? now}) {
    final exportDate = now ?? DateTime.now();
    final payload = <String, dynamic>{
      'app': appName,
      'format': formatName,
      'version': formatVersion,
      'exportedAt': exportDate.toIso8601String(),
      'subjects': [for (final subject in subjects) subject.toJson()],
    };
    final text = const JsonEncoder.withIndent('  ').convert(payload);
    return Uint8List.fromList(utf8.encode(text));
  }

  /// Lee y valida un respaldo .json devolviendo las materias encontradas.
  ///
  /// Lanza [FormatException] con un mensaje claro si el archivo está corrupto
  /// o no tiene el formato esperado.
  List<Subject> parseBytes(List<int> bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('El archivo de respaldo está vacío.');
    }

    final String content;
    try {
      var decodedText = utf8.decode(bytes);
      if (decodedText.isNotEmpty && decodedText.codeUnitAt(0) == 0xFEFF) {
        decodedText = decodedText.substring(1);
      }
      content = decodedText;
    } catch (_) {
      throw const FormatException(
        'El archivo no es un texto JSON válido. Asegurate de elegir una copia de seguridad de Mi Plan de Estudio.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(content);
    } catch (_) {
      throw const FormatException(
        'El archivo no contiene un JSON válido o está corrupto.',
      );
    }

    final dynamic rawSubjects;
    if (decoded is Map) {
      final format = decoded['format'];
      if (format is String && format != formatName) {
        throw const FormatException(
          'El archivo no corresponde a una copia de seguridad de Mi Plan de Estudio.',
        );
      }
      final version = decoded['version'];
      if (version is num && version > formatVersion) {
        throw const FormatException(
          'La copia de seguridad fue creada con una versión más nueva de la aplicación.',
        );
      }
      rawSubjects = decoded['subjects'];
    } else if (decoded is List) {
      rawSubjects = decoded;
    } else {
      throw const FormatException(
        'El archivo no tiene el formato esperado de una copia de seguridad.',
      );
    }

    if (rawSubjects is! List) {
      throw const FormatException(
        'El archivo no tiene el formato esperado: falta la lista de materias.',
      );
    }

    final subjects = <Subject>[];
    for (var index = 0; index < rawSubjects.length; index++) {
      final item = rawSubjects[index];
      if (item is! Map) {
        throw FormatException(
          'La materia #${index + 1} no tiene el formato esperado.',
        );
      }
      subjects.add(_parseSubject(Map<String, dynamic>.from(item), index + 1));
    }
    return List.unmodifiable(subjects);
  }

  Subject _parseSubject(Map<String, dynamic> json, int position) {
    String fail(String detail) => 'La materia #$position del respaldo $detail.';

    final rawCode = json['code'];
    final code = rawCode is String ? rawCode.trim().toUpperCase() : '';
    if (code.isEmpty) {
      throw FormatException(fail('no tiene un código válido'));
    }
    if (!_codePattern.hasMatch(code)) {
      throw FormatException(fail('tiene un código inválido "$code"'));
    }

    final rawName = json['name'];
    final name = rawName is String ? rawName.trim() : '';
    if (name.isEmpty) {
      throw FormatException(fail('no tiene nombre'));
    }

    final rawTerm = json['term'];
    final term = rawTerm is String ? rawTerm.trim() : '';
    if (term.isEmpty) {
      throw FormatException(fail('no tiene cuatrimestre o año'));
    }

    final rawStatus = json['status'];
    final status = rawStatus is String ? _parseStatus(rawStatus) : null;
    if (status == null) {
      throw FormatException(fail('tiene un estado inválido "$rawStatus"'));
    }

    final rawDegree = json['degreeLevel'];
    final degreeLevel = rawDegree is String
        ? _parseDegreeLevel(rawDegree)
        : null;
    if (degreeLevel == null) {
      throw FormatException(fail('tiene un nivel inválido "$rawDegree"'));
    }

    final rawPrerequisites = json['prerequisites'];
    final prerequisites = <String>[];
    if (rawPrerequisites != null) {
      if (rawPrerequisites is! List) {
        throw FormatException(
          fail('tiene correlativas con un formato inválido'),
        );
      }
      for (final rawPrerequisite in rawPrerequisites) {
        if (rawPrerequisite is! String) {
          throw FormatException(
            fail('tiene una correlativa con un formato inválido'),
          );
        }
        final prerequisite = rawPrerequisite.trim().toUpperCase();
        if (prerequisite.isEmpty) {
          continue;
        }
        if (!_codePattern.hasMatch(prerequisite)) {
          throw FormatException(
            fail('tiene una correlativa inválida "$prerequisite"'),
          );
        }
        if (!prerequisites.contains(prerequisite)) {
          prerequisites.add(prerequisite);
        }
      }
    }

    final rawId = json['id'];
    final id = rawId is String && rawId.trim().isNotEmpty ? rawId.trim() : code;

    return Subject(
      id: id,
      code: code,
      name: name,
      term: term,
      status: status,
      degreeLevel: degreeLevel,
      prerequisites: prerequisites,
    );
  }

  SubjectStatus? _parseStatus(String value) {
    final normalized = value.trim().toLowerCase().replaceAll(' ', '_');
    return switch (normalized) {
      'pendiente' => SubjectStatus.pendiente,
      'en_curso' || 'encurso' => SubjectStatus.enCurso,
      'aprobado' => SubjectStatus.aprobado,
      _ => null,
    };
  }

  DegreeLevel? _parseDegreeLevel(String value) {
    return switch (value.trim().toLowerCase()) {
      'pregrado' => DegreeLevel.pregrado,
      'licenciatura' => DegreeLevel.licenciatura,
      _ => null,
    };
  }
}
