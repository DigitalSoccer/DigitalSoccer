import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import 'league_data.dart';

/// Acceso a los datos de la liga. Las pantallas solo conocen esta interfaz:
/// hoy la implementa el archivo de muestra; mañana, una API HTTPS con los
/// datos oficiales (la app nunca se conecta directo a la base de datos).
abstract interface class LeagueRepository {
  Future<LeagueData> load();

  /// Fixture de una serie en una fecha (ver [LeagueData.fixture]). Con la
  /// API oficial se pide por fecha; mientras llega, Partidos muestra el
  /// esqueleto.
  Future<List<Match>> fixture(int round, String serieId);

  /// Tabla de posiciones de una serie, CALCULADA desde los resultados (ver
  /// [LeagueData.standings]). Mientras llega, Clasificación muestra el
  /// esqueleto.
  Future<List<StandingRow>> standings(String serieId);

  /// Noticias, anuncios y eventos, de la más nueva a la más antigua; [type]
  /// deja solo las de ese tipo (ver [LeagueData.newsOf]). Mientras llegan,
  /// "Noticias y anuncios" muestra el esqueleto.
  Future<List<NewsItem>> news([NewsType? type]);
}

/// Datos de MUESTRA (DUMMY) desde `assets/data/sample_data.json`.
class SampleLeagueRepository implements LeagueRepository {
  final AssetBundle bundle;

  SampleLeagueRepository([AssetBundle? bundle]) : bundle = bundle ?? rootBundle;

  LeagueData? _data;

  @override
  Future<LeagueData> load() async {
    final text = await bundle.loadString(kSampleDataAsset);
    return _data = LeagueData.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  /// Desde la memoria: si los datos ya se cargaron, responde al instante
  /// (sin pasar por el esqueleto).
  @override
  Future<List<Match>> fixture(int round, String serieId) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.fixture(round, serieId));
    return load().then((d) => d.fixture(round, serieId));
  }

  /// Desde la memoria, igual que [fixture].
  @override
  Future<List<StandingRow>> standings(String serieId) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.standings(serieId));
    return load().then((d) => d.standings(serieId));
  }

  /// Desde la memoria, igual que [fixture].
  @override
  Future<List<NewsItem>> news([NewsType? type]) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.newsOf(type));
    return load().then((d) => d.newsOf(type));
  }
}
