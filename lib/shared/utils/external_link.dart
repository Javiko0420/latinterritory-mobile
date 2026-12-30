import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:latinterritory/shared/extensions/context_extensions.dart';
import 'package:url_launcher/url_launcher.dart';

/// Links in listings are written by users, so only these builders decide what
/// may be opened. They return null when the value is not a usable link.

final _scheme = RegExp(r'^[a-z][a-z0-9+.\-]*:', caseSensitive: false);

/// An http(s) link; a bare domain gets `https://`. Any other scheme is refused
/// because it could trigger actions in other apps.
Uri? webLink(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(
    _scheme.hasMatch(trimmed) ? trimmed : 'https://$trimmed',
  );
  if (uri == null || uri.host.isEmpty) return null;
  return uri.isScheme('http') || uri.isScheme('https') ? uri : null;
}

Uri? emailLink(String address) {
  final trimmed = address.trim();
  return trimmed.isEmpty ? null : Uri(scheme: 'mailto', path: trimmed);
}

Uri? phoneLink(String number) {
  final dialable = number.replaceAll(RegExp(r'[^0-9+]'), '');
  return dialable.isEmpty ? null : Uri(scheme: 'tel', path: dialable);
}

typedef LinkLauncher = Future<bool> Function(Uri uri, {LaunchMode mode});

/// Opens [uri] outside the app and returns whether something handled it.
///
/// Does not call `canLaunchUrl`: on Android 11+ it reports false for `tel:` and
/// `mailto:` unless the manifest declares them, even if an app can open them.
Future<bool> openLink(Uri? uri, {LinkLauncher launcher = launchUrl}) async {
  if (uri == null) return false;
  try {
    return await launcher(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    return false;
  }
}

/// Like [openLink], telling the user when the link could not be opened.
Future<void> openLinkOrNotify(BuildContext context, Uri? uri) async {
  final opened = await openLink(uri);
  if (!opened && context.mounted) {
    context.showErrorSnackBar('No se pudo abrir el enlace.');
  }
}
