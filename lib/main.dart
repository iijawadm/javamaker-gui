import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'app_constants.dart';
import 'services/desktop_entry_service.dart';
import 'settings_sheet.dart';

/// Three visual modes supported by JavaMaker.
enum AppThemeStyle { fluidGlass, dark, light }

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  String? initialJar;
  if (args.isNotEmpty) {
    final candidate = args.first.trim();
    if (candidate.toLowerCase().endsWith('.jar') && File(candidate).existsSync()) {
      initialJar = candidate;
    }
  }
  runApp(JavaMakerApp(initialJarPath: initialJar));
}

class JavaMakerApp extends StatefulWidget {
  const JavaMakerApp({
    super.key,
    this.initialJarPath,
    this.runStartupChecks = true,
  });

  final String? initialJarPath;
  final bool runStartupChecks;

  @override
  State<JavaMakerApp> createState() => _JavaMakerAppState();
}

class _JavaMakerAppState extends State<JavaMakerApp> {
  AppThemeStyle _style = AppThemeStyle.fluidGlass;

  ThemeData _buildTheme(AppThemeStyle style) {
    final isLight = style == AppThemeStyle.light;
    final isGlass = style == AppThemeStyle.fluidGlass;
    final seed = isGlass ? const Color(0xFF4CC2FF) : const Color(0xFF2563EB);
    final brightness = isLight ? Brightness.light : Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: isGlass
          ? const Color(0xFF0A1020)
          : (isLight ? const Color(0xFFF3F5F8) : const Color(0xFF0E1117)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isGlass
          ? const Color(0xFF070B14)
          : (isLight ? const Color(0xFFECEEF1) : const Color(0xFF0E0F12)),
      splashFactory: InkSparkle.splashFactory,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isGlass
            ? const Color(0x6B060A14)
            : (isLight ? Colors.white : const Color(0xFF191C24)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isGlass ? Colors.white.withValues(alpha: 0.16) : scheme.outlineVariant,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isGlass ? Colors.white.withValues(alpha: 0.16) : scheme.outlineVariant,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: seed, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(_style),
      home: _HomePage(
        style: _style,
        initialJarPath: widget.initialJarPath,
        runStartupChecks: widget.runStartupChecks,
        onSelectStyle: (next) => setState(() => _style = next),
      ),
    );
  }
}

class _HomePage extends StatefulWidget {
  const _HomePage({
    required this.style,
    required this.onSelectStyle,
    this.initialJarPath,
    this.runStartupChecks = true,
  });

  final AppThemeStyle style;
  final ValueChanged<AppThemeStyle> onSelectStyle;
  final String? initialJarPath;
  final bool runStartupChecks;

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  final _nameController = TextEditingController();
  final _jvmArgsController = TextEditingController();

  int _tab = 0; // 0 = Create, 1 = Installed
  String? _jarPath;
  String? _jarLabel;
  String? _jarSize;
  String? _iconPath;
  String? _iconLabel;
  String _category = AppConstants.categories.first;
  bool _terminal = false;
  bool _advancedOpen = false;
  bool _busy = false;

  JavaRuntimeInfo _javaInfo = const JavaRuntimeInfo(
    installed: false,
    executablePath: '',
    versionLabel: 'Checking...',
  );
  List<InstalledLauncher> _installed = const [];

  @override
  void initState() {
    super.initState();
    if (widget.initialJarPath != null) {
      _applyJarSelection(widget.initialJarPath!);
    }
    if (widget.runStartupChecks) {
      _refreshJava();
      _refreshInstalled();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _jvmArgsController.dispose();
    super.dispose();
  }

  Future<void> _refreshJava() async {
    final info = await DesktopEntryService.detectJavaVersion();
    if (!mounted) return;
    setState(() => _javaInfo = info);
  }

  Future<void> _refreshInstalled() async {
    final items = await DesktopEntryService.listLaunchers();
    if (!mounted) return;
    setState(() => _installed = items);
  }

  void _applyJarSelection(String path) {
    final file = File(path);
    String sizeLabel = '';
    try {
      sizeLabel = DesktopEntryService.formatFileSize(file.lengthSync());
    } catch (_) {}
    _jarPath = path;
    _jarLabel = p.basename(path);
    _jarSize = sizeLabel;
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = DesktopEntryService.suggestAppNameFromJar(path);
    }
  }

  Future<void> _pickJar() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jar'],
      allowMultiple: false,
      dialogTitle: 'Select a Java JAR file',
    );
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;
    setState(() => _applyJarSelection(path));
  }

  Future<void> _pickIcon() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'svg', 'ico', 'xpm', 'webp'],
      allowMultiple: false,
      dialogTitle: 'Select an icon image',
    );
    if (result == null || result.files.isEmpty) return;
    final f = result.files.single;
    final path = f.path;
    if (path == null) return;
    setState(() {
      _iconPath = path;
      _iconLabel = f.name;
    });
  }

  bool get _canSubmit =>
      _nameController.text.trim().isNotEmpty && _jarPath != null && !_busy;

  void _showSnack(String message, {bool isError = false}) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? scheme.errorContainer : scheme.primaryContainer,
        content: Text(
          message,
          style: TextStyle(
            color: isError ? scheme.onErrorContainer : scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _busy = true);
    try {
      Uint8List? fallbackBytes;
      if (_iconPath == null) {
        try {
          final bd = await rootBundle.load(AppConstants.bundledIconAsset);
          fallbackBytes = bd.buffer.asUint8List();
        } catch (_) {}
      }
      final name = _nameController.text.trim();
      await DesktopEntryService.createLauncher(
        displayName: name,
        jarSourcePath: _jarPath!,
        iconSourcePath: _iconPath,
        defaultIconBytes: fallbackBytes,
        category: _category,
        jvmArgs: _jvmArgsController.text.trim(),
        terminal: _terminal,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _showSnack('$name launcher created. Check your applications menu.');
      await _refreshInstalled();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      _showSnack(
        msg.startsWith('Exception: ') ? msg.substring(11) : msg,
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(InstalledLauncher item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove "${item.name}"?'),
        content: const Text(
          'This removes the desktop shortcut and its copied JAR and icon from ~/.local/share/javamaker.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await DesktopEntryService.deleteLauncher(item);
      if (!mounted) return;
      _showSnack('Removed ${item.name}.');
      await _refreshInstalled();
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to remove ${item.name}: $e', isError: true);
    }
  }

  Future<void> _launchInstalled(InstalledLauncher item) async {
    try {
      await DesktopEntryService.launchApp(item);
      if (!mounted) return;
      _showSnack('Launching ${item.name}...');
    } catch (e) {
      if (!mounted) return;
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGlass = widget.style == AppThemeStyle.fluidGlass;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        children: [
          if (isGlass) const _FluidGlassBackdrop(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  _buildHeader(scheme, isGlass),
                  const SizedBox(height: 14),
                  _buildTabBar(scheme, isGlass),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: _tab == 0
                            ? _buildCreateView(scheme, isGlass)
                            : _buildInstalledView(scheme, isGlass),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(ColorScheme scheme, bool isGlass) {
    return _GlassPanel(
      isGlass: isGlass,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              AppConstants.bundledIconAsset,
              width: 34,
              height: 34,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                ),
                Text(
                  'Desktop launcher studio',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                ),
              ],
            ),
          ),
          _JavaBadge(info: _javaInfo),
          const SizedBox(width: 8),
          _ThemeSwitcher(style: widget.style, onSelect: widget.onSelectStyle),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Settings & About',
            onPressed: () => showJavaMakerSettings(context, javaInfo: _javaInfo),
            icon: const Icon(Icons.settings_outlined, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(ColorScheme scheme, bool isGlass) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: _GlassPanel(
        isGlass: isGlass,
        radius: 12,
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Expanded(
              child: _SegmentButton(
                label: 'Create',
                icon: Icons.add_box_outlined,
                active: _tab == 0,
                isGlass: isGlass,
                onTap: () => setState(() => _tab = 0),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _SegmentButton(
                label: 'Installed (${_installed.length})',
                icon: Icons.apps_rounded,
                active: _tab == 1,
                isGlass: isGlass,
                onTap: () {
                  setState(() => _tab = 1);
                  _refreshInstalled();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateView(ColorScheme scheme, bool isGlass) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _GlassPanel(
          isGlass: isGlass,
          radius: 20,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Turn a JAR into a native desktop app',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Choose a .jar file, customize its name and icon, and JavaMaker installs a stable launcher in your Linux app menu.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Application name',
                  hintText: 'e.g. My Java Tool',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 14),
              _PickCard(
                title: 'Java archive (.jar)',
                subtitle: _jarSize != null && _jarSize!.isNotEmpty
                    ? 'Selected · $_jarSize'
                    : 'Click to browse for your executable .jar file',
                icon: Icons.archive_outlined,
                selectedLabel: _jarLabel,
                selectedPath: _jarPath,
                isGlass: isGlass,
                accent: const Color(0xFF38BDF8),
                onTap: _pickJar,
              ),
              const SizedBox(height: 12),
              _PickCard(
                title: 'Application icon (optional)',
                subtitle: _iconPath == null
                    ? 'Uses the built-in JavaMaker icon if left empty'
                    : 'Custom icon selected',
                icon: Icons.image_outlined,
                previewImagePath: _iconPath,
                selectedLabel: _iconLabel,
                selectedPath: _iconPath,
                isGlass: isGlass,
                accent: const Color(0xFFF59E0B),
                onTap: _pickIcon,
                onClear: _iconPath == null
                    ? null
                    : () => setState(() {
                          _iconPath = null;
                          _iconLabel = null;
                        }),
              ),
              const SizedBox(height: 14),
              _buildAdvancedSection(scheme, isGlass),
              const SizedBox(height: 20),
              _buildPrimaryAction(isGlass),
              const SizedBox(height: 12),
              Text(
                'Stored in ~/.local/share/javamaker · Desktop entry in ~/.local/share/applications',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdvancedSection(ColorScheme scheme, bool isGlass) {
    return Container(
      decoration: BoxDecoration(
        color: isGlass
            ? Colors.white.withValues(alpha: 0.04)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isGlass ? Colors.white.withValues(alpha: 0.13) : scheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _advancedOpen = !_advancedOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Advanced options',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Icon(
                    _advancedOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_advancedOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Menu category',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: AppConstants.categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _category = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _jvmArgsController,
                    decoration: const InputDecoration(
                      labelText: 'JVM flags (optional)',
                      hintText: 'e.g. -Xmx2G -Dsun.java2d.opengl=true',
                      prefixIcon: Icon(Icons.terminal_rounded),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Run in terminal'),
                    subtitle: const Text('Show console stdout/stderr when launching'),
                    value: _terminal,
                    onChanged: (v) => setState(() => _terminal = v),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPrimaryAction(bool isGlass) {
    final child = _busy
        ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
          )
        : const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.rocket_launch_rounded, size: 18),
              SizedBox(width: 8),
              Text(
                'Create desktop launcher',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
            ],
          );

    if (!isGlass) {
      return FilledButton(
        onPressed: _canSubmit ? _submit : null,
        child: child,
      );
    }

    return Opacity(
      opacity: _canSubmit ? 1.0 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xEB4CC2FF), Color(0xE02563EB)],
          ),
          border: Border.all(color: const Color(0x8CBAE6FD)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x520EA5E9),
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _canSubmit ? _submit : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: DefaultTextStyle(
                  style: const TextStyle(color: Colors.white),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstalledView(ColorScheme scheme, bool isGlass) {
    if (_installed.isEmpty) {
      return Center(
        child: _GlassPanel(
          isGlass: isGlass,
          radius: 20,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.apps_outage_rounded, size: 42, color: scheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'No launchers yet',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Create your first Java desktop entry from the Create tab.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = 0),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create launcher'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _installed.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final item = _installed[i];
        return _GlassPanel(
          isGlass: isGlass,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _LauncherIcon(iconPath: item.iconPath),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.category,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.basename(item.jarPath),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Launch ${item.name}',
                onPressed: () => _launchInstalled(item),
                icon: const Icon(Icons.play_arrow_rounded),
              ),
              IconButton(
                tooltip: 'Remove ${item.name}',
                onPressed: () => _confirmDelete(item),
                icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FluidGlassBackdrop extends StatelessWidget {
  const _FluidGlassBackdrop();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF070B14), Color(0xFF0B1326), Color(0xFF060912)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              left: -80,
              child: _GlowOrb(size: 380, color: const Color(0x5938BDF8)),
            ),
            Positioned(
              bottom: -140,
              right: -70,
              child: _GlowOrb(size: 400, color: const Color(0x47F59E0B)),
            ),
            Positioned(
              top: 220,
              right: 80,
              child: _GlowOrb(size: 280, color: const Color(0x406366F1)),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.isGlass,
    required this.radius,
    required this.padding,
    required this.child,
  });

  final bool isGlass;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: isGlass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.11),
                  Colors.white.withValues(alpha: 0.04),
                ],
              )
            : null,
        color: isGlass ? null : scheme.surface,
        border: Border.all(
          color: isGlass ? Colors.white.withValues(alpha: 0.17) : scheme.outlineVariant,
        ),
        boxShadow: isGlass
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: child,
    );

    if (!isGlass) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: box,
      ),
    );
  }
}

class _JavaBadge extends StatelessWidget {
  const _JavaBadge({required this.info});

  final JavaRuntimeInfo info;

  @override
  Widget build(BuildContext context) {
    final color = info.installed ? const Color(0xFF3CD48C) : const Color(0xFFF59E0B);
    return Tooltip(
      message: info.installed ? info.executablePath : 'Install OpenJDK to run JAR launchers',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              info.versionLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSwitcher extends StatelessWidget {
  const _ThemeSwitcher({required this.style, required this.onSelect});

  final AppThemeStyle style;
  final ValueChanged<AppThemeStyle> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget btn(AppThemeStyle val, IconData icon, String tip) {
      final active = style == val;
      return Tooltip(
        message: tip,
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: () => onSelect(val),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: active ? scheme.primary.withValues(alpha: 0.24) : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              icon,
              size: 16,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(AppThemeStyle.fluidGlass, Icons.water_drop_outlined, 'Fluid Glass'),
          btn(AppThemeStyle.dark, Icons.dark_mode_outlined, 'Dark'),
          btn(AppThemeStyle.light, Icons.light_mode_outlined, 'Light'),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.isGlass,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool isGlass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          color: active
              ? (isGlass ? Colors.white.withValues(alpha: 0.16) : scheme.primaryContainer)
              : Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? (isGlass ? Colors.white : scheme.onPrimaryContainer) : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? (isGlass ? Colors.white : scheme.onPrimaryContainer) : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selectedLabel,
    required this.selectedPath,
    required this.isGlass,
    required this.accent,
    required this.onTap,
    this.previewImagePath,
    this.onClear,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? previewImagePath;
  final String? selectedLabel;
  final String? selectedPath;
  final bool isGlass;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = selectedPath != null;

    Widget leading;
    if (previewImagePath != null &&
        !previewImagePath!.toLowerCase().endsWith('.svg') &&
        File(previewImagePath!).existsSync()) {
      leading = ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(previewImagePath!),
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(icon, color: accent),
        ),
      );
    } else {
      leading = Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: selected ? 0.2 : 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Icon(icon, color: accent),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: isGlass
              ? Colors.white.withValues(alpha: selected ? 0.08 : 0.045)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.6)
                : (isGlass ? Colors.white.withValues(alpha: 0.15) : scheme.outlineVariant),
          ),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  if (selected && selectedLabel != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      selectedLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: scheme.onSurface,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                tooltip: 'Clear selection',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded, size: 18),
              )
            else if (selected)
              Icon(Icons.check_circle_rounded, color: accent, size: 22)
            else
              Icon(Icons.folder_open_rounded, color: scheme.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }
}

class _LauncherIcon extends StatelessWidget {
  const _LauncherIcon({required this.iconPath});

  final String iconPath;

  @override
  Widget build(BuildContext context) {
    final canLoad = iconPath.isNotEmpty &&
        iconPath.startsWith('/') &&
        !iconPath.toLowerCase().endsWith('.svg') &&
        File(iconPath).existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: canLoad
          ? Image.file(
              File(iconPath),
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.asset(
                AppConstants.bundledIconAsset,
                width: 44,
                height: 44,
              ),
            )
          : Image.asset(
              AppConstants.bundledIconAsset,
              width: 44,
              height: 44,
            ),
    );
  }
}
