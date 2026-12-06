import 'package:html2apk_core/html2apk_core.dart';
import 'package:test/test.dart';

ProjectManifest urlApp(WebViewSettings webView) => ProjectManifest(
      id: newProjectId(),
      name: 'Shop',
      source: const ProjectSource.url('https://example.com/'),
      android: const AndroidSettings(applicationId: 'com.example.shop'),
      webView: webView,
    );

List<String> errors(ProjectManifest m) =>
    validateManifest(m).where((i) => i.severity == IssueSeverity.error).map((i) => i.field).toList();

void main() {
  test('new and older projects send no extra page to the browser', () {
    expect(const WebViewSettings().openInBrowser, isEmpty);
    final legacy = const WebViewSettings().toJson()..remove('openInBrowser');
    expect(WebViewSettings.fromJson(legacy).openInBrowser, isEmpty);
  });

  test('the choice survives saving and reaches the app', () {
    const w = WebViewSettings(openInBrowser: ['https://example.com/login', 'sso.example.net']);
    expect(WebViewSettings.fromJson(w.toJson()).openInBrowser, w.openInBrowser);
    expect(AndroidGenerator.runtimeConfig(urlApp(w))['openInBrowser'], w.openInBrowser);
    expect(errors(urlApp(w)), isEmpty);
  });

  test('only hosts and https addresses are accepted', () {
    for (final bad in ['http://example.com/login', 'javascript:alert(1)', 'not a host', 'https:///login']) {
      expect(isLoginLinkRule(bad), isFalse, reason: bad);
      expect(errors(urlApp(WebViewSettings(openInBrowser: [bad]))), ['webView.openInBrowser'], reason: bad);
    }
    expect(errors(urlApp(WebViewSettings(openInBrowser: List.generate(21, (i) => 'h$i.example.com')))),
        ['webView.openInBrowser']);
  });
}
