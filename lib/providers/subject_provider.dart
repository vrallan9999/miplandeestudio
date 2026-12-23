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

  List<Subject> _subjects = [];
  String _careerName = '';
  final Set<DegreeLevel> _excludedLevels = {};
  final Set<String> _excludedYears = {};
  final Set<SubjectFilter> _excludedStatusFilters = {};
  bool editMode = false;
  bool loaded = false;
  String? loadError;
  String? saveError;
  Future<void> _saveChain = Future<void>.value();

  List<Subject> get subjects => List.unmodifiable(_subjects);

  String get careerName =>
      _careerName.trim().isEmpty ? defaultCareerName : _careerName.trim();

  /// Niveles disponibles para filtrar. Incluye los niveles base y cualquier
  /// otro nivel presente en el plan, sin perder datos desconocidos.
  List<DegreeLevel> get availableLevels {
    final result = [...DegreeLevel.values];
    for (final subject in _subjects) {
      if (!result.contains(subject.degreeLevel)) {
        result.add(subject.degreeLevel);
      }
    }
    return List.unmodifiable(result);
  }

  bool isLevelSelected(DegreeLevel level) => !_excludedLevels.contains(level);

  Set<DegreeLevel> get selectedLevels =>
      availableLevels.where(isLevelSelected).toSet();

  bool get allLevelsSelected => availableLevels.every(
    (level) => _excludedLevels.contains(level) == false,
  );

  /// Años presentes en el plan, ordenados numéricamente.
  List<String> get availableYears {
    final years = <String>{
      for (final subject in _subjects) subjectYearKey(subject),
    }.toList()..sort(compareSubjectYears);
    return List.unmodifiable(years);
  }

  bool isYearSelected(String year) => !_excludedYears.contains(year);

  Set<String> get selectedYears => availableYears.where(isYearSelected).toSet();

  bool get allYearsSelected =>
      availableYears.every((year) => _excludedYears.contains(year) == false);

  bool isStatusFilterSelected(SubjectFilter filter) =>
      !_excludedStatusFilters.contains(filter);

  Set<SubjectFilter> get selectedStatusFilters =>
      statusFilterOptions.where(isStatusFilterSelected).toSet();

  bool get allStatusFiltersSelected =>
      statusFilterOptions.every(isStatusFilterSelected);

  bool _matchesLevelAndYear(Subject subject) =>
      isLevelSelected(subject.degreeLevel) &&
      isYearSelected(subjectYearKey(subject));

  bool _matchesStatusFilters(Subject subject) => statusFilterOptions.any(
    (filter) =>
        isStatusFilterSelected(filter) && filter.matches(subject, _subjects),
  );

  bool _matchesActiveFilters(Subject subject) =>
      _matchesLevelAndYear(subject) && _matchesStatusFilters(subject);

  List<Subject> get _levelYearSubjects =>
      _subjects.where(_matchesLevelAndYear).toList();

  List<Subject> get visibleSubjects =>
      sortSubjectsByTerm(_subjects.where(_matchesActiveFilters).toList());

  /// Cuenta las materias que cumplen el cruce actual de Nivel + Año y el
  /// estado indicado.
  int countFor(SubjectFilter value) {
    final base = _levelYearSubjects;
    if (value == SubjectFilter.todas) {
      return base.length;
    }
    return base.where((subject) => value.matches(subject, _subjects)).length;
  }

  Future<void> flush() => _saveChain;

  Future<void> load() async {
    final settings = _settings;
    if (settings != null) {
      try {
        _careerName = (await settings.readCareerName())?.trim() ?? '';
      } catch (_) {
        _careerName = '';
      }
    }
    try {
      final stored = await _repository.read();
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
    } catch (_) {
      loadError = 'No se pudieron leer las materias guardadas. Se cargó el plan de ejemplo.';
      _subjects = createSeedSubjects();
      _persist();
    }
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

  void toggleLevel(DegreeLevel level) {
    if (!_excludedLevels.remove(level)) {
      _excludedLevels.add(level);
    }
    notifyListeners();
  }

  void toggleYear(String year) {
    if (!_excludedYears.remove(year)) {
      _excludedYears.add(year);
    }
    notifyListeners();
  }

  void toggleStatusFilter(SubjectFilter value) {
    if (value == SubjectFilter.todas) {
      return;
    }
    if (!_excludedStatusFilters.remove(value)) {
      _excludedStatusFilters.add(value);
    }
    notifyListeners();
  }

  EnrollmentEvaluation evaluate(Subject subject) =>
      evaluateEnrollment(subject, _subjects);

  String? cycleStatus(String id) {
    final index = _indexOf(id);
    if (index < 0) {
      return 'No se encontró la materia.';
    }
    final current = _subjects[index];
    final next = current.status.next;
    if (next != SubjectStatus.pendiente) {
      final evaluation = evaluateEnrollment(current, _subjects);
      if (evaluation.missing.isNotEmpty) {
        return 'No se puede avanzar: falta aprobar ${evaluation.missingLabel}.';
      }
    }
    _subjects[index] = current.copyWith(status: next);
    final reverted = _enforceConsistency();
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
    for (final code in codes) {
      final value = code.trim().toUpperCase();
      if (value.isEmpty || normalized.contains(value)) {
        continue;
      }
      if (findSubjectByCode(_subjects, value) == null ||
          value == current.code) {
        return 'Elegí correlativas de la lista de materias existentes.';
      }
      normalized.add(value);
    }
    if (prerequisitesCreateCycle(
      code: current.code,
      prerequisites: normalized,
      catalog: _subjects,
    )) {
      return 'Esas correlativas forman un ciclo. Elegí otra combinación.';
    }
    _subjects[index] = current.copyWith(prerequisites: normalized);
    final reverted = _enforceConsistency();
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
    final codes = base.map((subject) => subject.code).toSet();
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
      if (term.isEmpty) {
        skippedInvalid.add('$code: la ubicación temporal está vacía.');
        continue;
      }
      if (codes.contains(code)) {
        skippedDuplicates++;
        continue;
      }

      final normalizedPrerequisites = <String>[];
      for (final prerequisite in raw.prerequisites) {
        final value = prerequisite.trim().toUpperCase();
        if (value.isEmpty || normalizedPrerequisites.contains(value)) {
          continue;
        }
        if (!codePattern.hasMatch(value)) {
          skippedPrerequisites.add('$code: correlativa inválida "$value".');
          continue;
        }
        normalizedPrerequisites.add(value);
      }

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
      codes.add(code);
      added++;
    }

    skippedInvalid.addAll(skippedPrerequisites);
    _subjects = base;
    final reverted = _enforceConsistency();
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
    _persist();
    notifyListeners();
  }

  int _indexOf(String id) =>
      _subjects.indexWhere((subject) => subject.id == id);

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
    if (term.isEmpty) {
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
    final evaluation = evaluateEnrollment(
      subject.copyWith(status: SubjectStatus.pendiente),
      _subjects,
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
    var changed = true;
    while (changed) {
      changed = false;
      for (var index = 0; index < _subjects.length; index++) {
        final subject = _subjects[index];
        if (subject.status == SubjectStatus.pendiente) {
          continue;
        }
        final evaluation = evaluateEnrollment(subject, _subjects);
        if (evaluation.missing.isEmpty) {
          continue;
        }
        _subjects[index] = subject.copyWith(status: SubjectStatus.pendiente);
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
