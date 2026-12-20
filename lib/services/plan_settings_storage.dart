import 'package:shared_preferences/shared_preferences.dart';

/// Persistencia local de los datos generales del plan de estudio, como el
/// nombre de la carrera. Se mantiene separada de las materias para no alterar
/// el formato de almacenamiento existente.
abstract class PlanSettingsRepository {
  Future<String?> readCareerName();

  Future<void> writeCareerName(String name);
}

class PlanSettingsStorage implements PlanSettingsRepository {
  PlanSettingsStorage({SharedPreferences? preferences})
    // ignore: prefer_initializing_formals
    : _preferences = preferences;

  static const careerNameKey = 'miplanestudio.careerName.v1';

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _store async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<String?> readCareerName() async {
    final store = await _store;
    final value = store.getString(careerNameKey)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Future<void> writeCareerName(String name) async {
    final store = await _store;
    final value = name.trim();
    if (value.isEmpty) {
      await store.remove(careerNameKey);
    } else {
      await store.setString(careerNameKey, value);
    }
  }
}
