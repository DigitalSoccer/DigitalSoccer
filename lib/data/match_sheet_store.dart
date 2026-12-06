import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/match_sheet.dart';

/// Etapa 6.1: guarda en el TELÉFONO las papeletas nuevas a medio llenar
/// ([MatchSheet]), para que nada se pierda si la app se cierra, el teléfono
/// se apaga o entra una llamada. Cada cambio se guarda al instante
/// ([save]); al abrir la app se leen de nuevo ([load]).
///
/// A diferencia de los borradores de la etapa 4 (en memoria, en la
/// sesión), estas papeletas NO se borran al cerrar sesión ni al cambiar de
/// perfil: el turno no debe perder una papeleta a medias por eso. Se borran
/// al enviarla ([remove]) o con "Reiniciar demostración" ([clear]).
///
/// Si el teléfono no deja guardar, la papeleta sigue en memoria hasta
/// cerrar la app (igual que el envío simulado de la etapa 4).
class MatchSheetStore {
  /// Clave en el teléfono: un mapa partido → papeleta (JSON).
  static const String storageKey = 'ligasur.papeletasNuevas';

  final Map<String, MatchSheet> _sheets = {};
  var _loaded = false;

  /// Papeletas cargadas, por partido.
  Map<String, MatchSheet> get sheets => Map.unmodifiable(_sheets);

  /// La papeleta de [matchId], o `null` si aún no se empieza.
  MatchSheet? sheetOf(String matchId) => _sheets[matchId];

  /// Lee las papeletas guardadas. Una ilegible se descarta (las demás se
  /// leen igual). Las de esta sesión que aún no se guardaron mandan.
  Future<Map<String, MatchSheet>> load() async {
    final saved = <String, MatchSheet>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(storageKey);
      if (text != null) {
        final map = jsonDecode(text) as Map<String, dynamic>;
        for (final value in map.values) {
          try {
            final sheet = MatchSheet.fromJson(value as Map<String, dynamic>);
            saved[sheet.matchId] = sheet;
          } catch (_) {
            // Una papeleta ilegible se descarta.
          }
        }
      }
    } catch (_) {
      // Sin acceso o archivo dañado: se parte sin papeletas guardadas.
    }
    if (!_loaded) {
      _sheets.addAll({...saved, ..._sheets});
      _loaded = true;
    }
    return sheets;
  }

  /// Guarda [sheet] (reemplaza la del mismo partido). Devuelve `false` si
  /// el teléfono no dejó guardar (queda en memoria).
  Future<bool> save(MatchSheet sheet) async {
    _sheets[sheet.matchId] = sheet;
    return _write();
  }

  /// Borra la papeleta de [matchId] (p. ej. después de enviarla).
  Future<bool> remove(String matchId) async {
    _sheets.remove(matchId);
    return _write();
  }

  /// Borra todas ("Reiniciar demostración").
  Future<bool> clear() async {
    _sheets.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _write() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        storageKey,
        jsonEncode({for (final s in _sheets.values) s.matchId: s.toJson()}),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
