import '../security/url_policy.dart';
import 'manifest.dart';

enum IssueSeverity { error, warning }

class ValidationIssue {
  const ValidationIssue(this.field, this.message, [this.severity = IssueSeverity.error]);

  final String field;
  final String message;
  final IssueSeverity severity;

  @override
  String toString() => '${severity.name}: $field: $message';
}

const _javaKeywords = {
  'abstract', 'assert', 'boolean', 'break', 'byte', 'case', 'catch', 'char', 'class', 'const', //
  'continue', 'default', 'do', 'double', 'else', 'enum', 'extends', 'final', 'finally', 'float',
  'for', 'goto', 'if', 'implements', 'import', 'instanceof', 'int', 'interface', 'long', 'native',
  'new', 'package', 'private', 'protected', 'public', 'return', 'short', 'static', 'strictfp',
  'super', 'switch', 'synchronized', 'this', 'throw', 'throws', 'transient', 'try', 'void',
  'volatile', 'while', 'true', 'false', 'null',
};

final _segment = RegExp(r'^[A-Za-z][A-Za-z0-9_]*$');

/// Returns null when [id] is a valid Android application ID, otherwise the reason.
String? validateApplicationId(String id) {
  if (id.isEmpty) return 'Application ID is required';
  if (id.length > 150) return 'Application ID is too long (max 150 characters)';
  final parts = id.split('.');
  if (parts.length < 2) return 'Application ID needs at least two segments, e.g. com.example.app';
  for (final part in parts) {
    if (!_segment.hasMatch(part)) {
      return 'Segment "$part" must start with a letter and contain only letters, digits or _';
    }
    if (_javaKeywords.contains(part)) return 'Segment "$part" is a reserved Java keyword';
  }
  return null;
}

/// Permissions a project may request explicitly. Anything else in a
/// (possibly imported) project.json is rejected, so a project file cannot
/// silently give a generated app access to SMS, contacts and the like.
/// INTERNET is also added automatically for URL apps.
const supportedPermissions = {
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.VIBRATE',
};

/// Error for a gallery folder name (one folder, no path), or null when valid.
String? galleryFolderError(String s) {
  if (s.trim().isEmpty || s.trim() != s) return 'Must not be empty or start/end with spaces';
  if (s.length > 60) return 'At most 60 characters';
  if (RegExp(r'[\\/:*?"<>|\x00-\x1f]').hasMatch(s) || s.startsWith('.')) {
    return r'Must not contain \ / : * ? " < > | or start with a dot';
  }
  return null;
}

/// Android package names such as com.whatsapp.
bool isPackageName(String s) => RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$').hasMatch(s) && s.length <= 255;

bool isHexColor(String s) => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(s);

/// Highest versionCode accepted by Google Play.
const maxVersionCode = 2100000000;

List<ValidationIssue> validateManifest(ProjectManifest m) {
  final issues = <ValidationIssue>[];
  if (m.name.trim().isEmpty) issues.add(const ValidationIssue('name', 'App name is required'));
  if (m.name.length > 50) {
    issues.add(const ValidationIssue('name', 'App name longer than 50 characters may be truncated',
        IssueSeverity.warning));
  }
  final idError = validateApplicationId(m.android.applicationId);
  if (idError != null) issues.add(ValidationIssue('android.applicationId', idError));
  if (m.android.versionCode < 1 || m.android.versionCode > maxVersionCode) {
    issues.add(const ValidationIssue('android.versionCode', 'Must be between 1 and $maxVersionCode'));
  }
  final vn = m.android.versionName;
  if (vn.trim().isEmpty || vn.length > 100 || vn.contains(RegExp(r'[\x00-\x1f]'))) {
    issues.add(const ValidationIssue('android.versionName', 'Must be 1-100 printable characters'));
  }
  switch (m.source.type) {
    case SourceType.local:
      final e = m.source.entry;
      if (e.isEmpty || e.startsWith('/') || e.contains('\\') || e.split('/').contains('..')) {
        issues.add(const ValidationIssue('source.entry', 'Entry must be a relative path inside source/'));
      } else if (!RegExp(r'\.html?$', caseSensitive: false).hasMatch(e)) {
        issues.add(const ValidationIssue('source.entry', 'Entry should be an .html file', IssueSeverity.warning));
      }
    case SourceType.url:
      final urlError = validateRemoteUrl(m.source.entry);
      if (urlError != null) issues.add(ValidationIssue('source.entry', urlError));
  }
  for (final host in m.webView.allowedHosts) {
    if (!RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$').hasMatch(host)) {
      issues.add(ValidationIssue('webView.allowedHosts', 'Invalid host "$host"'));
    }
  }
  if (m.webView.openInBrowser.length > 20) {
    issues.add(const ValidationIssue('webView.openInBrowser', 'At most 20 sign-in pages can open in the browser'));
  }
  for (final entry in m.webView.openInBrowser) {
    if (!isLoginLinkRule(entry)) {
      issues.add(ValidationIssue('webView.openInBrowser', 'Use a host or an https:// address, not "$entry"'));
    }
  }
  for (final host in m.webView.bridgeHosts) {
    if (!m.webView.allowedHosts.contains(host)) {
      issues.add(ValidationIssue('webView.bridgeHosts', '"$host" is not one of the sites that open inside the app'));
    }
  }
  for (final perm in m.permissions) {
    if (!supportedPermissions.contains(perm)) {
      issues.add(ValidationIssue('permissions', '"$perm" is not a permission iLoveHTML apps can request'));
    }
  }
  final a = m.appearance;
  for (final (field, value) in [
    ('appearance.statusBarColor', a.statusBarColor),
    ('appearance.navigationBarColor', a.navigationBarColor),
    ('appearance.splashBackgroundColor', a.splashBackgroundColor),
  ]) {
    if (!isHexColor(value)) issues.add(ValidationIssue(field, 'Use a colour like #1A73E8'));
  }
  final offline = m.offlineFallbackPage;
  if (offline != null &&
      (offline.isEmpty || offline.startsWith('/') || offline.contains('\\') || offline.split('/').contains('..') ||
          !RegExp(r'\.html?$', caseSensitive: false).hasMatch(offline))) {
    issues.add(const ValidationIssue('offline.fallbackPage', 'Must be an .html file inside source/'));
  }
  final ua = m.webView.userAgentSuffix;
  if (ua != null && (ua.length > 200 || ua.contains(RegExp(r'[\x00-\x1f]')))) {
    issues.add(const ValidationIssue('webView.userAgentSuffix', 'Must be at most 200 printable characters'));
  }
  final folder = m.webView.galleryFolder;
  final folderError = folder == null ? null : galleryFolderError(folder);
  if (folderError != null) issues.add(ValidationIssue('webView.galleryFolder', folderError));
  final target = m.webView.shareTarget;
  if (target != null && !isPackageName(target)) {
    issues.add(const ValidationIssue('webView.shareTarget', 'Must be an Android package name like com.whatsapp'));
  }
  if (m.shortcuts.length > maxShortcuts) {
    issues.add(const ValidationIssue('shortcuts', 'At most $maxShortcuts shortcuts'));
  }
  final seen = <String>{};
  for (final s in m.shortcuts) {
    final label = s.label.trim();
    if (label.isEmpty || label.length > maxShortcutLabelLength || label.contains(RegExp(r'[\x00-\x1f]'))) {
      issues.add(ValidationIssue('shortcuts', 'Shortcut name must be 1-$maxShortcutLabelLength printable characters'));
    }
    final error = shortcutPageError(m.source.type, s.page);
    if (error != null) issues.add(ValidationIssue('shortcuts', '"${s.page}": $error'));
    if (!seen.add(s.page)) issues.add(ValidationIssue('shortcuts', '"${s.page}" is used by two shortcuts'));
  }
  return issues;
}

/// The file part of a local shortcut page, without `?query` and `#hash`.
String shortcutFilePath(String page) => page.split(RegExp(r'[?#]')).first;

/// Checks a shortcut target; null when it is fine. URL projects must point
/// at the same site, which the app checks again when the shortcut is opened.
String? shortcutPageError(SourceType type, String page) {
  if (page.isEmpty || page.length > 500 || page.contains(RegExp(r'[\x00-\x20\\]'))) {
    return 'Use a page path without spaces';
  }
  switch (type) {
    case SourceType.local:
      final file = shortcutFilePath(page);
      if (file.isEmpty || file.startsWith('/') || file.contains(':') || file.split('/').contains('..')) {
        return 'Must be a page inside source/, e.g. cart.html';
      }
    case SourceType.url:
      if (page.startsWith('https://')) return validateRemoteUrl(page);
      if (!page.startsWith('/') || page.startsWith('//')) return 'Use a path like /cart or a full https:// address';
  }
  return null;
}

final _loginHost = RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$');

/// An `openInBrowser` entry: a host (`login.example.com`) or an https URL
/// (`https://example.com/login`). Mirrors LoginLinks.parseRule in the template.
bool isLoginLinkRule(String entry) {
  final e = entry.trim().toLowerCase();
  if (e.isEmpty || e.length > 500) return false;
  if (!e.contains('://')) return _loginHost.hasMatch(e);
  if (!e.startsWith('https://')) return false;
  final host = e.substring('https://'.length).split(RegExp(r'[/?#]')).first;
  return _loginHost.hasMatch(host);
}
