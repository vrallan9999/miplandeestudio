import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('los botones de Excel aparecen solo en modo edición', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    expect(find.byTooltip('Exportar Plan'), findsNothing);
    expect(find.byTooltip('Importar Plan'), findsNothing);
    expect(find.byTooltip('Descargar plantilla Excel'), findsNothing);
    expect(find.byTooltip('Importar desde Excel'), findsNothing);
    expect(find.byTooltip('Respaldo / Backup'), findsNothing);
    expect(find.byKey(const ValueKey('backup-menu')), findsNothing);

    await tester.tap(find.byTooltip('Edición'));
    await tester.pumpAndSettle();

    // Solo hay dos botones de Excel: exportar el plan e importarlo.
    expect(find.byTooltip('Exportar Plan'), findsOneWidget);
    expect(find.byTooltip('Importar Plan'), findsOneWidget);
    expect(find.byTooltip('Descargar plantilla Excel'), findsNothing);
    expect(find.byTooltip('Importar desde Excel'), findsNothing);
    expect(find.byKey(const ValueKey('excel-template-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('excel-import-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('excel-export-button')), findsNothing);
    expect(find.byTooltip('Respaldo / Backup'), findsNothing);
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
