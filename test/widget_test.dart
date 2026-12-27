import 'package:flutter_test/flutter_test.dart';
import 'package:javamaker/main.dart';
import 'package:javamaker/services/desktop_entry_service.dart';

void main() {
  group('DesktopEntryService helpers', () {
    test('slug normalizes names cleanly', () {
      expect(DesktopEntryService.slug('My Cool Tool!'), 'my-cool-tool');
      expect(DesktopEntryService.slug('   '), 'app');
    });

    test('suggestAppNameFromJar strips extension and version suffix', () {
      expect(
        DesktopEntryService.suggestAppNameFromJar('/tmp/my_cool_app-1.2.3.jar'),
        'My Cool App',
      );
      expect(
        DesktopEntryService.suggestAppNameFromJar('/tmp/minecraft-launcher.jar'),
        'Minecraft Launcher',
      );
    });

    test('tokenizeArgs preserves quoted values', () {
      expect(
        DesktopEntryService.tokenizeArgs('-Xmx2G -Dname="My App" -Dflag'),
        ['-Xmx2G', '-Dname=My App', '-Dflag'],
      );
    });

    test('shellQuote handles single quotes', () {
      expect(DesktopEntryService.shellQuote("/home/u/a'b.jar"), "'/home/u/a'\\''b.jar'");
    });

    test('formatDesktopFile emits valid Freedesktop entry', () {
      final out = DesktopEntryService.formatDesktopFile(
        name: 'Cool App',
        javaExecutable: '/usr/bin/java',
        jarDestPath: '/home/u/.local/share/javamaker/jars/cool-app.jar',
        iconDestPath: '/home/u/.local/share/javamaker/icons/cool-app.png',
        category: 'Development',
        jvmArgs: '-Xmx2G',
        terminal: true,
      );
      expect(out, contains('[Desktop Entry]'));
      expect(out, contains('Name=Cool App'));
      expect(out, contains("Exec='/usr/bin/java' '-Xmx2G' -jar '/home/u/.local/share/javamaker/jars/cool-app.jar'"));
      expect(out, contains('Terminal=true'));
      expect(out, contains('Categories=Development;Utility;'));
    });
  });

  testWidgets('JavaMaker renders Create and Installed tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const JavaMakerApp(runStartupChecks: false));
    expect(find.text('JavaMaker'), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(find.textContaining('Installed'), findsOneWidget);
    expect(find.text('Create desktop launcher'), findsOneWidget);
  });
}
