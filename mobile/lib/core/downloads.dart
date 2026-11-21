import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api_service.dart';
import 'widgets.dart';

/// Demande au serveur un lien signé (attestation PDF, export CSV/Excel)
/// puis l'ouvre dans le navigateur, qui télécharge le fichier.
///
/// [apiPath] : ex. '/registrations/12/certificate-link/'
Future<void> openDownload(BuildContext context, String apiPath,
    {Map<String, dynamic>? query}) async {
  try {
    final res = await ApiService.instance.dio
        .get(apiPath, queryParameters: query);
    final url = res.data['url'] as String;
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showSnack(context, 'Impossible d’ouvrir le téléchargement.',
          error: true);
    }
  } catch (e) {
    if (context.mounted) showSnack(context, parseError(e), error: true);
  }
}
