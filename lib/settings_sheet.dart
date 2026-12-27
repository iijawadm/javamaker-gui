import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_constants.dart';
import 'services/desktop_entry_service.dart';

Future<void> showJavaMakerSettings(
  BuildContext context, {
  required JavaRuntimeInfo javaInfo,
}) async {
  String version = AppConstants.appVersion;
  try {
    final packageInfo = await PackageInfo.fromPlatform();
    if (packageInfo.version.isNotEmpty) {
      version = packageInfo.version;
    }
  } catch (_) {}

  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final textTheme = Theme.of(ctx).textTheme;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      AppConstants.bundledIconAsset,
                      width: 52,
                      height: 52,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'v$version · ${AppConstants.licenseName}',
                          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    Icon(
                      javaInfo.installed ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                      color: javaInfo.installed ? const Color(0xFF3CD48C) : const Color(0xFFF59E0B),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            javaInfo.installed ? javaInfo.versionLabel : 'Java runtime not found',
                            style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            javaInfo.installed
                                ? javaInfo.executablePath
                                : 'Install OpenJDK (java) to run generated launchers.',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFamily: javaInfo.installed ? 'monospace' : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.inventory_2_outlined, color: scheme.onPrimaryContainer),
                ),
                title: const Text('GitHub Repository'),
                subtitle: const Text('iijawadm/javamaker-gui'),
                trailing: Icon(Icons.open_in_new_rounded, size: 18, color: scheme.primary),
                onTap: () => _openUrl(ctx, AppConstants.githubRepoUrl),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  child: Icon(Icons.person_outline_rounded, color: scheme.onSecondaryContainer),
                ),
                title: const Text('Author'),
                subtitle: const Text('@${AppConstants.githubUsername}'),
                trailing: Icon(Icons.open_in_new_rounded, size: 18, color: scheme.primary),
                onTap: () => _openUrl(ctx, AppConstants.githubProfileUrl),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _openUrl(BuildContext context, String url) async {
  final uri = Uri.parse(url);
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }
}
