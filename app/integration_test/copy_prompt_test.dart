// On-device check of "Copy as AI prompt": a broken page is previewed in the
// real WebView, and the prompt is read back from the clipboard.
//
//   flutter test integration_test/copy_prompt_test.dart -d emulator-5554
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html2apk_app/l10n/gen/app_localizations.dart';
import 'package:html2apk_app/src/app_controller.dart';
import 'package:html2apk_app/src/engine/on_device_engine.dart';
import 'package:html2apk_app/src/ui/preview_screen.dart';
import 'package:html2apk_app/src/ui/theme.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _brokenPage = '''
<!doctype html><meta charset="utf-8"><h1>broken</h1>
<img src="logo.png?SECRET">
<script>console.log('just a log'); console.warn('careful'); notDefined();</script>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('copies the preview problems as a prompt', (tester) async {
    final support = await getApplicationSupportDirectory();
    final tmp = Directory(p.join(support.path, '_e2e_prompt_${DateTime.now().millisecondsSinceEpoch}'))
      ..createSync(recursive: true);
    addTearDown(() => tmp.deleteSync(recursive: true));
    final page = File(p.join(tmp.path, 'index.html'))..writeAsStringSync(_brokenPage);
    final controller = AppController(workspaceDir: p.join(tmp.path, 'ws'), engine: OnDeviceBuildEngine());
    final report = await controller.importFiles([page.path], 'Broken', 'com.html2apk.broken');

    await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PreviewScreen(project: report.project)));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.tap(find.byTooltip('Console and issues'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy as AI prompt'));
    await tester.pumpAndSettle();

    expect(find.text('Copied. Paste it into your AI assistant.'), findsOneWidget);
    final prompt = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    debugPrint('E2E prompt:\n$prompt');
    expect(prompt, contains('Page open when copied: /index.html ('));
    expect(prompt, contains('notDefined is not defined'));
    expect(prompt, contains('> [missing file] logo.png'));
    expect(prompt, contains('> [warning] careful'));
    expect(prompt, isNot(contains('HTTP 404')));
    expect(prompt, isNot(contains('just a log')));
    expect(prompt, isNot(contains('SECRET')));
    expect(prompt, isNot(contains('127.0.0.1')));
  });
}
