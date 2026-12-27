import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Information about the host Java runtime environment.
class JavaRuntimeInfo {
  const JavaRuntimeInfo({
    required this.installed,
    required this.executablePath,
    required this.versionLabel,
  });

  final bool installed;
  final String executablePath;
  final String versionLabel;
}

/// Represents a launcher created and managed by JavaMaker.
class InstalledLauncher {
  const InstalledLauncher({
    required this.slug,
    required this.name,
    required this.desktopPath,
    required this.jarPath,
    required this.iconPath,
    required this.category,
    required this.terminal,
    required this.jvmArgs,
  });

  final String slug;
  final String name;
  final String desktopPath;
  final String jarPath;
  final String iconPath;
  final String category;
  final bool terminal;
  final String jvmArgs;
}

/// Manages Freedesktop `.desktop` entries and copied JAR/icon assets under
/// `~/.local/share/javamaker/` and `~/.local/share/applications/`.
class DesktopEntryService {
  DesktopEntryService._();

  static String slug(String displayName) {
    var s = displayName.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    s = s.replaceAll(RegExp(r'^-+|-+$'), '');
    if (s.isEmpty) return 'app';
    return s;
  }

  static String suggestAppNameFromJar(String jarPath) {
    var base = p.basenameWithoutExtension(jarPath).trim();
    // Strip trailing version suffixes such as "-1.2.3" or "_v2.0"
    base = base.replaceAll(RegExp(r'[-_ ]+v?\d+(\.\d+)*([-_](SNAPSHOT|release|final|all|linux|x64))?$', caseSensitive: false), '');
    base = base.replaceAll(RegExp(r'[-_]+'), ' ').trim();
    if (base.isEmpty) {
      base = p.basenameWithoutExtension(jarPath).trim();
    }
    if (base.isEmpty) return 'Java App';
    return base
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  static String escapeDesktopValue(String value) {
    return value.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\n', r'\n');
  }

  static String shellQuote(String value) {
    if (!value.contains("'") && !value.contains('\n')) {
      return "'$value'";
    }
    return "'${value.replaceAll("'", "'\\''")}'";
  }

  /// Split optional JVM arguments honoring single and double quotes.
  static List<String> tokenizeArgs(String raw) {
    final result = <String>[];
    final current = StringBuffer();
    var inSingle = false;
    var inDouble = false;
    var escaped = false;

    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (escaped) {
        current.write(ch);
        escaped = false;
        continue;
      }
      if (ch == r'\' && !inSingle) {
        escaped = true;
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        continue;
      }
      if (RegExp(r'\s').hasMatch(ch) && !inSingle && !inDouble) {
        if (current.isNotEmpty) {
          result.add(current.toString());
          current.clear();
        }
        continue;
      }
      current.write(ch);
    }
    if (current.isNotEmpty) {
      result.add(current.toString());
    }
    return result;
  }

  /// Format a Freedesktop `.desktop` file string.
  static String formatDesktopFile({
    required String name,
    required String javaExecutable,
    required String jarDestPath,
    required String iconDestPath,
    String category = 'Utility',
    String jvmArgs = '',
    bool terminal = false,
  }) {
    final parsedArgs = tokenizeArgs(jvmArgs.trim());
    final execParts = <String>[
      shellQuote(javaExecutable),
      ...parsedArgs.map(shellQuote),
      '-jar',
      shellQuote(jarDestPath),
    ];
    final cat = category.trim().isEmpty ? 'Utility' : category.trim();
    final categoriesLine = cat == 'Utility' ? 'Utility;' : '$cat;Utility;';

    final buffer = StringBuffer()
      ..writeln('[Desktop Entry]')
      ..writeln('Type=Application')
      ..writeln('Version=1.0')
      ..writeln('Name=${escapeDesktopValue(name.trim())}')
      ..writeln('Comment=Java application (created by JavaMaker)')
      ..writeln('Exec=${execParts.join(' ')}')
      ..writeln('Icon=${escapeDesktopValue(iconDestPath)}')
      ..writeln('Terminal=${terminal ? 'true' : 'false'}')
      ..writeln('Categories=$categoriesLine')
      ..writeln('Keywords=java;jar;javamaker;')
      ..writeln('StartupNotify=true')
      ..writeln('X-JavaMaker-Managed=true')
      ..writeln('X-JavaMaker-Jar=${escapeDesktopValue(jarDestPath)}')
      ..writeln('X-JavaMaker-JvmArgs=${escapeDesktopValue(jvmArgs.trim())}')
      ..writeln('X-JavaMaker-Category=${escapeDesktopValue(cat)}');
    return buffer.toString();
  }

  static Future<String> resolveJavaExecutable() async {
    try {
      final r = await Process.run('which', ['java']);
      if (r.exitCode == 0) {
        final path = r.stdout.toString().trim();
        if (path.isNotEmpty) return path;
      }
    } catch (_) {}
    return '/usr/bin/java';
  }

  static Future<JavaRuntimeInfo> detectJavaVersion() async {
    try {
      final which = await Process.run('which', ['java']);
      if (which.exitCode != 0) {
        return const JavaRuntimeInfo(
          installed: false,
          executablePath: '',
          versionLabel: 'Java not found',
        );
      }
      final javaPath = which.stdout.toString().trim();
      final ver = await Process.run(javaPath, ['-version']);
      final combined = '${ver.stderr}\n${ver.stdout}'.trim();
      final match = RegExp(r'version\s+"([^"]+)"').firstMatch(combined);
      final rawVer = match?.group(1) ?? 'installed';
      final majorMatch = RegExp(r'^1\.(\d+)|^(\d+)').firstMatch(rawVer);
      final shortVer = majorMatch != null
          ? 'Java ${majorMatch.group(1) ?? majorMatch.group(2)}'
          : 'Java $rawVer';
      return JavaRuntimeInfo(
        installed: true,
        executablePath: javaPath,
        versionLabel: shortVer,
      );
    } catch (_) {
      return const JavaRuntimeInfo(
        installed: false,
        executablePath: '',
        versionLabel: 'Java not found',
      );
    }
  }

  static String? _homeDir() {
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    return home;
  }

  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  /// Creates a desktop launcher and copies JAR/icon into `~/.local/share/javamaker/`.
  static Future<String> createLauncher({
    required String displayName,
    required String jarSourcePath,
    String? iconSourcePath,
    Uint8List? defaultIconBytes,
    String category = 'Utility',
    String jvmArgs = '',
    bool terminal = false,
  }) async {
    final home = _homeDir();
    if (home == null) {
      throw Exception('HOME is not set; cannot install launcher.');
    }

    final name = displayName.trim();
    if (name.isEmpty) {
      throw Exception('Please enter an application name.');
    }

    final jarFile = File(jarSourcePath);
    if (!await jarFile.exists()) {
      throw Exception('Selected JAR file no longer exists.');
    }

    final appSlug = slug(name);
    final root = p.join(home, '.local', 'share', 'javamaker');
    final jarsDir = Directory(p.join(root, 'jars'));
    final iconsDir = Directory(p.join(root, 'icons'));
    await jarsDir.create(recursive: true);
    await iconsDir.create(recursive: true);

    final jarDest = p.join(jarsDir.path, '$appSlug.jar');
    await jarFile.copy(jarDest);

    String iconDest;
    if (iconSourcePath != null && iconSourcePath.isNotEmpty) {
      final iconFile = File(iconSourcePath);
      if (!await iconFile.exists()) {
        throw Exception('Selected icon file no longer exists.');
      }
      final iconExt = p.extension(iconSourcePath).toLowerCase();
      final safeExt = iconExt.isNotEmpty ? iconExt : '.png';
      iconDest = p.join(iconsDir.path, '$appSlug$safeExt');
      await iconFile.copy(iconDest);
    } else if (defaultIconBytes != null && defaultIconBytes.isNotEmpty) {
      iconDest = p.join(iconsDir.path, '$appSlug.png');
      await File(iconDest).writeAsBytes(defaultIconBytes, flush: true);
    } else {
      iconDest = 'application-x-java-archive';
    }

    final javaExe = await resolveJavaExecutable();
    final appsDir = Directory(p.join(home, '.local', 'share', 'applications'));
    await appsDir.create(recursive: true);
    final desktopPath = p.join(appsDir.path, 'javamaker-$appSlug.desktop');

    final content = formatDesktopFile(
      name: name,
      javaExecutable: javaExe,
      jarDestPath: jarDest,
      iconDestPath: iconDest,
      category: category,
      jvmArgs: jvmArgs,
      terminal: terminal,
    );
    await File(desktopPath).writeAsString(content);
    await Process.run('chmod', ['+x', desktopPath]);

    try {
      await Process.run('update-desktop-database', [appsDir.path]);
    } catch (_) {
      // Optional desktop-file-utils binary may not be installed everywhere
    }

    await _notify(name, iconDest);
    return desktopPath;
  }

  /// List all launchers installed by JavaMaker in `~/.local/share/applications/`.
  static Future<List<InstalledLauncher>> listLaunchers() async {
    final home = _homeDir();
    if (home == null) return const [];
    final appsDir = Directory(p.join(home, '.local', 'share', 'applications'));
    if (!await appsDir.exists()) return const [];

    final entries = <InstalledLauncher>[];
    await for (final entity in appsDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final base = p.basename(entity.path);
      if (!base.startsWith('javamaker-') || !base.endsWith('.desktop')) continue;
      final entrySlug = base.substring('javamaker-'.length, base.length - '.desktop'.length);

      try {
        final lines = await entity.readAsLines();
        final kv = <String, String>{};
        for (final line in lines) {
          final idx = line.indexOf('=');
          if (idx <= 0 || line.startsWith('#')) continue;
          kv[line.substring(0, idx).trim()] = line.substring(idx + 1).trim();
        }
        final name = kv['Name'] ?? entrySlug;
        final iconPath = kv['Icon'] ?? '';
        final jarFallback = p.join(home, '.local', 'share', 'javamaker', 'jars', '$entrySlug.jar');
        final jarPath = (kv['X-JavaMaker-Jar']?.isNotEmpty == true) ? kv['X-JavaMaker-Jar']! : jarFallback;
        final category = kv['X-JavaMaker-Category'] ??
            (kv['Categories'] ?? 'Utility').split(';').firstWhere(
                  (c) => c.trim().isNotEmpty,
                  orElse: () => 'Utility',
                );
        final terminal = kv['Terminal'] == 'true';
        final jvmArgs = kv['X-JavaMaker-JvmArgs'] ?? '';

        entries.add(InstalledLauncher(
          slug: entrySlug,
          name: name,
          desktopPath: entity.path,
          jarPath: jarPath,
          iconPath: iconPath,
          category: category,
          terminal: terminal,
          jvmArgs: jvmArgs,
        ));
      } catch (_) {
        // Skip unreadable entries
      }
    }

    entries.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return entries;
  }

  /// Launch an installed JAR application detached from JavaMaker.
  static Future<void> launchApp(InstalledLauncher launcher) async {
    final jarFile = File(launcher.jarPath);
    if (!await jarFile.exists()) {
      throw Exception('JAR file not found at ${launcher.jarPath}');
    }
    final javaExe = await resolveJavaExecutable();
    final args = <String>[
      ...tokenizeArgs(launcher.jvmArgs),
      '-jar',
      launcher.jarPath,
    ];
    await Process.start(
      javaExe,
      args,
      mode: ProcessStartMode.detached,
    );
  }

  /// Delete a JavaMaker-managed launcher and its copied JAR/icon safely.
  static Future<void> deleteLauncher(InstalledLauncher launcher) async {
    final home = _homeDir();
    if (home == null) {
      throw Exception('HOME is not set.');
    }
    final managedRoot = p.normalize(p.join(home, '.local', 'share', 'javamaker'));
    final appsDir = p.normalize(p.join(home, '.local', 'share', 'applications'));

    Future<void> safeDelete(String target, String allowedRoot) async {
      final norm = p.normalize(target);
      if (!p.isWithin(allowedRoot, norm)) return;
      final f = File(norm);
      if (await f.exists()) {
        await f.delete();
      }
    }

    await safeDelete(launcher.desktopPath, appsDir);
    await safeDelete(launcher.jarPath, managedRoot);
    await safeDelete(launcher.iconPath, managedRoot);

    try {
      await Process.run('update-desktop-database', [appsDir]);
    } catch (_) {}
  }

  static Future<void> _notify(String appName, String iconPath) async {
    final args = <String>[
      'JavaMaker',
      '$appName was added to your applications menu.',
      '--app-name',
      'JavaMaker',
    ];
    if (iconPath.startsWith('/') && await File(iconPath).exists()) {
      args.addAll(['--icon', iconPath]);
    }
    try {
      await Process.run('notify-send', args);
    } catch (_) {}
  }
}
