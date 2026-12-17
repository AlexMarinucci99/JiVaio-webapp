import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/app_language.dart';

const _recipient = 'maestrocomandantesupremo@gmail.com';
const _title = 'Segnala un problema o un bug';

Uri reportEmail(String title, {String? lineCode}) {
  final subject = ['JiVaio', title, if (lineCode != null) lineCode].join(' · ');
  return Uri(
    scheme: 'mailto',
    path: _recipient,
    query: 'subject=${Uri.encodeComponent(subject)}',
  );
}

class ReportIssue extends StatelessWidget {
  const ReportIssue({this.lineCode, super.key});
  final String? lineCode;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.bug_report_outlined, size: 20),
    label: const TText(_title),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        title: const TText(_title),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TText(
              'Descrivi cosa è successo. Se riguarda una corsa, indica linea, fermata e orario.',
            ),
            SizedBox(height: 16),
            SelectableText(_recipient, textDirection: TextDirection.ltr),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const TText('Chiudi'),
          ),
          FilledButton.icon(
            onPressed: () => launchUrl(
              reportEmail(tr(context, _title), lineCode: lineCode),
              webOnlyWindowName: '_self',
            ),
            icon: const Icon(Icons.mail_outline_rounded, size: 19),
            label: const TText('Apri email'),
          ),
        ],
      ),
    ),
  );
}
