import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'abre con el plan de ejemplo, filtros con contador y modo solo lectura',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      expect(find.text('Mi Plan de Estudio'), findsOneWidget);
      expect(find.byTooltip('Solo Lectura'), findsOneWidget);
      expect(find.byTooltip('Edición'), findsOneWidget);
      expect(find.text('Solo Lectura'), findsNothing);
      expect(find.text('Edición'), findsNothing);
      expect(find.text('Todas (6)'), findsOneWidget);
      expect(find.text('Habilitadas (2)'), findsOneWidget);
      expect(find.text('Aprobadas (2)'), findsOneWidget);
      expect(find.text('En curso (1)'), findsOneWidget);
      expect(find.text('Pendientes (3)'), findsOneWidget);
      expect(find.text('Pregrado (4)'), findsOneWidget);
      expect(find.text('Licenciatura (2)'), findsOneWidget);
      expect(find.text('Bloqueada'), findsOneWidget);
      expect(find.text('Habilitada para cursar'), findsWidgets);
      expect(find.text('Eliminar'), findsNothing);
      expect(find.text('Agregar materia'), findsNothing);
      expect(find.byKey(const ValueKey('edit-career-name')), findsNothing);

      await tester.tap(find.byTooltip('Edición'));
      await tester.pumpAndSettle();

      expect(find.text('Agregar materia'), findsOneWidget);
      expect(find.text('Eliminar'), findsNWidgets(6));
      expect(find.text('Correlativas'), findsNWidgets(6));
      expect(find.byKey(const ValueKey('edit-career-name')), findsOneWidget);
      expect(find.textContaining('En Edición podés'), findsNothing);
    },
  );

  testWidgets('en solo lectura el toque avanza una materia habilitada', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('FIS101'));

    final fisica = find.byKey(const ValueKey('cycle-FIS101'));
    await tester.ensureVisible(fisica);
    await tester.pump();
    await tester.tap(fisica);
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('subject-FIS101')),
        matching: find.text('En curso'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('los contadores de filtros se actualizan al cambiar el estado', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    expect(find.text('Habilitadas (2)'), findsOneWidget);

    final fisica = find.byKey(const ValueKey('cycle-FIS101'));
    await tester.ensureVisible(fisica);
    await tester.pump();
    await tester.tap(fisica);
    await tester.pump();

    expect(find.text('Habilitadas (1)'), findsOneWidget);
    expect(find.text('Pendientes (2)'), findsOneWidget);
    expect(find.text('En curso (2)'), findsOneWidget);
  });

  testWidgets('permite editar y persistir el nombre de la carrera en edición', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    expect(find.text('Mi Plan de Estudio'), findsOneWidget);

    await tester.tap(find.byTooltip('Edición'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('edit-career-name')));
    await tester.pumpAndSettle();

    expect(find.text('Nombre de la carrera'), findsOneWidget);

    // El nombre no puede quedar vacío.
    await tester.enterText(
      find.byKey(const ValueKey('career-name-field')),
      ' ',
    );
    await tester.tap(find.byKey(const ValueKey('career-name-save')));
    await tester.pump();
    expect(find.text('Escribí el nombre de la carrera.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('career-name-field')),
      'Licenciatura en Sistemas',
    );
    await tester.tap(find.byKey(const ValueKey('career-name-save')));
    await tester.pumpAndSettle();

    expect(find.text('Licenciatura en Sistemas'), findsOneWidget);
    expect(find.text('Mi Plan de Estudio'), findsNothing);

    // Se persiste localmente: una instancia nueva de la app lo recupera.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MiPlanEstudioApp(key: ValueKey('reload')));
    await _pumpUntilFound(tester, find.text('MAT101'));
    expect(find.text('Licenciatura en Sistemas'), findsOneWidget);
  });

  testWidgets('en una vista de escritorio entran al menos seis tarjetas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));
    await tester.pumpAndSettle();

    const codes = ['MAT101', 'MAT102', 'FIS101', 'INF101', 'INF201', 'FIS201'];
    for (final code in codes) {
      final rect = tester.getRect(find.byKey(ValueKey('subject-$code')));
      expect(
        rect.bottom,
        lessThanOrEqualTo(800),
        reason: '$code debería entrar completa en la vista.',
      );
    }
  });

  testWidgets(
    'en pantallas angostas los filtros pasan a otra línea sin desbordar',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      expect(tester.takeException(), isNull);
      expect(
        find.ancestor(of: find.text('Todas (6)'), matching: find.byType(Wrap)),
        findsOneWidget,
      );
      expect(find.text('Licenciatura (2)'), findsOneWidget);

      await tester.tap(find.byTooltip('Edición'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Agregar materia'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-career-name')), findsOneWidget);
    },
  );
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 20; attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  fail('No apareció el widget esperado.');
}
