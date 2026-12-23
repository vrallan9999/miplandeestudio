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
      expect(
        find.byKey(const ValueKey('level-dropdown-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('year-dropdown-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('status-dropdown-button')),
        findsOneWidget,
      );
      expect(find.text('Nivel'), findsOneWidget);
      expect(find.text('Año'), findsOneWidget);
      expect(find.text('Estado'), findsOneWidget);
      expect(find.text('Todos'), findsNWidgets(3));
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
        matching: find.text('Cursando'),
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

    await tester.tap(find.byKey(const ValueKey('status-dropdown-button')));
    await tester.pumpAndSettle();
    expect(find.text('Habilitadas (2)'), findsOneWidget);
    await tester.tapAt(const Offset(5, 580));
    await tester.pumpAndSettle();

    final fisica = find.byKey(const ValueKey('cycle-FIS101'));
    await tester.ensureVisible(fisica);
    await tester.pump();
    await tester.tap(fisica);
    await tester.pump();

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
      final levelBadge = decorationOf(
        find.byKey(const ValueKey('level-badge-MAT101')),
      );
      final termBadge = decorationOf(
        find.byKey(const ValueKey('term-badge-MAT101')),
      );
      final statusBadge = decorationOf(
        find.byKey(const ValueKey('status-badge-MAT101')),
      );

      // Código, nivel y cuatrimestre comparten el chip neutro.
      expect(codeBadge.color, levelBadge.color);
      expect(codeBadge.color, termBadge.color);
      expect(
        (codeBadge.border! as Border).top.color,
        (levelBadge.border! as Border).top.color,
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

      // Las correlativas se despliegan directamente desde el candado, sin
      // marco ni fondo que las rodee.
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

      // Los chips de correlativas se diferencian por ícono y contraste
      // discreto, sin rojo.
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

      // Las correlativas están ocultas hasta pulsar el candado.
      final aprobada = find.byKey(const ValueKey('prerequisite-FIS101-MAT101'));
      expect(aprobada, findsNothing);

      Icon lockIcon(String code) => tester.widget<Icon>(
        find.descendant(
          of: find.byKey(ValueKey('prerequisite-toggle-$code')),
          matching: find.byType(Icon),
        ),
      );

      // FIS101 tiene su correlativa MAT101 promocionada: candado abierto verde.
      expect(lockIcon('FIS101').icon, Icons.lock_open);
      expect(lockIcon('FIS101').color, const Color(0xFF085C32));
      // MAT102 también tiene todas sus correlativas promocionadas.
      expect(lockIcon('MAT102').icon, Icons.lock_open);
      expect(lockIcon('MAT102').color, const Color(0xFF085C32));
      // FIS201 tiene correlativas sin promocionar: candado cerrado rojo.
      expect(lockIcon('FIS201').icon, Icons.lock_outline);
      expect(lockIcon('FIS201').color, const Color(0xFF8E1212));
      final fis101LockBefore = (
        icon: lockIcon('FIS101').icon,
        color: lockIcon('FIS101').color,
      );
      final fis201LockBefore = (
        icon: lockIcon('FIS201').icon,
        color: lockIcon('FIS201').color,
      );

      // Desplegar FIS101, MAT102 y FIS201 desde sus candados.
      for (final code in ['FIS101', 'MAT102', 'FIS201']) {
        final toggle = find.byKey(ValueKey('prerequisite-toggle-$code'));
        await tester.ensureVisible(toggle);
        await tester.pump();
        await tester.tap(toggle);
        await tester.pump();
      }

      // Expandir u ocultar no cambia el ícono ni el color del candado: solo
      // depende del estado real de las correlativas.
      expect(lockIcon('FIS101').icon, fis101LockBefore.icon);
      expect(lockIcon('FIS101').color, fis101LockBefore.color);
      expect(lockIcon('FIS201').icon, fis201LockBefore.icon);
      expect(lockIcon('FIS201').color, fis201LockBefore.color);
      expect(lockIcon('MAT102').icon, Icons.lock_open);
      expect(lockIcon('MAT102').color, const Color(0xFF085C32));

      // Pulsar el candado no debe cambiar el estado de la materia.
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
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsNothing,
      );

      // FIS101 está pendiente y su correlativa MAT101 está aprobada.
      expect(aprobada, findsOneWidget);
      expect(
        find.descendant(
          of: aprobada,
          matching: find.byIcon(Icons.check_circle_outline),
        ),
        findsOneWidget,
      );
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
          find.descendant(of: chip, matching: find.byIcon(Icons.lock_outline)),
          findsOneWidget,
        );
      }

      // Al cambiar el estado, los chips y el candado se actualizan en tiempo
      // real.
      final cycleMat101 = find.byKey(const ValueKey('cycle-MAT101'));
      await tester.ensureVisible(cycleMat101);
      await tester.pump();
      await tester.tap(cycleMat101);
      await tester.pump();

      expect(lockIcon('FIS101').color, const Color(0xFF8E1212));
      expect(lockIcon('FIS101').icon, Icons.lock_outline);
      expect(lockIcon('MAT102').color, const Color(0xFF8E1212));
      expect(lockIcon('MAT102').icon, Icons.lock_outline);
      expect(
        find.descendant(
          of: aprobada,
          matching: find.byIcon(Icons.check_circle_outline),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: aprobada,
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsOneWidget,
      );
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
    'las tarjetas colapsadas tienen altura uniforme y el candado es circular',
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
      expect(toggle.style?.shape?.resolve({}), isA<CircleBorder>());
      expect(
        toggle.constraints,
        const BoxConstraints.tightFor(width: 48, height: 48),
      );

      // El candado queda centrado verticalmente respecto del bloque de las
      // dos filas superiores (chips + título).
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
        find.ancestor(
          of: find.byKey(const ValueKey('status-dropdown-button')),
          matching: find.byType(Wrap),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('level-dropdown-button')));
      await tester.pumpAndSettle();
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
        findsOneWidget,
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
  testWidgets(
    'Nivel, Año y Estado se combinan con AND y los contadores siguen el cruce',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MiPlanEstudioApp());
      await _pumpUntilFound(tester, find.text('MAT101'));

      await tester.tap(find.byKey(const ValueKey('level-dropdown-button')));
      await tester.pumpAndSettle();

      CheckboxMenuButton option(String key) =>
          tester.widget<CheckboxMenuButton>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(CheckboxMenuButton),
            ),
          );
      final pregrado = option('level-option-pregrado');
      final licenciatura = option('level-option-licenciatura');
      final optativas = option('level-option-optativas');
      expect(pregrado.value, isTrue);
      expect(licenciatura.value, isTrue);
      expect(optativas.value, isTrue);

      // Desmarcar Licenciatura deja solo las materias de Pregrado.
      await tester.tap(find.byKey(const ValueKey('level-option-licenciatura')));
      await tester.pumpAndSettle();
      expect(option('level-option-licenciatura').value, isFalse);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-FIS101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-INF201')), findsNothing);
      expect(find.byKey(const ValueKey('subject-FIS201')), findsNothing);
      final levelButton = find.byKey(const ValueKey('level-dropdown-button'));
      expect(
        find.descendant(of: levelButton, matching: find.text('Todos')),
        findsNothing,
      );

      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();

      // El desplegable Estado muestra casillas con contadores según el cruce
      // actual con Nivel y Año.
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

      // Dejar solo Pendientes marcada interseca con el Nivel elegido y el
      // resumen refleja la selección parcial.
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
      expect(
        find.descendant(of: statusButton, matching: find.text('1/4')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('subject-FIS101')), findsOneWidget);
      expect(find.byKey(const ValueKey('subject-MAT101')), findsNothing);

      // Sin ninguna casilla marcada no se muestra ninguna materia.
      await tester.tap(statusButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('status-option-pendientes')));
      await tester.pumpAndSettle();
      expect(option('status-option-pendientes').value, isFalse);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: statusButton, matching: find.text('0/4')),
        findsOneWidget,
      );
      expect(find.text('No hay materias para este filtro.'), findsOneWidget);

      // Al marcar todas las casillas el resumen indica "Todos".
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
      expect(
        find.descendant(of: statusButton, matching: find.text('Todos')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);

      // El desplegable Año muestra el año presente y también interseca.
      await tester.tap(find.byKey(const ValueKey('year-dropdown-button')));
      await tester.pumpAndSettle();
      expect(find.text('1º Año'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('year-option-1')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();
      expect(find.text('No hay materias para este filtro.'), findsOneWidget);
      await tester.tap(statusButton);
      await tester.pumpAndSettle();
      expect(find.text('Habilitadas (0)'), findsOneWidget);
      expect(find.text('Pendientes (0)'), findsOneWidget);
      expect(find.text('Cursando (0)'), findsOneWidget);
      expect(find.text('Promocionadas (0)'), findsOneWidget);
      await tester.tapAt(const Offset(780, 580));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('year-dropdown-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('year-option-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('subject-MAT101')), findsOneWidget);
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
