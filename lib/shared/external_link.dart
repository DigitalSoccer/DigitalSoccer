import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre un enlace fuera de la app (navegador, app de la red social o visor
/// de PDF). Devuelve `false` si no se pudo.
typedef ExternalLauncher = Future<bool> Function(Uri url);

/// Lanzador de enlaces externos de toda la app (redes del club, documentos
/// del reglamento). Es el ÚNICO punto que llama a `url_launcher`: las
/// pruebas lo reemplazan aquí y lo restauran al terminar, así nunca se abre
/// nada real.
abstract final class ExternalLinks {
  static ExternalLauncher launcher = defaultLauncher;

  static Future<bool> defaultLauncher(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);
}

/// Abre [url] fuera de la app con [ExternalLinks.launcher]. Si no se puede
/// (URL inválida, el lanzador devuelve `false` o falla), avisa [errorText]
/// en la parte inferior. Si la pantalla que lo pidió ya se cerró cuando
/// termina el intento, no avisa. Devuelve si se abrió.
Future<bool> openExternal(
    BuildContext context, String url, String errorText) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final uri = Uri.tryParse(url.trim());
  var opened = false;
  if (uri != null && uri.hasScheme) {
    try {
      opened = await ExternalLinks.launcher(uri);
    } catch (_) {
      opened = false;
    }
  }
  if (opened || !context.mounted) return opened;
  showNotice(messenger, errorText);
  return false;
}

/// Aviso breve en la parte inferior (reemplaza al que hubiera).
void showNotice(ScaffoldMessengerState? messenger, String text) => messenger
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));
