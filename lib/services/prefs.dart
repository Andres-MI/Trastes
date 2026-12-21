import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/music.dart';
import '../core/rhythm.dart';

/// Ajustes guardados entre sesiones.
class Prefs {
  final SharedPreferences _p;
  Prefs._(this._p);

  static Future<Prefs> load() async => Prefs._(await SharedPreferences.getInstance());

  String get tuningId => _p.getString('tuning') ?? 'gtr-std';
  set tuningId(String v) => _p.setString('tuning', v);

  double get a4 => _p.getDouble('a4') ?? 440;
  set a4(double v) => _p.setDouble('a4', v);

  Notation get notation => Notation.values.asNameMap()[_p.getString('notation')] ?? Notation.latin;
  set notation(Notation v) => _p.setString('notation', v.name);

  MetronomeSettings get metronome {
    final raw = _p.getString('metronome');
    if (raw == null) return MetronomeSettings();
    try {
      return MetronomeSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return MetronomeSettings();
    }
  }

  void saveMetronome(MetronomeSettings s) => _p.setString('metronome', jsonEncode(s.toJson()));
}
