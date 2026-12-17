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

    expect(find.byTooltip('Descargar plantilla Excel'), findsNothing);
    expect(find.byTooltip('Importar desde Excel'), findsNothing);

    await tester.tap(find.text('Edición'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Descargar plantilla Excel'), findsOneWidget);
    expect(find.byTooltip('Importar desde Excel'), findsOneWidget);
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
