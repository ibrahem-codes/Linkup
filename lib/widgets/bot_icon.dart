import 'package:flutter/material.dart';

class BotIcon extends StatelessWidget {
  final double size;

  /// Kept for backwards-compatibility with callers.
  /// The lock/tape overlay was removed by request.
  final bool showTapeWhenLocked;

  const BotIcon({
    super.key,
    required this.size,
    this.showTapeWhenLocked = true,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/GptImage_Nero_AI_Background_Remover (1).png',
        fit: BoxFit.contain,
      ),
    );
  }
}

