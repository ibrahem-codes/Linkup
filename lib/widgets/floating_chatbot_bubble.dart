import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/chatbot_screen.dart';
import 'bot_icon.dart';

class FloatingChatBotBubble extends StatefulWidget {
  const FloatingChatBotBubble({super.key});

  @override
  State<FloatingChatBotBubble> createState() => _FloatingChatBotBubbleState();
}

class _FloatingChatBotBubbleState extends State<FloatingChatBotBubble> {
  Offset? _position;
  static const String _prefsDxKey = 'chatbot_bubble_dx';
  static const String _prefsDyKey = 'chatbot_bubble_dy';

  @override
  void initState() {
    super.initState();
    _loadPosition();
  }

  Future<void> _loadPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dx = prefs.getDouble(_prefsDxKey);
      final dy = prefs.getDouble(_prefsDyKey);
      if (!mounted) return;
      if (dx != null && dy != null) {
        setState(() => _position = Offset(dx, dy));
      }
    } catch (_) {
      // ignore
    }
  }

  Future<void> _savePosition(Offset offset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefsDxKey, offset.dx);
      await prefs.setDouble(_prefsDyKey, offset.dy);
    } catch (_) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final initialPosition = _position ?? Offset(screenSize.width - 80, 110);

    Widget botIcon({required double size}) => BotIcon(size: size);

    return Positioned(
      left: initialPosition.dx.clamp(0.0, screenSize.width - 80),
      top: initialPosition.dy.clamp(0.0, screenSize.height - 200),
      child: Draggable(
        feedback: botIcon(size: 70),
        childWhenDragging: botIcon(size: 70),
        onDragEnd: (details) {
          final newPos = details.offset;
          setState(() {
            _position = newPos;
          });
          _savePosition(newPos);
        },
        child: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ChatBotScreen(),
              ),
            );
          },
          child: botIcon(size: 70),
        ),
      ),
    );
  }
}
