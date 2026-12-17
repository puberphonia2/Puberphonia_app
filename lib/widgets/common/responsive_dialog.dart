import 'package:flutter/material.dart';

/// Reusable responsive dialog container that automatically adapts to screen width & height.
/// Prevents horizontal/vertical overflow on small phones while maintaining an attractive
/// card-like appearance on tablets and desktop windows.
class ResponsiveDialog extends StatelessWidget {
  final Widget title;
  final Widget content;
  final List<Widget>? actions;
  final double maxWidth;
  final IconData? icon;

  const ResponsiveDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions,
    this.maxWidth = 600,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    final dialogWidth = media.size.width > maxWidth ? maxWidth : media.size.width * 0.92;
    final maxDialogHeight = media.size.height * 0.88;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 16.0 : 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row
              Row(
                children: [
                  if (icon != null) ...[
                    CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      child: Icon(icon, color: colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: DefaultTextStyle(
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold) ??
                          const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      child: title,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const Divider(height: 20),

              // Scrollable Content Area
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: content,
                ),
              ),

              // Action Buttons Row/Wrap
              if (actions != null && actions!.isNotEmpty) ...[
                const Divider(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
