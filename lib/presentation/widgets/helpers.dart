import 'package:flutter/material.dart';

import '../../core/design/app_icons.dart';
import '../../core/design/tokens.dart';
import 'buttons.dart';

void showToast(BuildContext context, String message, {bool error = false}) {
  final c = context.colors;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(error ? AppIcons.warning : AppIcons.check,
                size: 18, color: error ? c.error : c.success),
            const SizedBox(width: Space.m),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
      actions: [
        Row(
          children: [
            Expanded(
              child: ClButton(
                label: 'Cancel',
                kind: ClButtonKind.secondary,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: ClButton(
                label: confirmLabel,
                kind: destructive ? ClButtonKind.destructive : ClButtonKind.primary,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Standard route with the app's page transition.
Route<T> appRoute<T>(Widget page) => MaterialPageRoute<T>(builder: (_) => page);

/// Standard scrollable page body with 20px gutters.
class PagePadding extends StatelessWidget {
  const PagePadding({super.key, required this.child, this.top = 0});
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(Space.screenH, top, Space.screenH, 0),
        child: child,
      );
}
