import 'package:material_ui/material_ui.dart';
import 'package:miplanestudio/providers/subject_provider.dart';
import 'package:miplanestudio/screens/home_screen.dart';
import 'package:miplanestudio/services/plan_settings_storage.dart';
import 'package:miplanestudio/services/subject_storage.dart';
import 'package:miplanestudio/widgets/subject_name_callout.dart';
import 'package:provider/provider.dart';

const appFontFamily = 'Atkinson Hyperlegible';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiPlanEstudioApp());
}

class MiPlanEstudioApp extends StatelessWidget {
  const MiPlanEstudioApp({super.key, this.repository, this.settingsRepository});

  final SubjectRepository? repository;
  final PlanSettingsRepository? settingsRepository;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SubjectProvider(
        repository ?? SubjectStorage(),
        settings: settingsRepository ?? PlanSettingsStorage(),
      )..load(),
      child: MaterialApp(
        title: 'Mi Plan de Estudio',
        theme: buildAppTheme(),
        builder: (context, child) =>
            SubjectNameCalloutHost(child: child ?? const SizedBox.shrink()),
        home: const HomeScreen(),
      ),
    );
  }
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0B3A82),
    brightness: Brightness.light,
    contrastLevel: 1,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: appFontFamily,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFFF4F6F8),
    textTheme: base.textTheme
        .apply(
          bodyColor: const Color(0xFF101418),
          displayColor: const Color(0xFF101418),
        )
        .copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w400,
            height: 1.25,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w400,
            height: 1.3,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w400,
            height: 1.45,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.45,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onPrimary,
        fontFamily: appFontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outline, width: 1.4),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF101418),
      contentTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 16,
        height: 1.4,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: TextStyle(
        color: Color(0xFF101418),
        fontWeight: FontWeight.w400,
        fontSize: 16,
      ),
      hintStyle: TextStyle(color: Color(0xFF243246)),
      border: OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF101418), width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
  );
}
