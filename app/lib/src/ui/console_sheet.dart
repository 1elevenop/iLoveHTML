import 'package:flutter/material.dart';

import 'brutal.dart';
import 'console_prompt.dart';
import 'l10n.dart';
import 'theme.dart';

/// The preview's console: every message, and a button that copies the
/// problems as a prompt for an AI assistant when there are any.
class ConsoleSheet extends StatelessWidget {
  const ConsoleSheet({super.key, required this.entries, this.onCopyPrompt});

  final List<ConsoleEntry> entries;

  /// Null hides the button.
  final VoidCallback? onCopyPrompt;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (c, scroll) => entries.isEmpty
          ? Center(child: Text(context.l10n.noConsoleMessages))
          : ListView.separated(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: entries.length + 1,
              separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
              itemBuilder: (c, i) {
                if (i == 0) {
                  if (onCopyPrompt == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BrutalButton(
                      label: context.l10n.copyAsAiPrompt,
                      icon: Icons.copy,
                      onPressed: onCopyPrompt,
                      expand: true,
                    ),
                  );
                }
                final e = entries[i - 1];
                final scheme = Theme.of(c).colorScheme;
                final (icon, color) = switch (e.kind) {
                  'error' || 'http' => (Icons.error_outline, scheme.error),
                  'missing' => (Icons.broken_image_outlined, scheme.error),
                  'warn' => (Icons.warning_amber, scheme.tertiary),
                  'blocked' => (Icons.open_in_new, scheme.secondary),
                  _ => (Icons.chevron_right, scheme.onSurfaceVariant),
                };
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(icon, color: color, size: 20),
                  title: SelectableText(e.text, style: monoStyle(c, size: 12)),
                );
              },
            ),
    );
  }
}
