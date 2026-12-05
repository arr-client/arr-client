library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/navigation/locations.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../home/open_link.dart';

final sourceCodeUrl = Uri.https('github.com', '/arr-client/arr-client');

final issuesUrl = Uri.https('github.com', '/arr-client/arr-client/issues');

class AboutScreen extends StatelessWidget {
  const AboutScreen({this.version = appBuildName, super.key});

  final String? version;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.aboutTitle)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = EdgeInsets.symmetric(
            horizontal: screenMargin(constraints.maxWidth),
          );
          return ListView(
            children: [
              Padding(
                padding: padding.add(const EdgeInsets.symmetric(vertical: 16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.appName, style: theme.textTheme.headlineSmall),
                    if (version case final version?)
                      Text(
                        strings.aboutVersion(version),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(strings.aboutNotice),
                  ],
                ),
              ),
              _LinkTile(
                contentPadding: padding,
                icon: Icons.code,
                title: strings.aboutSourceCode,
                url: sourceCodeUrl,
              ),
              _LinkTile(
                contentPadding: padding,
                icon: Icons.bug_report_outlined,
                title: strings.aboutReportProblem,
                url: issuesUrl,
              ),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.gavel_outlined),
                title: Text(strings.licenses),
                onTap: () => context.go(licensesLocation),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.contentPadding,
    required this.icon,
    required this.title,
    required this.url,
  });

  final EdgeInsetsGeometry contentPadding;
  final IconData icon;
  final String title;
  final Uri url;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: contentPadding,
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text('${url.host}${url.path}'),
    trailing: Icon(
      Icons.open_in_new,
      semanticLabel: AppLocalizations.of(context).aboutOpensInBrowser,
    ),
    onTap: () => unawaited(openWebPage(context, url)),
  );
}
