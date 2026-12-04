import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('abre con el plan de ejemplo, filtros y modo solo lectura', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    expect(find.text('Mi Plan de Estudio'), findsOneWidget);
    expect(find.text('Solo Lectura'), findsOneWidget);
    expect(find.text('Habilitadas'), findsOneWidget);
    expect(find.text('Bloqueada'), findsOneWidget);
    expect(find.text('Habilitada para cursar'), findsWidgets);
    expect(find.text('Eliminar'), findsNothing);
    expect(find.text('Agregar materia'), findsNothing);

    await tester.tap(find.text('Edición'));
    await tester.pumpAndSettle();

    expect(find.text('Agregar materia'), findsOneWidget);
    expect(find.text('Eliminar'), findsNWidgets(6));
    expect(find.text('Correlativas'), findsNWidgets(6));
  });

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
