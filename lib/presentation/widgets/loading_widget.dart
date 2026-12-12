// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class LoadingWidget extends StatelessWidget {
  const LoadingWidget({
    super.key,
    this.label = 'Loading',
    this.compact = false,
  });

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator.adaptive(
            strokeWidth: 2,
            semanticsLabel: label,
          ),
        )
      : Center(
          child: CircularProgressIndicator.adaptive(semanticsLabel: label),
        );
}
