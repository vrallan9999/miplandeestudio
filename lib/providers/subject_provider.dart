import 'package:flutter/foundation.dart';
import 'package:miplanestudio/models/prerequisite_rules.dart';
import 'package:miplanestudio/models/subject.dart';
import 'package:miplanestudio/models/subject_filter.dart';
import 'package:miplanestudio/services/plan_settings_storage.dart';
import 'package:miplanestudio/services/subject_storage.dart';

class SubjectDraft {
  const SubjectDraft({
    required this.code,
    required this.name,
    required this.term,
    required this.status,
    required this.degreeLevel,
  });

  final String code;
  final String name;
  final String term;
  final SubjectStatus status;
  final DegreeLevel degreeLevel;
}

enum SubjectImportMode { replace, append }

class SubjectImportReport {
  const SubjectImportReport({
    required this.imported,
    required this.skippedDuplicates,
    required this.skippedInvalid,
    required this.reverted,
  });

  final int imported;
  final int skippedDuplicates;
  final List<String> skippedInvalid;
  final List<String> reverted;

  bool get hasWarnings =>
      skippedDuplicates > 0 || skippedInvalid.isNotEmpty || reverted.isNotEmpty;
}

class SubjectProvider extends ChangeNotifier {
  SubjectProvider(this._repository, {PlanSettingsRepository? settings})
    // ignore: prefer_initializing_formals
    : _settings = settings;

  static final RegExp codePattern = RegExp(r'^[A-Z0-9][A-Z0-9_-]{1,15}$');

  static const String defaultCareerName = 'Mi Plan de Estudio';

  final SubjectRepository _repository;
  final PlanSettingsRepository? _settings;

  static final List<SubjectType> _availableTypes = List.unmodifiable(
    SubjectType.values,
  );

  List<Subject> _subjects = [];
  String _careerName = '';
  final Set<SubjectType> _excludedTypes = {};
  final Set<DegreeLevel> _excludedLevels = {};
  final Set<String> _excludedYearPeriods = {};
  final Set<SubjectFilter> _excludedStatusFilters = {};
  bool editMode = false;
  bool loaded = false;
  String? loadError;
  String? saveError;
  Future<void> _saveChain = Future<void>.value();

  SubjectIndex? _cachedCatalogIndex;
  PrerequisiteGraph? _cachedPrerequisiteGraph;
  Map<String, int>? _cachedIndexById;
  List<SubjectYearPeriod>? _cachedYearPeriods;
  final Map<Subject, SubjectYearPeriod> _yearPeriodCache = {};
  List<Subject>? _cachedBaseSubjects;
  List<Subject>? _cachedVisibleSubjects;
  Map<SubjectFilter, int>? _cachedFilterCounts;
  int _filterRevision = 0;
  int _filterSelectionRevision = 0;

  List<Subject> get subjects => List.unmodifiable(_subjects);

  /// Cambia solo cuando la barra de filtros debe refrescar opciones,
  /// selecciones o contadores.
  int get filterRevision => _filterRevision;

  /// Cambia cuando se modifican filtros, selecciones u opciones del catálogo,
  /// pero no cuando solo cambia el estado de una materia. Permite que el
  /// desplegable de Estado se actualice sin reconstruir los demás filtros.
  int get filterSelectionRevision => _filterSelectionRevision;

  /// Índice por código reutilizado por las vistas para evaluar correlativas
  /// sin recorrer el catálogo completo.
  SubjectIndex get catalogIndex =>
      _cachedCatalogIndex ??= SubjectIndex(_subjects);

  PrerequisiteGraph get _prerequisiteGraph =>
      _cachedPrerequisiteGraph ??= PrerequisiteGraph(_subjects);

  void _invalidateFilterCaches({bool statusOnly = false}) {
    _cachedBaseSubjects = null;
    _cachedVisibleSubjects = null;
    _cachedFilterCounts = null;
    _filterRevision++;
    if (!statusOnly) {
      _filterSelectionRevision++;
    }
  }

  void _invalidateSubjectCaches() {
    _cachedCatalogIndex = null;
    _cachedPrerequisiteGraph = null;
    _cachedIndexById = null;
    _cachedYearPeriods = null;
    _yearPeriodCache.clear();
    _invalidateFilterCaches();
  }

  /// Un cambio de estado no altera códigos, correlativas, años ni niveles:
  /// conservamos esos mapas y solo refrescamos lo que depende del estado.
  void _invalidateStatusCaches() {
    _cachedCatalogIndex = null;
    _invalidateFilterCaches(statusOnly: true);
  }

  Map<String, int> _buildIndexById() {
    final indexById = <String, int>{};
    for (var index = 0; index < _subjects.length; index++) {
      indexById.putIfAbsent(_subjects[index].id, () => index);
    }
    return _cachedIndexById = indexById;
  }

  String get careerName =>
      _careerName.trim().isEmpty ? defaultCareerName : _careerName.trim();

  /// Tipos disponibles para filtrar. Siempre se ofrecen ambos para poder
  /// acotar el plan aunque todavía no existan materias de ese tipo.
  List<SubjectType> get availableTypes => _availableTypes;

  bool isTypeSelected(SubjectType type) => !_excludedTypes.contains(type);

  Set<SubjectType> get selectedTypes =>
      availableTypes.where(isTypeSelected).toSet();

  bool get allTypesSelected => availableTypes.every(isTypeSelected);

  /// Niveles fijos disponibles para filtrar. Las optativas no tienen nivel
  /// fijo, por eso no se incluyen como opción de Nivel.
  List<DegreeLevel> get availableLevels => const [
    DegreeLevel.pregrado,
    DegreeLevel.licenciatura,
  ];

  bool isLevelSelected(DegreeLevel level) => !_excludedLevels.contains(level);

  Set<DegreeLevel> get selectedLevels =>
      availableLevels.where(isLevelSelected).toSet();

  bool get allLevelsSelected => availableLevels.every(isLevelSelected);

  SubjectYearPeriod _yearPeriodOf(Subject subject) =>
      _yearPeriodCache[subject] ??= SubjectYearPeriod(
        year: subjectYearKey(subject),
        period: subjectPeriodKey(subject),
      );

  /// Combinaciones de Año y Periodo presentes en el plan, ordenadas
  /// cronológicamente y con "Sin año/periodo" al final.
  List<SubjectYearPeriod> get availableYearPeriods {
    final cached = _cachedYearPeriods;
    if (cached != null) {
      return cached;
    }
    final options = <SubjectYearPeriod>[];
    final seen = <String>{};
    for (final subject in _subjects) {
      final option = _yearPeriodOf(subject);
      if (seen.add(option.key)) {
        options.add(option);
      }
    }
    options.sort((a, b) {
      final byYear = compareSubjectYears(a.year, b.year);
      if (byYear != 0) {
        return byYear;
      }
      return compareSubjectPeriods(a.period, b.period);
    });
    return _cachedYearPeriods = List.unmodifiable(options);
  }

  bool isYearPeriodSelected(SubjectYearPeriod option) =>
      !_excludedYearPeriods.contains(option.key);

  Set<SubjectYearPeriod> get selectedYearPeriods =>
      availableYearPeriods.where(isYearPeriodSelected).toSet();

  bool get allYearPeriodsSelected =>
      availableYearPeriods.every(isYearPeriodSelected);

  bool isStatusFilterSelected(SubjectFilter filter) =>
      !_excludedStatusFilters.contains(filter);

  Set<SubjectFilter> get selectedStatusFilters =>
      statusFilterOptions.where(isStatusFilterSelected).toSet();

  bool get allStatusFiltersSelected =>
      statusFilterOptions.every(isStatusFilterSelected);

  bool _matchesType(Subject subject) {
    if (allTypesSelected) {
      return true;
    }
    return isTypeSelected(subject.type);
  }

  bool _matchesLevel(Subject subject) {
    // Si Nivel no está restringido, las optativas sin nivel fijo deben seguir
    // visibles. Al acotar Nivel, la intersección AND se aplica normalmente.
    if (allLevelsSelected) {
      return true;
    }
    final level = subjectLevelKey(subject);
    return level != null && isLevelSelected(level);
  }

  bool _matchesYearPeriod(Subject subject) {
    if (allYearPeriodsSelected) {
      return true;
    }
    return isYearPeriodSelected(_yearPeriodOf(subject));
  }

  bool _matchesTypeLevelYearPeriod(Subject subject) =>
      _matchesType(subject) &&
      _matchesLevel(subject) &&
      _matchesYearPeriod(subject);

  bool _matchesStatusFilters(Subject subject) {
    if (allStatusFiltersSelected) {
      return true;
    }
    final index = catalogIndex;
    return statusFilterOptions.any(
      (filter) =>
          isStatusFilterSelected(filter) &&
          filter.matches(subject, _subjects, index: index),
    );
  }

  bool _matchesActiveFilters(Subject subject) =>
      _matchesTypeLevelYearPeriod(subject) && _matchesStatusFilters(subject);

  List<Subject> get _typeLevelYearPeriodSubjects => _cachedBaseSubjects ??=
      List.unmodifiable(_subjects.where(_matchesTypeLevelYearPeriod).toList());

  List<Subject> get visibleSubjects {
    final cached = _cachedVisibleSubjects;
    if (cached != null) {
      return cached;
    }
    final visible = _subjects.where(_matchesActiveFilters).toList();
    return _cachedVisibleSubjects = List.unmodifiable(
      sortSubjectsByTerm(visible),
    );
  }

  Map<SubjectFilter, int> _computeFilterCounts() {
    final base = _typeLevelYearPeriodSubjects;
    final index = catalogIndex;
    var habilitadas = 0;
    var pendientes = 0;
    var enCurso = 0;
    var aprobadas = 0;
    for (final subject in base) {
      switch (subject.status) {
        case SubjectStatus.pendiente:
          pendientes++;
          if (evaluateEnrollment(subject, _subjects, index: index).enabled) {
            habilitadas++;
          }
          break;
        case SubjectStatus.enCurso:
          enCurso++;
          break;
        case SubjectStatus.aprobado:
          aprobadas++;
          break;
      }
    }
    return _cachedFilterCounts = {
      SubjectFilter.todas: base.length,
      SubjectFilter.habilitadas: habilitadas,
      SubjectFilter.pendientes: pendientes,
      SubjectFilter.enCurso: enCurso,
      SubjectFilter.aprobadas: aprobadas,
    };
  }

  /// Cuenta las materias que cumplen el cruce actual de Tipo + Nivel + Año +
  /// Periodo y el estado indicado.
  int countFor(SubjectFilter value) {
    final counts = _cachedFilterCounts ?? _computeFilterCounts();
    return counts[value] ?? 0;
  }

  Future<void> flush() => _saveChain;

  Future<String> _readCareerName(PlanSettingsRepository? settings) async {
    if (settings == null) {
      return '';
    }
    try {
      return (await settings.readCareerName())?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<({List<Subject>? stored, Object? error})> _readStoredSubjects() async {
    try {
      return (stored: await _repository.read(), error: null);
    } catch (error) {
      return (stored: null, error: error);
    }
  }

  Future<void> load() async {
    // Leemos nombre de carrera y materias en paralelo para no encadenar dos
    // accesos al almacenamiento en el arranque.
    final careerNameFuture = _readCareerName(_settings);
    final storedSubjectsFuture = _readStoredSubjects();

    _careerName = await careerNameFuture;
    final result = await storedSubjectsFuture;
    if (result.error != null) {
      loadError = 'No se pudieron leer las materias guardadas. Se cargó el plan de ejemplo.';
      _subjects = createSeedSubjects();
      _persist();
    } else {
      final stored = result.stored;
      if (stored == null) {
        _subjects = createSeedSubjects();
        _persist();
      } else {
        _subjects = stored;
        final reverted = _enforceConsistency();
        if (reverted.isNotEmpty) {
          _persist();
        }
      }
      loadError = null;
    }
    _invalidateSubjectCaches();
    loaded = true;
    notifyListeners();
  }

  void setEditMode(bool value) {
    if (editMode == value) {
      return;
    }
    editMode = value;
    notifyListeners();
  }

  void setCareerName(String value) {
    final normalized = value.trim();
    if (_careerName == normalized) {
      return;
    }
    _careerName = normalized;
    notifyListeners();
    final settings = _settings;
    if (settings == null) {
      return;
    }
    _saveChain = _saveChain.then((_) async {
      try {
        await settings.writeCareerName(normalized);
        if (saveError != null) {
          saveError = null;
          notifyListeners();
        }
      } catch (_) {
        saveError = 'No se pudieron guardar los cambios en el dispositivo.';
        notifyListeners();
      }
    });
  }

  void toggleType(SubjectType type) {
    if (!_excludedTypes.remove(type)) {
      _excludedTypes.add(type);
    }
    _invalidateFilterCaches();
    notifyListeners();
  }

  void toggleLevel(DegreeLevel level) {
    if (level == DegreeLevel.optativas) {
      return;
    }
    if (!_excludedLevels.remove(level)) {
      _excludedLevels.add(level);
    }
    _invalidateFilterCaches();
    notifyListeners();
  }

  void toggleYearPeriod(SubjectYearPeriod option) {
    if (!_excludedYearPeriods.remove(option.key)) {
      _excludedYearPeriods.add(option.key);
    }
    _invalidateFilterCaches();
    notifyListeners();
  }

  void toggleStatusFilter(SubjectFilter value) {
    if (value == SubjectFilter.todas) {
      return;
    }
    if (!_excludedStatusFilters.remove(value)) {
      _excludedStatusFilters.add(value);
    }
    _invalidateFilterCaches();
    notifyListeners();
  }

  EnrollmentEvaluation evaluate(Subject subject) =>
      evaluateEnrollment(subject, _subjects, index: catalogIndex);

  String? cycleStatus(String id) {
    final index = _indexOf(id);
    if (index < 0) {
      return 'No se encontró la materia.';
    }
    return setStatus(id, _subjects[index].status.next);
  }

  String? setStatus(String id, SubjectStatus status) {
    final index = _indexOf(id);
    if (index < 0) {
      return 'No se encontró la materia.';
    }
    final current = _subjects[index];
    if (current.status == status) {
      return null;
    }
    final blocked = _statusBlocked(current, status);
    if (blocked != null) {
      return blocked;
    }
    _subjects[index] = current.copyWith(status: status);
    final reverted = _enforceConsistency();
    _invalidateStatusCaches();
    _persist();
    notifyListeners();
    if (reverted.isEmpty) {
      return null;
    }
    return 'Estado actualizado. Volvieron a Pendiente: ${reverted.join(', ')}.';
  }

  String? addSubject(SubjectDraft draft) {
    final prepared = _prepareDraft(draft);
    if (prepared.error != null) {
      return prepared.error;
    }
    final subject = Subject(
      id: 'subject-${DateTime.now().microsecondsSinceEpoch}',
      code: prepared.code!,
      name: prepared.name!,
      term: prepared.term!,
      status: SubjectStatus.pendiente,
      degreeLevel: prepared.degreeLevel!,
    );
    if (draft.status != SubjectStatus.pendiente) {
      final blocked = _statusBlocked(subject, draft.status);
      if (blocked != null) {
        return blocked;
      }
    }
    _subjects = [..._subjects, subject.copyWith(status: draft.status)];
    _enforceConsistency();
    _invalidateSubjectCaches();
    _persist();
    notifyListeners();
    if (!_matchesActiveFilters(_subjects.last)) {
      return 'Materia agregada. Cambiá el filtro para verla.';
    }
    return null;
  }

  String? updateSubject(String id, SubjectDraft draft) {
    final index = _indexOf(id);
    if (index < 0) {
      return 'No se encontró la materia.';
    }
    final current = _subjects[index];
    final prepared = _prepareDraft(draft, ignoreId: id);
    if (prepared.error != null) {
      return prepared.error;
    }
    final updated = current.copyWith(
      code: prepared.code,
      name: prepared.name,
      term: prepared.term,
      status: draft.status,
      degreeLevel: prepared.degreeLevel,
    );
    final blocked = _statusBlocked(updated, draft.status);
    if (blocked != null) {
      return blocked;
    }
    _subjects[index] = updated;
    if (current.code != updated.code) {
      _replaceCode(current.code, updated.code);
    }
    final reverted = _enforceConsistency();
    _invalidateSubjectCaches();
    _persist();
    notifyListeners();
    if (reverted.isEmpty) {
      return null;
    }
    return 'Cambios guardados. Volvieron a Pendiente: ${reverted.join(', ')}.';
  }

  String? updatePrerequisites(String id, List<String> codes) {
    final index = _indexOf(id);
    if (index < 0) {
      return 'No se encontró la materia.';
    }
    final current = _subjects[index];
    final normalized = <String>[];
    final seen = <String>{};
    final catalog = catalogIndex;
    for (final code in codes) {
      final value = code.trim().toUpperCase();
      if (value.isEmpty || !seen.add(value)) {
        continue;
      }
      if (catalog.findByCode(value) == null || value == current.code) {
        return 'Elegí correlativas de la lista de materias existentes.';
      }
      normalized.add(value);
    }
    if (_prerequisiteGraph.createsCycle(
      code: current.code,
      prerequisites: normalized,
    )) {
      return 'Esas correlativas forman un ciclo. Elegí otra combinación.';
    }
    _subjects[index] = current.copyWith(prerequisites: normalized);
    final reverted = _enforceConsistency();
    _invalidateSubjectCaches();
    _persist();
    notifyListeners();
    if (reverted.isEmpty) {
      return null;
    }
    return 'Correlativas actualizadas. Volvieron a Pendiente: ${reverted.join(', ')}.';
  }

  SubjectImportReport importSubjects(
    List<Subject> incoming, {
    SubjectImportMode mode = SubjectImportMode.append,
  }) {
    final base = mode == SubjectImportMode.replace
        ? <Subject>[]
        : [..._subjects];
    final initialBaseLength = base.length;
    final indexByCode = <String, int>{
      for (var index = 0; index < base.length; index++) base[index].code: index,
    };
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final skippedInvalid = <String>[];
    final skippedPrerequisites = <String>{};
    var added = 0;
    var skippedDuplicates = 0;
    var nextId = 0;

    for (final raw in incoming) {
      final code = raw.code.trim().toUpperCase();
      final name = raw.name.trim();
      final term = raw.term.trim();
      if (!codePattern.hasMatch(code)) {
        skippedInvalid.add('Código inválido: "${raw.code}".');
        continue;
      }
      if (name.isEmpty) {
        skippedInvalid.add('$code: el nombre está vacío.');
        continue;
      }

      final normalizedPrerequisites = <String>[];
      final seenPrerequisites = <String>{};
      for (final prerequisite in raw.prerequisites) {
        final value = prerequisite.trim().toUpperCase();
        if (value.isEmpty || !seenPrerequisites.add(value)) {
          continue;
        }
        if (!codePattern.hasMatch(value)) {
          skippedPrerequisites.add('$code: correlativa inválida "$value".');
          continue;
        }
        normalizedPrerequisites.add(value);
      }

      final existingIndex = indexByCode[code];
      if (existingIndex != null) {
        skippedDuplicates++;
        if (existingIndex < initialBaseLength) {
          continue;
        }
        final candidate = Subject(
          id: base[existingIndex].id,
          code: code,
          name: name,
          term: term,
          status: raw.status,
          degreeLevel: raw.degreeLevel,
          prerequisites: normalizedPrerequisites,
        );
        if (isBetterSubjectDuplicate(
          candidate,
          base[existingIndex],
          includeName: false,
        )) {
          base[existingIndex] = candidate;
        }
        continue;
      }

      indexByCode[code] = base.length;
      base.add(
        Subject(
          id: 'import-$timestamp-${nextId++}',
          code: code,
          name: name,
          term: term,
          status: raw.status,
          degreeLevel: raw.degreeLevel,
          prerequisites: normalizedPrerequisites,
        ),
      );
      added++;
    }

    skippedInvalid.addAll(skippedPrerequisites);
    _subjects = base;
    final reverted = _enforceConsistency();
    _invalidateSubjectCaches();
    _persist();
    notifyListeners();
    return SubjectImportReport(
      imported: added,
      skippedDuplicates: skippedDuplicates,
      skippedInvalid: List.unmodifiable(skippedInvalid),
      reverted: List.unmodifiable(reverted),
    );
  }

  void deleteSubject(String id) {
    final index = _indexOf(id);
    if (index < 0) {
      return;
    }
    final code = _subjects[index].code;
    _subjects = [
      for (final subject in _subjects)
        if (subject.id != id)
          subject.copyWith(
            prerequisites: subject.prerequisites
                .where((item) => item != code)
                .toList(),
          ),
    ];
    _invalidateSubjectCaches();
    _persist();
    notifyListeners();
  }

  int _indexOf(String id) {
    final indexById = _cachedIndexById ?? _buildIndexById();
    return indexById[id] ?? -1;
  }

  _PreparedDraft _prepareDraft(SubjectDraft draft, {String? ignoreId}) {
    final code = draft.code.trim().toUpperCase();
    final name = draft.name.trim();
    final term = draft.term.trim();
    if (!codePattern.hasMatch(code)) {
      return const _PreparedDraft(
        error:
            'El código debe tener de 2 a 16 letras o números. Ejemplo: MAT101.',
      );
    }
    if (name.isEmpty) {
      return const _PreparedDraft(error: 'Escribí el nombre de la materia.');
    }
    if (term.isEmpty && draft.degreeLevel != DegreeLevel.optativas) {
      return const _PreparedDraft(error: 'Indicá el año y el periodo.');
    }
    final duplicate = _subjects.any(
      (subject) => subject.id != ignoreId && subject.code == code,
    );
    if (duplicate) {
      return _PreparedDraft(
        error: 'Ya existe una materia con el código $code.',
      );
    }
    return _PreparedDraft(
      code: code,
      name: name,
      term: term,
      degreeLevel: draft.degreeLevel,
    );
  }

  String? _statusBlocked(Subject subject, SubjectStatus status) {
    if (status == SubjectStatus.pendiente) {
      return null;
    }
    final evaluation = catalogIndex.evaluateEnrollment(
      subject.copyWith(status: SubjectStatus.pendiente),
    );
    if (evaluation.missing.isEmpty) {
      return null;
    }
    return 'No puede quedar en ${status.label}: falta aprobar ${evaluation.missingLabel}.';
  }

  void _replaceCode(String oldCode, String newCode) {
    _subjects = [
      for (final subject in _subjects)
        subject.copyWith(
          prerequisites: [
            for (final code in subject.prerequisites)
              if (code == oldCode) newCode else code,
          ],
        ),
    ];
  }

  List<String> _enforceConsistency() {
    final reverted = <String>[];
    final index = SubjectIndex(_subjects);
    var changed = true;
    while (changed) {
      changed = false;
      for (var position = 0; position < _subjects.length; position++) {
        final subject = _subjects[position];
        if (subject.status == SubjectStatus.pendiente) {
          continue;
        }
        final evaluation = index.evaluateEnrollment(subject);
        if (evaluation.missing.isEmpty) {
          continue;
        }
        final updated = subject.copyWith(status: SubjectStatus.pendiente);
        _subjects[position] = updated;
        index.update(updated);
        reverted.add('${subject.name} (${subject.code})');
        changed = true;
      }
    }
    return reverted;
  }

  void _persist() {
    final snapshot = [..._subjects];
    _saveChain = _saveChain.then((_) => _writeSnapshot(snapshot));
  }

  Future<void> _writeSnapshot(List<Subject> snapshot) async {
    try {
      await _repository.write(snapshot);
      if (saveError != null) {
        saveError = null;
        notifyListeners();
      }
    } catch (_) {
      saveError = 'No se pudieron guardar los cambios en el dispositivo.';
      notifyListeners();
    }
  }
}

class _PreparedDraft {
  const _PreparedDraft({
    this.code,
    this.name,
    this.term,
    this.degreeLevel,
    this.error,
  });

  final String? code;
  final String? name;
  final String? term;
  final DegreeLevel? degreeLevel;
  final String? error;
}
