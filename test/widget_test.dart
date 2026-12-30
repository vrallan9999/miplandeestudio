import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/main.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/services/subject_storage.dart';
import 'package:miplanestudio/widgets/subject_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Cargamos la tipografía real para medir los botones como en el teléfono.
    final loader = FontLoader('Atkinson Hyperlegible')
      ..addFont(
        rootBundle.load('assets/fonts/AtkinsonHyperlegible-Regular.ttf'),
      );
    await loader.load();
  });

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
      expect(
        find.byKey(const ValueKey('type-level-dropdown-button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('type-dropdown-button')), findsNothing);
      expect(find.byKey(const ValueKey('level-dropdown-button')), findsNothing);
      expect(
        find.byKey(const ValueKey('year-period-dropdown-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('status-dropdown-button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('year-dropdown-button')), findsNothing);
      expect(
        find.byKey(const ValueKey('period-dropdown-button')),
        findsNothing,
      );
      expect(find.text('Tipo y Nivel'), findsOneWidget);
      expect(find.text('Año y Periodo'), findsOneWidget);
      expect(find.text('Año'), findsNothing);
      expect(find.text('Periodo'), findsNothing);
      expect(find.text('Estado'), findsOneWidget);
      expect(find.text('Todos'), findsNothing);
      expect(find.textContaining('/'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
      await tester.pumpAndSettle();
      expect(find.text('Habilitadas (2)'), findsOneWidget);
      expect(find.text('Promocionadas (2)'), findsOneWidget);
      expect(find.text('Cursando (1)'), findsOneWidget);
      expect(find.text('Pendientes (3)'), findsOneWidget);
      await tester.tapAt(const Offset(5, 580));
      await tester.pumpAndSettle();
      // El marco y las correlativas quedan ocultos por defecto; solo se
      // muestra el candado en las materias que tienen correlativas.
      expect(find.text('Bloqueada'), findsNothing);
      expect(find.text('Habilitada para cursar'), findsNothing);
      expect(find.byKey(const ValueKey('gate-FIS101')), findsNothing);
      expect(
        find.byKey(const ValueKey('prerequisite-toggle-FIS101')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('prerequisite-toggle-MAT101')),
        findsNothing,
      );
      expect(find.textContaining('Tocá o hacé clic'), findsNothing);
      expect(find.text('Sin correlativas'), findsNothing);
      expect(find.textContaining('Correlativas:'), findsNothing);
      expect(
        find.text('Todas las correlativas están aprobadas.'),
        findsNothing,
      );
      expect(find.textContaining('Falta aprobar'), findsNothing);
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

  testWidgets(
    'alternar el modo reutiliza las tarjetas y conserva su estado desplegado',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      final cardFinder = find.byKey(const ValueKey('subject-FIS101'));
      final cardBefore = tester.widget<SubjectCard>(cardFinder);
      final stateBefore = tester.state(cardFinder);

      final prerequisiteToggle = find.byKey(
        const ValueKey('prerequisite-toggle-FIS101'),
      );
      await tester.ensureVisible(prerequisiteToggle);
      await tester.pump();
      await tester.tap(prerequisiteToggle);
      await tester.pump();
      expect(find.byKey(const ValueKey('gate-FIS101')), findsOneWidget);

      await tester.tap(find.byTooltip('Edición'));
      await tester.pumpAndSettle();

      expect(find.text('Agregar materia'), findsOneWidget);
      expect(
        identical(tester.widget<SubjectCard>(cardFinder), cardBefore),
        isTrue,
      );
      expect(identical(tester.state(cardFinder), stateBefore), isTrue);
      expect(find.byKey(const ValueKey('gate-FIS101')), findsOneWidget);

      await tester.tap(find.byTooltip('Solo Lectura'));
      await tester.pumpAndSettle();

      expect(find.text('Agregar materia'), findsNothing);
      expect(
        identical(tester.widget<SubjectCard>(cardFinder), cardBefore),
        isTrue,
      );
      expect(identical(tester.state(cardFinder), stateBefore), isTrue);
      expect(find.byKey(const ValueKey('gate-FIS101')), findsOneWidget);
    },
  );

  testWidgets(
    'el chip de estado abre un selector explícito con las tres opciones',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('FIS101'));

      final card = find.byKey(const ValueKey('subject-FIS101'));
      await tester.ensureVisible(card);
      await tester.pump();

      // Tocar el cuerpo o el título de la tarjeta no debe cambiar el estado.
      // El título solo muestra un aviso temporal con el nombre completo.
      await tester.tap(
        find.descendant(of: card, matching: find.text('Física I')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('subject-name-callout-FIS101')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('Pendiente')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('subject-name-callout-FIS101')),
        findsNothing,
      );

      // El chip de estado abre un selector con las tres opciones explícitas.
      final statusChip = find.byKey(const ValueKey('cycle-FIS101'));
      await tester.tap(statusChip);
      await tester.pumpAndSettle();
      expect(find.text('Elegir estado'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('subject-status-option-pendiente')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('subject-status-option-en_curso')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('subject-status-option-aprobado')),
        findsOneWidget,
      );

      // Se elige directamente Promocionado sin ciclar por Cursando.
      await tester.tap(
        find.byKey(const ValueKey('subject-status-option-aprobado')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: card, matching: find.text('Promocionado')),
        findsOneWidget,
      );

      // También se puede volver directo a Pendiente.
      await tester.tap(statusChip);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('subject-status-option-pendiente')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: card, matching: find.text('Pendiente')),
        findsOneWidget,
      );

      // Una materia bloqueada no puede cambiar a Cursando.
      final blockedCard = find.byKey(const ValueKey('subject-FIS201'));
      await tester.ensureVisible(blockedCard);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cycle-FIS201')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('subject-status-option-en_curso')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: blockedCard, matching: find.text('Pendiente')),
        findsOneWidget,
      );
      expect(find.textContaining('falta aprobar'), findsOneWidget);
    },
  );

  testWidgets('los contadores de filtros se actualizan al cambiar el estado', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
    await tester.pumpAndSettle();
    expect(find.text('Habilitadas (2)'), findsOneWidget);
    await tester.tapAt(const Offset(5, 580));
    await tester.pumpAndSettle();

    final fisica = find.byKey(const ValueKey('cycle-FIS101'));
    await tester.ensureVisible(fisica);
    await tester.pump();
    await tester.tap(fisica);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('subject-status-option-en_curso')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
    await tester.pumpAndSettle();
    expect(find.text('Habilitadas (1)'), findsOneWidget);
    expect(find.text('Pendientes (2)'), findsOneWidget);
    expect(find.text('Cursando (2)'), findsOneWidget);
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

    const codes = ['MAT101', 'FIS101', 'INF101', 'MAT102', 'INF201', 'FIS201'];
    for (final code in codes) {
      final rect = tester.getRect(find.byKey(ValueKey('subject-$code')));
      expect(
        rect.bottom,
        lessThanOrEqualTo(640),
        reason: '$code debería entrar completo en la vista.',
      );
    }
  });

  testWidgets('las tarjetas se ordenan por cuatrimestre en la vista', (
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

    const codes = ['MAT101', 'FIS101', 'INF101', 'MAT102', 'INF201', 'FIS201'];
    final positions = [
      for (final code in codes)
        tester.getTopLeft(find.byKey(ValueKey('subject-$code'))),
    ];
    for (var index = 1; index < positions.length; index++) {
      final previous = positions[index - 1];
      final current = positions[index];
      final sameRow = (current.dy - previous.dy).abs() < 0.5;
      if (sameRow) {
        expect(
          current.dx,
          greaterThan(previous.dx),
          reason: '${codes[index]} debería ir después de ${codes[index - 1]}.',
        );
      } else {
        expect(
          current.dy,
          greaterThan(previous.dy),
          reason: '${codes[index]} debería ir en una fila posterior.',
        );
      }
    }
  });

  testWidgets(
    'las tarjetas reservan el color semántico para el estado y usan marcos neutros',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      BoxDecoration decorationOf(Finder finder) {
        final container = tester.widget<Container>(
          find.descendant(of: finder, matching: find.byType(Container)).first,
        );
        return container.decoration! as BoxDecoration;
      }

      final codeBadge = decorationOf(
        find.byKey(const ValueKey('code-badge-MAT101')),
      );
      final yearBadge = decorationOf(
        find.byKey(const ValueKey('year-badge-MAT101')),
      );
      final statusBadge = decorationOf(
        find.byKey(const ValueKey('status-badge-MAT101')),
      );

      // Ya no se muestran los chips de nivel ni de periodo.
      expect(find.byKey(const ValueKey('level-badge-MAT101')), findsNothing);
      expect(find.byKey(const ValueKey('term-badge-MAT101')), findsNothing);
      final mat101Card = find.byKey(const ValueKey('subject-MAT101'));
      expect(
        find.descendant(of: mat101Card, matching: find.text('Pregrado')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: mat101Card,
          matching: find.textContaining('Periodo'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: mat101Card, matching: find.text('1º Año')),
        findsOneWidget,
      );

      // Código y año comparten el chip neutro.
      expect(codeBadge.color, yearBadge.color);
      expect(
        (codeBadge.border! as Border).top.color,
        (yearBadge.border! as Border).top.color,
      );
      expect(codeBadge.color, const Color(0xFFF1F3F6));
      expect((codeBadge.border! as Border).top.color, const Color(0xFFD8DEE6));

      // El chip de estado conserva el color semántico (Promocionado).
      expect(statusBadge.color, const Color(0xFFE5F6EC));
      expect(statusBadge.color, isNot(codeBadge.color));

      // El borde de la tarjeta usa el acento suave del estado.
      final card = tester.widget<Card>(
        find.descendant(
          of: find.byKey(const ValueKey('subject-MAT101')),
          matching: find.byType(Card),
        ),
      );
      final shape = card.shape! as RoundedRectangleBorder;
      expect(shape.side.color, const Color(0xFF7FB89A));
      // Cada estado usa un relleno muy claro y conserva su borde sutil.
      expect(card.color, const Color(0xFFF3FAF6));
      final cursandoCard = tester.widget<Card>(
        find.descendant(
          of: find.byKey(const ValueKey('subject-MAT102')),
          matching: find.byType(Card),
        ),
      );
      expect(cursandoCard.color, const Color(0xFFF3F8FE));
      expect(
        (cursandoCard.shape! as RoundedRectangleBorder).side.color,
        const Color(0xFF8CAAD6),
      );
      final pendienteCard = tester.widget<Card>(
        find.descendant(
          of: find.byKey(const ValueKey('subject-FIS101')),
          matching: find.byType(Card),
        ),
      );
      expect(pendienteCard.color, const Color(0xFFFFFAEE));
      expect(
        (pendienteCard.shape! as RoundedRectangleBorder).side.color,
        const Color(0xFFD9B25F),
      );
      // Pendiente bloqueada por correlativas: relleno rojo muy tenue y borde
      // amarillo/ámbar de Pendiente.
      final pendienteBloqueadaCard = tester.widget<Card>(
        find.descendant(
          of: find.byKey(const ValueKey('subject-FIS201')),
          matching: find.byType(Card),
        ),
      );
      expect(pendienteBloqueadaCard.color, const Color(0xFFFEF0F0));
      expect(
        (pendienteBloqueadaCard.shape! as RoundedRectangleBorder).side.color,
        const Color(0xFFD9B25F),
      );

      // Las correlativas se despliegan directamente desde el botón de
      // correlativas, sin marco ni fondo que las rodee.
      final toggleFis101 = find.byKey(
        const ValueKey('prerequisite-toggle-FIS101'),
      );
      await tester.ensureVisible(toggleFis101);
      await tester.pump();
      await tester.tap(toggleFis101);
      final toggleFis201 = find.byKey(
        const ValueKey('prerequisite-toggle-FIS201'),
      );
      await tester.ensureVisible(toggleFis201);
      await tester.pump();
      await tester.tap(toggleFis201);
      await tester.pump();

      final gateFinder = find.byKey(const ValueKey('gate-FIS101'));
      expect(gateFinder, findsOneWidget);
      expect(tester.widget(gateFinder), isA<Wrap>());
      expect(
        find.byKey(const ValueKey('prerequisite-FIS101-MAT101')),
        findsOneWidget,
      );

      // Los chips de correlativas se diferencian por ícono semántico
      // (tilde verde / candado rojo) y contraste discreto.
      Color chipBorder(Container container) {
        final decoration = container.decoration! as BoxDecoration;
        return (decoration.border! as Border).top.color;
      }

      final approvedChip = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('prerequisite-FIS101-MAT101')),
              matching: find.byType(Container),
            )
            .first,
      );
      final pendingChip = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('prerequisite-FIS201-MAT102')),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(chipBorder(approvedChip), const Color(0xFFCBD5E1));
      expect(chipBorder(pendingChip), const Color(0xFFE2E8F0));

      final approvedIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const ValueKey('prerequisite-FIS101-MAT101')),
          matching: find.byType(Icon),
        ),
      );
      expect(approvedIcon.icon, Icons.check_circle);
      expect(approvedIcon.color, const Color(0xFF085C32));

      final pendingIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const ValueKey('prerequisite-FIS201-MAT102')),
          matching: find.byType(Icon),
        ),
      );
      expect(pendingIcon.icon, Icons.lock);
      expect(pendingIcon.color, const Color(0xFF8E1212));
    },
  );

  testWidgets('solo la acción Eliminar usa rojo en modo edición', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    await tester.tap(find.byTooltip('Edición'));
    await tester.pumpAndSettle();

    OutlinedButton buttonFor(String label) => tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(label).first,
        matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
      ),
    );

    expect(
      buttonFor('Eliminar').style?.foregroundColor?.resolve({}),
      const Color(0xFF8E1212),
    );
    expect(
      buttonFor('Editar').style?.foregroundColor?.resolve({}),
      isNot(const Color(0xFF8E1212)),
    );
    expect(
      buttonFor('Correlativas').style?.foregroundColor?.resolve({}),
      isNot(const Color(0xFF8E1212)),
    );
  });

  testWidgets(
    'las correlativas se muestran como chips dentro del estado de cursada',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('FIS101'));

      // Las correlativas están ocultas hasta pulsar el botón de correlativas.
      final aprobada = find.byKey(const ValueKey('prerequisite-FIS101-MAT101'));
      expect(aprobada, findsNothing);

      Icon prerequisiteIcon(String code) => tester.widget<Icon>(
        find.descendant(
          of: find.byKey(ValueKey('prerequisite-toggle-$code')),
          matching: find.byType(Icon),
        ),
      );

      // Todas usan el mismo ícono de correlativas del modo Edición.
      expect(prerequisiteIcon('FIS101').icon, Icons.account_tree_outlined);
      expect(prerequisiteIcon('MAT102').icon, Icons.account_tree_outlined);
      expect(prerequisiteIcon('FIS201').icon, Icons.account_tree_outlined);

      // FIS101 tiene su correlativa MAT101 promocionada: verde.
      expect(prerequisiteIcon('FIS101').color, const Color(0xFF085C32));
      // MAT102 también tiene todas sus correlativas promocionadas.
      expect(prerequisiteIcon('MAT102').color, const Color(0xFF085C32));
      // FIS201 tiene correlativas sin promocionar: rojo.
      expect(prerequisiteIcon('FIS201').color, const Color(0xFF8E1212));
      final fis101LockBefore = (
        icon: prerequisiteIcon('FIS101').icon,
        color: prerequisiteIcon('FIS101').color,
      );
      final fis201LockBefore = (
        icon: prerequisiteIcon('FIS201').icon,
        color: prerequisiteIcon('FIS201').color,
      );

      // Desplegar FIS101, MAT102 y FIS201 desde sus botones de correlativas.
      for (final code in ['FIS101', 'MAT102', 'FIS201']) {
        final toggle = find.byKey(ValueKey('prerequisite-toggle-$code'));
        await tester.ensureVisible(toggle);
        await tester.pump();
        await tester.tap(toggle);
        await tester.pump();
      }

      // Expandir u ocultar no cambia el ícono ni el color del botón: solo
      // depende del estado real de las correlativas.
      expect(prerequisiteIcon('FIS101').icon, fis101LockBefore.icon);
      expect(prerequisiteIcon('FIS101').color, fis101LockBefore.color);
      expect(prerequisiteIcon('FIS201').icon, fis201LockBefore.icon);
      expect(prerequisiteIcon('FIS201').color, fis201LockBefore.color);
      expect(prerequisiteIcon('MAT102').icon, Icons.account_tree_outlined);
      expect(prerequisiteIcon('MAT102').color, const Color(0xFF085C32));

      // Pulsar el botón de correlativas no debe cambiar el estado de la
      // materia.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('subject-FIS101')),
          matching: find.text('Pendiente'),
        ),
        findsOneWidget,
      );

      // El panel desplegado no repite el encabezado ni su candado.
      expect(find.text('Bloqueada'), findsNothing);
      expect(find.text('Habilitada para cursar'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('gate-FIS101')),
          matching: find.byIcon(Icons.lock),
        ),
        findsNothing,
      );

      // FIS101 está pendiente y su correlativa MAT101 está promocionada:
      // tilde verde.
      expect(aprobada, findsOneWidget);
      expect(
        find.descendant(
          of: aprobada,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsOneWidget,
      );
      final aprobadaIcon = tester.widget<Icon>(
        find.descendant(of: aprobada, matching: find.byType(Icon)),
      );
      expect(aprobadaIcon.color, const Color(0xFF085C32));
      expect(
        find.descendant(of: aprobada, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.descendant(of: aprobada, matching: find.byType(TextButton)),
        findsNothing,
      );
      expect(find.text('MAT101'), findsWidgets);
      expect(
        find.descendant(of: aprobada, matching: find.text('Matemática I')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: aprobada, matching: find.text('MAT101')),
        findsNothing,
      );

      // Una materia en Cursando despliega directamente sus chips de
      // correlativas.
      final cursando = find.byKey(const ValueKey('gate-MAT102'));
      expect(cursando, findsOneWidget);
      final correlativaCursando = find.byKey(
        const ValueKey('prerequisite-MAT102-MAT101'),
      );
      expect(correlativaCursando, findsOneWidget);
      expect(
        find.descendant(
          of: correlativaCursando,
          matching: find.text('Matemática I'),
        ),
        findsOneWidget,
      );
      expect(find.text('Sin correlativas'), findsNothing);
      expect(find.textContaining('Correlativas:'), findsNothing);
      expect(
        find.text('Todas las correlativas están aprobadas.'),
        findsNothing,
      );
      expect(find.textContaining('Falta aprobar'), findsNothing);

      // FIS201 está bloqueada por FIS101 y MAT102, ambas sin aprobar.
      final pendienteFis101 = find.byKey(
        const ValueKey('prerequisite-FIS201-FIS101'),
      );
      final pendienteMat102 = find.byKey(
        const ValueKey('prerequisite-FIS201-MAT102'),
      );
      expect(pendienteFis101, findsOneWidget);
      expect(pendienteMat102, findsOneWidget);
      for (final chip in [pendienteFis101, pendienteMat102]) {
        expect(
          find.descendant(of: chip, matching: find.byIcon(Icons.lock)),
          findsOneWidget,
        );
        final lockIcon = tester.widget<Icon>(
          find.descendant(of: chip, matching: find.byType(Icon)),
        );
        expect(lockIcon.color, const Color(0xFF8E1212));
      }

      // Al cambiar el estado, los chips y el botón de correlativas se
      // actualizan en tiempo real.
      final cycleMat101 = find.byKey(const ValueKey('cycle-MAT101'));
      await tester.ensureVisible(cycleMat101);
      await tester.pump();
      await tester.tap(cycleMat101);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('subject-status-option-pendiente')),
      );
      await tester.pumpAndSettle();

      expect(prerequisiteIcon('FIS101').color, const Color(0xFF8E1212));
      expect(prerequisiteIcon('FIS101').icon, Icons.account_tree_outlined);
      expect(prerequisiteIcon('MAT102').color, const Color(0xFF8E1212));
      expect(prerequisiteIcon('MAT102').icon, Icons.account_tree_outlined);
      expect(
        find.descendant(
          of: aprobada,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: aprobada, matching: find.byIcon(Icons.lock)),
        findsOneWidget,
      );
      final correlativaPendienteIcon = tester.widget<Icon>(
        find.descendant(of: aprobada, matching: find.byType(Icon)),
      );
      expect(correlativaPendienteIcon.color, const Color(0xFF8E1212));
      expect(find.text('Bloqueada'), findsNothing);
      expect(find.text('Habilitada para cursar'), findsNothing);

      // FIS101 quedó Pendiente y bloqueada: su relleno pasa a rojo muy tenue
      // y conserva el borde amarillo/ámbar de Pendiente.
      final fisicaUnoCard = tester.widget<Card>(
        find.descendant(
          of: find.byKey(const ValueKey('subject-FIS101')),
          matching: find.byType(Card),
        ),
      );
      expect(fisicaUnoCard.color, const Color(0xFFFEF0F0));
      expect(
        (fisicaUnoCard.shape! as RoundedRectangleBorder).side.color,
        const Color(0xFFD9B25F),
      );
    },
  );

  testWidgets(
    'las tarjetas colapsadas tienen altura uniforme y el botón de correlativas es circular',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));
      await tester.pumpAndSettle();

      final withoutLock = tester.getSize(
        find.byKey(const ValueKey('subject-MAT101')),
      );
      final withLock = tester.getSize(
        find.byKey(const ValueKey('subject-FIS101')),
      );
      expect(withLock.height, withoutLock.height);

      final toggle = tester.widget<IconButton>(
        find.byKey(const ValueKey('prerequisite-toggle-FIS101')),
      );
      expect(toggle.iconSize, 26);
      expect(toggle.icon, isA<Icon>());
      expect((toggle.icon as Icon).icon, Icons.account_tree_outlined);
      expect(toggle.style?.shape?.resolve({}), isA<CircleBorder>());
      expect(
        toggle.constraints,
        const BoxConstraints.tightFor(width: 48, height: 48),
      );

      // El botón de correlativas queda centrado verticalmente respecto del
      // bloque de las dos filas superiores (chips + título).
      final toggleRect = tester.getRect(
        find.byKey(const ValueKey('prerequisite-toggle-FIS101')),
      );
      final badgeRect = tester.getRect(
        find.byKey(const ValueKey('code-badge-FIS101')),
      );
      final titleRect = tester.getRect(
        find.descendant(
          of: find.byKey(const ValueKey('subject-FIS101')),
          matching: find.text('Física I'),
        ),
      );
      final blockCenterY = (badgeRect.top + titleRect.bottom) / 2;
      expect(toggleRect.center.dy, moreOrLessEquals(blockCenterY, epsilon: 3));
      expect(toggleRect.height, moreOrLessEquals(48, epsilon: 0.1));
    },
  );

  testWidgets('solo el nombre de la carrera y la materia usan negrita', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    final appBarTitle = tester.widget<Text>(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Mi Plan de Estudio'),
      ),
    );
    final titleStyle = tester
        .widget<DefaultTextStyle>(
          find
              .ancestor(
                of: find.byWidget(appBarTitle),
                matching: find.byType(DefaultTextStyle),
              )
              .first,
        )
        .style;
    expect(
      appBarTitle.style?.fontWeight ?? titleStyle.fontWeight,
      FontWeight.w700,
    );

    final subjectTitle = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('subject-MAT101')),
        matching: find.text('Matemática I'),
      ),
    );
    expect(subjectTitle.style?.fontWeight, FontWeight.w700);

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      materialApp.theme?.textTheme.bodyMedium?.fontFamily,
      'Atkinson Hyperlegible',
    );
    expect(
      materialApp.theme?.textTheme.titleMedium?.fontFamily,
      'Atkinson Hyperlegible',
    );
    expect(
      materialApp.theme?.appBarTheme.titleTextStyle?.fontFamily,
      'Atkinson Hyperlegible',
    );

    // Chips, botones y demás textos de la tarjeta no usan negrita.
    const subjectTitles = {'MAT101': 'Matemática I', 'FIS101': 'Física I'};
    for (final entry in subjectTitles.entries) {
      final card = find.byKey(ValueKey('subject-${entry.key}'));
      final texts = tester.widgetList<Text>(
        find.descendant(of: card, matching: find.byType(Text)),
      );
      for (final text in texts) {
        if (text.data == entry.value) {
          continue;
        }
        final weight = text.style?.fontWeight;
        expect(
          weight == null || weight.value < FontWeight.w600.value,
          isTrue,
          reason: '${text.data} no debería usar negrita.',
        );
      }
    }

    for (final label in ['Pendiente', 'Promocionado', 'Estado']) {
      final texts = tester.widgetList<Text>(find.text(label));
      for (final text in texts) {
        final weight = text.style?.fontWeight;
        expect(weight == null || weight.value < FontWeight.w600.value, isTrue);
      }
    }
  });

  testWidgets('tolera el primer frame sin ancho disponible', (tester) async {
    tester.view.physicalSize = const Size(0, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await tester.pump();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(393, 873);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.text('MAT101'), findsOneWidget);
  });

  testWidgets(
    'en pantallas angostas los filtros compactos entran en una sola línea',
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
        find.ancestor(
          of: find.byKey(const ValueKey('status-dropdown-button')),
          matching: find.byType(Wrap),
        ),
        findsOneWidget,
      );

      // Todos los filtros compactos comparten la misma fila sin desbordar.
      final typeLevelRect = tester.getRect(
        find.byKey(const ValueKey('type-level-dropdown-button')),
      );
      final yearPeriodRect = tester.getRect(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      final statusRect = tester.getRect(
        find.byKey(const ValueKey('status-dropdown-button')),
      );
      expect(
        yearPeriodRect.top,
        moreOrLessEquals(typeLevelRect.top, epsilon: 0.1),
      );
      expect(statusRect.top, moreOrLessEquals(typeLevelRect.top, epsilon: 0.1));
      expect(statusRect.right, lessThanOrEqualTo(360));

      final typeLevelButton = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('type-level-dropdown-button')),
      );
      final padding =
          typeLevelButton.style?.padding?.resolve({}) as EdgeInsets?;
      expect(padding?.left, lessThanOrEqualTo(8));
      expect(padding?.right, lessThanOrEqualTo(8));
      await tester.tap(
        find.byKey(const ValueKey('type-level-dropdown-button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('type-option-obligatoria')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('type-option-optativa')),
        findsOneWidget,
      );
      expect(find.byType(Divider), findsOneWidget);
      expect(
        find.byKey(const ValueKey('level-option-pregrado')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('level-option-licenciatura')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('level-option-optativas')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 580));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edición'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Agregar materia'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-career-name')), findsOneWidget);
    },
  );

  testWidgets('el título de la materia queda en una sola línea compacta', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    final title = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('subject-MAT101')),
        matching: find.text('Matemática I'),
      ),
    );
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    expect(title.style?.fontSize, 15);
  });

  testWidgets('las etiquetas y chips de la tarjeta bajan 1 pt', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MiPlanEstudioApp());
    await _pumpUntilFound(tester, find.text('MAT101'));

    double fontSizeOf(String key) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Text),
          ),
        )
        .style!
        .fontSize!;

    expect(fontSizeOf('code-badge-MAT101'), 11.5);
    expect(fontSizeOf('status-badge-MAT101'), 11.5);
    expect(fontSizeOf('year-badge-MAT101'), 11.5);

    await tester.tap(find.byKey(const ValueKey('prerequisite-toggle-FIS101')));
    await tester.pump();
    expect(fontSizeOf('prerequisite-FIS101-MAT101'), 10.5);
  });

  testWidgets(
    'al pulsar el título muestra el nombre completo en un aviso breve de hasta dos líneas',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const longName =
          'Introducción a la Programación y Algoritmos Avanzados para Computación';
      final storage = _FixedSubjectStorage([
        Subject(
          id: 'larga',
          code: 'LARGA101',
          name: longName,
          term: 'Año 1 · Periodo 1',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
      ]);
      await tester.pumpWidget(MiPlanEstudioApp(repository: storage));
      await _pumpUntilFound(tester, find.text('LARGA101'));

      final calloutFinder = find.byKey(
        const ValueKey('subject-name-callout-LARGA101'),
      );
      expect(calloutFinder, findsNothing);

      await tester.tap(find.byKey(const ValueKey('subject-title-LARGA101')));
      await tester.pump();

      expect(calloutFinder, findsOneWidget);
      final calloutText = tester.widget<Text>(
        find.descendant(of: calloutFinder, matching: find.byType(Text)),
      );
      expect(calloutText.data, longName);
      expect(calloutText.maxLines, 2);
      expect(calloutText.overflow, isNot(TextOverflow.ellipsis));
      expect(calloutText.style?.fontSize, lessThan(16));

      // Tocar el título no cambia el estado de la materia.
      final card = find.byKey(const ValueKey('subject-LARGA101'));
      expect(
        find.descendant(of: card, matching: find.text('Pendiente')),
        findsOneWidget,
      );

      // El aviso se descarta solo pasados unos segundos.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(calloutFinder, findsNothing);
      expect(
        find.descendant(of: card, matching: find.text('Pendiente')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'el cuadro del nombre es único y se cierra al tocar fuera o hacer scroll',
    (tester) async {
      tester.view.physicalSize = const Size(360, 500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = _FixedSubjectStorage([
        for (var index = 1; index <= 5; index++)
          Subject(
            id: 'l-$index',
            code: 'LARGA$index',
            name:
                'Materia con un nombre muy largo para mostrar en dos líneas $index',
            term: 'Año 1 · Periodo 1',
            status: SubjectStatus.pendiente,
            degreeLevel: DegreeLevel.pregrado,
          ),
      ]);
      await tester.pumpWidget(MiPlanEstudioApp(repository: storage));
      await _pumpUntilFound(tester, find.text('LARGA1'));

      final firstCallout = find.byKey(
        const ValueKey('subject-name-callout-LARGA1'),
      );
      final secondCallout = find.byKey(
        const ValueKey('subject-name-callout-LARGA2'),
      );

      await tester.tap(find.byKey(const ValueKey('subject-title-LARGA1')));
      await tester.pump();
      expect(firstCallout, findsOneWidget);

      // Al tocar otra materia se cierra el anterior y queda uno solo.
      await tester.tap(find.byKey(const ValueKey('subject-title-LARGA2')));
      await tester.pump();
      expect(firstCallout, findsNothing);
      expect(secondCallout, findsOneWidget);

      // Tocar cualquier otro lugar lo cierra inmediatamente.
      await tester.tap(find.byKey(const ValueKey('code-badge-LARGA2')));
      await tester.pump();
      expect(secondCallout, findsNothing);

      // Iniciar un scroll también lo cierra.
      await tester.tap(find.byKey(const ValueKey('subject-title-LARGA1')));
      await tester.pump();
      expect(firstCallout, findsOneWidget);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -120),
      );
      await tester.pump();
      expect(firstCallout, findsNothing);
    },
  );

  testWidgets(
    'la lista reserva un margen inferior dinámico para la barra de navegación',
    (tester) async {
      tester.view.physicalSize = const Size(393, 873);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      final scrollView = tester.widget<SingleChildScrollView>(
        find
            .descendant(
              of: find.byType(Scaffold),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      expect(scrollView.padding, const EdgeInsets.fromLTRB(12, 4, 12, 62));

      // Al llegar al final, la última tarjeta queda por encima de la barra
      // del sistema.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      final lastCardBottom = tester
          .getRect(find.byKey(const ValueKey('subject-FIS201')))
          .bottom;
      expect(lastCardBottom, lessThanOrEqualTo(873 - 34));
    },
  );

  testWidgets(
    'Tipo, Nivel, Año y Estado se combinan con AND sin contadores en los botones',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      CheckboxMenuButton option(String key) =>
          tester.widget<CheckboxMenuButton>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(CheckboxMenuButton),
            ),
          );
      Finder indicator(String key) => find.byKey(ValueKey(key));

      final typeLevelButton = find.byKey(
        const ValueKey('type-level-dropdown-button'),
      );
      await tester.tap(typeLevelButton);
      await tester.pumpAndSettle();
      expect(find.text('Obligatoria'), findsOneWidget);
      expect(find.text('Optativa'), findsOneWidget);
      expect(find.byType(Divider), findsOneWidget);
      expect(option('type-option-obligatoria').value, isTrue);
      expect(option('type-option-optativa').value, isTrue);
      await tester.tap(find.byKey(const ValueKey('type-option-optativa')));
      await tester.pumpAndSettle();
      expect(option('type-option-optativa').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('type-level-filter-active-indicator'), findsOneWidget);
      expect(
        find.descendant(
          of: typeLevelButton,
          matching: find.textContaining('1/'),
        ),
        findsNothing,
      );
      await tester.tap(typeLevelButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('type-option-optativa')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('type-level-filter-active-indicator'), findsNothing);

      // El mismo desplegable agrupa Nivel debajo de una línea gris.
      await tester.tap(typeLevelButton);
      await tester.pumpAndSettle();
      final divider = tester.widget<Divider>(find.byType(Divider));
      expect(divider.color, const Color(0xFFD8DEE6));
      final pregrado = option('level-option-pregrado');
      final licenciatura = option('level-option-licenciatura');
      expect(
        find.byKey(const ValueKey('level-option-optativas')),
        findsNothing,
      );
      expect(pregrado.value, isTrue);
      expect(licenciatura.value, isTrue);

      // Desmarcar Licenciatura deja solo las materias de Pregrado.
      await tester.tap(find.byKey(const ValueKey('level-option-licenciatura')));
      await tester.pumpAndSettle();
      expect(option('level-option-licenciatura').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('type-level-filter-active-indicator'), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-FIS101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-INF201')), findsNothing);
      expect(find.byKey(const ValueKey('subject-FIS201')), findsNothing);

      // El desplegable Estado muestra casillas con contadores según el cruce
      // actual con Tipo, Nivel y Año.
      await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
      await tester.pumpAndSettle();
      for (final key in [
        'status-option-habilitadas',
        'status-option-pendientes',
        'status-option-enCurso',
        'status-option-aprobadas',
      ]) {
        expect(option(key).value, isTrue);
      }
      expect(find.text('Habilitadas (1)'), findsOneWidget);
      expect(find.text('Pendientes (1)'), findsOneWidget);
      expect(find.text('Cursando (1)'), findsOneWidget);
      expect(find.text('Promocionadas (2)'), findsOneWidget);

      // Dejar solo Pendientes marcada interseca con el filtro elegido.
      for (final key in [
        'status-option-habilitadas',
        'status-option-enCurso',
        'status-option-aprobadas',
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      expect(option('status-option-pendientes').value, isTrue);
      expect(option('status-option-habilitadas').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      final statusButton = find.byKey(const ValueKey('status-dropdown-button'));
      expect(indicator('status-filter-active-indicator'), findsOneWidget);
      expect(
        find.descendant(of: statusButton, matching: find.text('Estado')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: statusButton, matching: find.textContaining('/')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('subject-FIS101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsNothing);

      // Sin ninguna casilla marcada no se muestra ninguna materia y el botón
      // mantiene solo su título con el indicador activo.
      await tester.tap(statusButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-pendientes')));
      await tester.pumpAndSettle();
      expect(option('status-option-pendientes').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('status-filter-active-indicator'), findsOneWidget);
      expect(find.text('No hay materias para este filtro.'), findsOneWidget);

      // Al marcar todas las casillas desaparece el indicador activo.
      await tester.tap(statusButton);
      await tester.pumpAndSettle();
      for (final key in [
        'status-option-habilitadas',
        'status-option-pendientes',
        'status-option-enCurso',
        'status-option-aprobadas',
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('status-filter-active-indicator'), findsNothing);
      expect(
        find.descendant(of: statusButton, matching: find.textContaining('/')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);

      // El desplegable unificado Año y Periodo muestra combinaciones y
      // también interseca con Nivel y Estado.
      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('1º Año - 1º Cuatrimestre'), findsOneWidget);
      expect(find.text('1º Año - 2º Cuatrimestre'), findsOneWidget);
      expect(option('year-period-option-1-1').value, isTrue);
      expect(option('year-period-option-1-2').value, isTrue);
      await tester.tap(find.byKey(const ValueKey('year-period-option-1-1')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('year-period-filter-active-indicator'), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-MAT102')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsNothing);
      expect(find.byKey(const ValueKey('subject-FIS101')), findsNothing);
      await tester.tap(statusButton);
      await tester.pumpAndSettle();
      expect(find.text('Habilitadas (0)'), findsOneWidget);
      expect(find.text('Pendientes (0)'), findsOneWidget);
      expect(find.text('Cursando (1)'), findsOneWidget);
      expect(find.text('Promocionadas (0)'), findsOneWidget);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-period-option-1-1')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(indicator('year-period-filter-active-indicator'), findsNothing);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);
    },
  );

  testWidgets(
    'el filtro combinado Año y Periodo muestra opciones y combina con AND',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      CheckboxMenuButton option(String key) =>
          tester.widget<CheckboxMenuButton>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(CheckboxMenuButton),
            ),
          );

      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('1º Año - 1º Cuatrimestre'), findsOneWidget);
      expect(find.text('1º Año - 2º Cuatrimestre'), findsOneWidget);
      expect(option('year-period-option-1-1').value, isTrue);
      expect(option('year-period-option-1-2').value, isTrue);

      // Al excluir 1º Año - 1º Cuatrimestre quedan solo las materias del
      // segundo cuatrimestre.
      await tester.tap(find.byKey(const ValueKey('year-period-option-1-1')));
      await tester.pumpAndSettle();
      expect(option('year-period-option-1-1').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('year-period-filter-active-indicator')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('subject-MAT101')), findsNothing);
      expect(find.byKey(const ValueKey('subject-FIS101')), findsNothing);
      expect(find.byKey(const ValueKey('subject-MAT102')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-FIS201')), findsOneWidget);

      // Combinado con Estado sigue usando intersección: al dejar solo
      // Cursando/Promocionadas se ocultan las pendientes.
      await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-pendientes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-habilitadas')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-MAT102')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-INF201')), findsNothing);
      expect(find.byKey(const ValueKey('subject-FIS201')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-pendientes')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-habilitadas')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();

      // Al excluir también 1º Año - 2º Cuatrimestre no queda ninguna materia.
      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-period-option-1-2')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.text('No hay materias para este filtro.'), findsOneWidget);
    },
  );

  testWidgets(
    'Año y Periodo combinados muestran Sin año/periodo y respetan AND con optativas',
    (tester) async {
      final storage = _FixedSubjectStorage([
        Subject(
          id: 'obl',
          code: 'OBL101',
          name: 'Obligatoria I',
          term: 'Año 1 · Periodo 1',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.pregrado,
        ),
        Subject(
          id: 'opt1',
          code: 'OPT101',
          name: 'Optativa sin datos',
          term: '',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.optativas,
        ),
        Subject(
          id: 'opt2',
          code: 'OPT201',
          name: 'Optativa con datos',
          term: 'Año 2 · Periodo 2',
          status: SubjectStatus.pendiente,
          degreeLevel: DegreeLevel.optativas,
        ),
      ]);
      await tester.pumpWidget(MiPlanEstudioApp(repository: storage));
      await _pumpUntilFound(tester, find.text('OBL101'));

      CheckboxMenuButton option(String key) =>
          tester.widget<CheckboxMenuButton>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(CheckboxMenuButton),
            ),
          );

      // Las optativas sin Año, Periodo ni Nivel fijo están visibles por defecto.
      expect(find.byKey(const ValueKey('subject-OBL101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-OPT101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-OPT201')), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('type-level-dropdown-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Obligatoria'), findsOneWidget);
      expect(find.text('Optativa'), findsOneWidget);
      expect(option('type-option-obligatoria').value, isTrue);
      expect(option('type-option-optativa').value, isTrue);
      await tester.tap(find.byKey(const ValueKey('type-option-obligatoria')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-OBL101')), findsNothing);
      expect(find.byKey(const ValueKey('subject-OPT101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-OPT201')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('type-level-filter-active-indicator')),
        findsOneWidget,
      );

      // Restaurar Tipo y acotar Año y Periodo: la optativa sin año/periodo
      // sigue visible porque su casilla continúa marcada.
      await tester.tap(
        find.byKey(const ValueKey('type-level-dropdown-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('type-option-obligatoria')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('1º Año - 1º Cuatrimestre'), findsOneWidget);
      expect(find.text('2º Año - 2º Cuatrimestre'), findsOneWidget);
      expect(find.text('Sin año/periodo'), findsOneWidget);
      expect(option('year-period-option-1-1').value, isTrue);
      expect(option('year-period-option-2-2').value, isTrue);
      expect(option('year-period-option-sin-ano-periodo').value, isTrue);
      await tester.tap(find.byKey(const ValueKey('year-period-option-2-2')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-OPT201')), findsNothing);
      expect(find.byKey(const ValueKey('subject-OPT101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-OBL101')), findsOneWidget);

      // Al reemplazar la exclusión de 2º Año - 2º Cuatrimestre por la de
      // Sin año/periodo se oculta la optativa sin datos.
      await tester.tap(
        find.byKey(const ValueKey('year-period-dropdown-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-period-option-2-2')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('year-period-option-sin-ano-periodo')),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-OPT201')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-OPT101')), findsNothing);
      expect(find.byKey(const ValueKey('subject-OBL101')), findsOneWidget);
    },
  );

  testWidgets(
    'con un plan grande el tablero construye solo las tarjetas visibles',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = _FixedSubjectStorage([
        for (var index = 1; index <= 30; index++)
          Subject(
            id: 'materia-$index',
            code: 'MAT${index.toString().padLeft(3, '0')}',
            name: 'Materia $index',
            term: 'Año 1 · Periodo 1',
            status: SubjectStatus.pendiente,
            degreeLevel: DegreeLevel.pregrado,
          ),
      ]);
      await tester.pumpWidget(MiPlanEstudioApp(repository: storage));
      await _pumpUntilFound(tester, find.text('Materia 1'));

      final builtCards = find.byType(SubjectCard).evaluate().length;
      expect(builtCards, greaterThan(0));
      expect(builtCards, lessThan(30));
      expect(find.byKey(const ValueKey('subject-MAT030')), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('subject-MAT030')),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('subject-MAT030')), findsOneWidget);
    },
  );

  test('formatea el chip de año como ordinal compacto sin periodo', () {
    Subject subjectWithTerm(String term) => Subject(
      id: 'id-$term',
      code: 'TST101',
      name: 'Materia de prueba',
      term: term,
      status: SubjectStatus.pendiente,
      degreeLevel: DegreeLevel.pregrado,
    );

    expect(
      formatSubjectYearChip(subjectWithTerm('Año 1 · Periodo 2')),
      '1º Año',
    );
    expect(
      formatSubjectYearChip(subjectWithTerm('Año 2 · Periodo 1')),
      '2º Año',
    );
    expect(
      formatSubjectYearChip(subjectWithTerm('Año 3 · Periodo 1')),
      '3º Año',
    );
    expect(
      formatSubjectYearChip(subjectWithTerm('Año 4 · Periodo 1')),
      '4º Año',
    );
    expect(
      formatSubjectYearChip(subjectWithTerm('Año 5 · Periodo 2')),
      '5º Año',
    );
    expect(
      formatSubjectYearChip(subjectWithTerm('Año 6 · Periodo 1')),
      '6º Año',
    );
    expect(formatSubjectYearChip(subjectWithTerm('')), 'SIN AÑO');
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

class _FixedSubjectStorage implements SubjectRepository {
  _FixedSubjectStorage(this.subjects);

  final List<Subject> subjects;

  @override
  Future<List<Subject>?> read() async => subjects;

  @override
  Future<void> write(List<Subject> subjects) async {}
}
