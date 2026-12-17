import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/services/backup_service.dart';

void main() {
  final service = BackupService();

  test('genera el nombre del archivo con la fecha ISO', () {
    expect(
      service.buildFileName(date: DateTime(2026, 12, 16)),
      'backup_miplanestudio_2026-12-16.json',
    );
  });

  test('serializa a JSON legible y permite recuperar las materias', () {
    final subjects = [
      Subject(
        id: 'mat101',
        code: 'MAT101',
        name: 'Matemática I',
        term: '1° Cuatrimestre',
        status: SubjectStatus.aprobado,
        degreeLevel: DegreeLevel.pregrado,
      ),
      Subject(
        id: 'fis201',
        code: 'FIS201',
        name: 'Física II',
        term: '2° Cuatrimestre',
        status: SubjectStatus.enCurso,
        degreeLevel: DegreeLevel.licenciatura,
        prerequisites: const ['MAT101', 'FIS101'],
      ),
    ];

    final bytes = service.serialize(
      subjects,
      now: DateTime(2026, 12, 16, 10, 30),
    );
    final text = utf8.decode(bytes);

    expect(text, contains('\n  "app": "MiPlanEstudio"'));
    expect(text, contains('\n  "subjects": ['));
    final decoded = jsonDecode(text) as Map<String, dynamic>;
    expect(decoded['format'], BackupService.formatName);
    expect(decoded['version'], BackupService.formatVersion);
    expect(decoded['exportedAt'], contains('2026-12-16'));

    final restored = service.parseBytes(bytes);
    expect(restored, hasLength(2));
    expect(restored[0].code, 'MAT101');
    expect(restored[0].status, SubjectStatus.aprobado);
    expect(restored[1].code, 'FIS201');
    expect(restored[1].status, SubjectStatus.enCurso);
    expect(restored[1].degreeLevel, DegreeLevel.licenciatura);
    expect(restored[1].prerequisites, ['MAT101', 'FIS101']);
  });

  test('acepta también una lista simple de materias', () {
    final bytes = utf8.encode(
      jsonEncode([
        {
          'code': 'his101',
          'name': 'Historia I',
          'term': '1° Cuatrimestre',
          'status': 'pendiente',
          'degreeLevel': 'pregrado',
          'prerequisites': [],
        },
      ]),
    );

    final subjects = service.parseBytes(bytes);

    expect(subjects, hasLength(1));
    expect(subjects.single.code, 'HIS101');
  });

  test('rechaza archivos vacíos o con JSON inválido', () {
    expect(
      () => service.parseBytes(const []),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('vacío'),
        ),
      ),
    );
    expect(
      () => service.parseBytes(utf8.encode('{esto no es json')),
      throwsA(isA<FormatException>()),
    );
  });

  test('rechaza archivos sin el formato esperado', () {
    expect(
      () => service.parseBytes(utf8.encode(jsonEncode({'foo': 'bar'}))),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('formato esperado'),
        ),
      ),
    );
    expect(
      () => service.parseBytes(
        utf8.encode(jsonEncode({'format': 'otra-cosa', 'subjects': []})),
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('no corresponde'),
        ),
      ),
    );
    expect(
      () => service.parseBytes(
        utf8.encode(
          jsonEncode({
            'subjects': [
              {
                'code': 'mal codigo!',
                'name': 'Materia',
                'term': '1° Cuatrimestre',
                'status': 'pendiente',
                'degreeLevel': 'pregrado',
              },
            ],
          }),
        ),
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('código inválido'),
        ),
      ),
    );
    expect(
      () => service.parseBytes(
        utf8.encode(
          jsonEncode({
            'subjects': [
              {
                'code': 'MAT101',
                'name': 'Matemática I',
                'term': '1° Cuatrimestre',
                'status': 'cursando',
                'degreeLevel': 'pregrado',
              },
            ],
          }),
        ),
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('estado inválido'),
        ),
      ),
    );
  });
}
