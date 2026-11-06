import 'package:flutter/material.dart';

/// Gives form dialogs a phone-safe width and scrollable body.
class ResponsiveDialogBody extends StatelessWidget {
  const ResponsiveDialogBody({
    required this.child,
    this.maxWidth = 560,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: maxWidth,
      maxHeight: MediaQuery.sizeOf(context).height,
    ),
    child: SizedBox(
      width: double.maxFinite,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: child,
      ),
    ),
  );
}
