import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/services/subject_storage.dart';
import 'package:miplanestudio/widgets/prerequisites_dialog.dart';
import 'package:miplanestudio/widgets/subject_editor_dialog.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('el diálogo de correlativas no rompe el layout', (tester) async {
    final catalog = createSeedSubjects();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPrerequisitesDialog(
                context: context,
                subject: catalog.first,
                catalog: catalog,
              ),
              child: const Text('abrir correlativas'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir correlativas'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Guardar correlativas'), findsOneWidget);
    // Las filas muestran solo código y nombre, sin subtítulo de estado/nivel.
    expect(find.textContaining('Pregrado'), findsNothing);
    expect(find.textContaining('Licenciatura'), findsNothing);
    expect(find.textContaining('Pendiente ·'), findsNothing);
    expect(find.textContaining('Cursando ·'), findsNothing);
  });

  testWidgets(
    'el diálogo de correlativas permite desplazarse con muchas materias',
    (tester) async {
      final catalog = [
        for (var i = 0; i < 30; i++)
          Subject(
            id: 'subject-$i',
            code: 'MAT${100 + i}',
            name: 'Materia número ${i + 1}',
            term: '1° Cuatrimestre',
            status: SubjectStatus.pendiente,
            degreeLevel: DegreeLevel.pregrado,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPrerequisitesDialog(
                  context: context,
                  subject: catalog.first,
                  catalog: catalog,
                ),
                child: const Text('abrir correlativas'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir correlativas'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final lastOption = find.text('MAT129 · Materia número 30');
      await tester.scrollUntilVisible(
        lastOption,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(lastOption);
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el editor de materia no rompe el layout', (tester) async {
    final provider = SubjectProvider(_MemoryRepository());
    await tester.pumpWidget(
      ChangeNotifierProvider<SubjectProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSubjectEditorDialog(
                  context: context,
                  subject: createSeedSubjects().first,
                ),
                child: const Text('abrir editor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir editor'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Editar materia'), findsOneWidget);
    expect(
      find.text(
        'Cursando y Promocionado solo se permiten si las correlativas ya están promocionadas.',
      ),
      findsNothing,
    );

    // Ubicación temporal separada en Año y Periodo, precargada desde el
    // modelo existente.
    await tester.enterText(
      find.byKey(const ValueKey('subject-year-field')),
      '2x',
    );
    await tester.pump();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('subject-year-field')),
          )
          .controller!
          .text,
      '2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('subject-period-field')),
      '3',
    );
    await tester.pump();

    // Interactuar con los desplegables no debe romper el layout.
    await tester.tap(find.text('Promocionado').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cursando').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Pregrado').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Licenciatura').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Validación con errores visibles.
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('el editor guarda el term a partir de Año y Periodo numéricos', (
    tester,
  ) async {
    final provider = SubjectProvider(_MemoryRepository());
    SubjectDraft? saved;
    await tester.pumpWidget(
      ChangeNotifierProvider<SubjectProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  saved = await showSubjectEditorDialog(
                    context: context,
                    subject: Subject(
                      id: 'x',
                      code: 'OLD101',
                      name: 'Materia antigua',
                      term: '2° Cuatrimestre',
                      status: SubjectStatus.enCurso,
                      degreeLevel: DegreeLevel.pregrado,
                    ),
                  );
                },
                child: const Text('abrir editor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir editor'));
    await tester.pumpAndSettle();

    expect(find.text('Año'), findsOneWidget);
    expect(find.text('Periodo'), findsOneWidget);
    expect(find.textContaining('Cuatrimestre'), findsNothing);
    // Compatibilidad: "2° Cuatrimestre" se precarga como Año 1 y Periodo 2.
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('subject-year-field')),
          )
          .controller!
          .text,
      '1',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('subject-period-field')),
          )
          .controller!
          .text,
      '2',
    );

    await tester.enterText(
      find.byKey(const ValueKey('subject-year-field')),
      '3',
    );
    await tester.enterText(
      find.byKey(const ValueKey('subject-period-field')),
      '4',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.term, 'Año 3 · Periodo 4');
  });
}

class _MemoryRepository implements SubjectRepository {
  @override
  Future<List<Subject>?> read() async => null;

  @override
  Future<void> write(List<Subject> subjects) async {}
}
