import 'package:flutter/material.dart';

class AppColors {
  static const navy = Color(0xFF0A092D);
  static const card = Color(0xFF2E3056);
  static const elevated = Color(0xFF202247);
  static const blue = Color(0xFF4255FF);
  static const yellow = Color(0xFFFFCD1F);
  static const mint = Color(0xFF23D9A5);
  static const text = Color(0xFFF4F4FC);
  static const muted = Color(0xFFA7A9C4);
  static const outline = Color(0xFF45486F);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.blue,
    secondary: AppColors.yellow,
    surface: AppColors.card,
    error: Color(0xFFFF6B81),
    onPrimary: Colors.white,
    onSecondary: AppColors.navy,
    onSurface: AppColors.text,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.navy,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: AppColors.text,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.elevated,
      hintStyle: const TextStyle(color: AppColors.muted),
      labelStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    dividerColor: AppColors.outline,
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.card,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
  );
}

class AppText extends StatelessWidget {
  const AppText(
    this.value, {
    super.key,
    this.style,
    this.maxLines = 2,
    this.textAlign,
    this.softWrap = true,
  });

  final String value;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;
  final bool softWrap;

  @override
  Widget build(BuildContext context) => Text(
        value,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        softWrap: softWrap,
      );
}

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 18),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: AppText(label,
              maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: outlined
          ? OutlinedButton(onPressed: onPressed, child: child)
          : FilledButton(onPressed: onPressed, child: child),
    );
  }
}

/// Shows a single-field text input dialog and disposes its controller when the
/// dialog route is unmounted after its exit animation finishes.
Future<String?> showTextPromptDialog(
  BuildContext context, {
  required String title,
  required String labelText,
  required String confirmLabel,
  int maxLength = 48,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPromptDialog(
      title: title,
      labelText: labelText,
      confirmLabel: confirmLabel,
      maxLength: maxLength,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.labelText,
    required this.confirmLabel,
    required this.maxLength,
  });

  final String title;
  final String labelText;
  final String confirmLabel;
  final int maxLength;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: AppText(widget.title, maxLines: 1),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: widget.labelText),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const AppText('Cancel', maxLines: 1),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: AppText(widget.confirmLabel, maxLines: 1),
        ),
      ],
    );
  }
}

class GeminiErrorCard extends StatelessWidget {
  const GeminiErrorCard({
    super.key,
    required this.message,
    required this.onOpenSettings,
  });

  final String message;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF4A2737),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SelectableText(message),
              if (message.contains('Settings')) ...<Widget>[
                const SizedBox(height: 8),
                AppButton(
                  label: 'Open Settings',
                  icon: Icons.settings_rounded,
                  onPressed: onOpenSettings,
                  outlined: true,
                ),
              ],
            ],
          ),
        ),
      );
}
