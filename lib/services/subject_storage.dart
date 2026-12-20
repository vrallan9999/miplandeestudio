import 'dart:convert';

import 'package:miplanestudio/models/subject.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class SubjectRepository {
  Future<List<Subject>?> read();

  Future<void> write(List<Subject> subjects);
}

class SubjectStorage implements SubjectRepository {
  // ignore: prefer_initializing_formals
  SubjectStorage({SharedPreferences? preferences}) : _preferences = preferences;

  static const storageKey = 'miplanestudio.subjects.v1';

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _store async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<List<Subject>?> read() async {
    final store = await _store;
    if (!store.containsKey(storageKey)) {
      return null;
    }
    final raw = store.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      return [];
    }
    return decoded
        .whereType<Map>()
        .map((item) => Subject.fromJson(Map<String, dynamic>.from(item)))
        .where((subject) => subject.code.isNotEmpty)
        .toList();
  }

  @override
  Future<void> write(List<Subject> subjects) async {
    final store = await _store;
    final raw = jsonEncode(
      subjects.map((subject) => subject.toJson()).toList(),
    );
    await store.setString(storageKey, raw);
  }
}
