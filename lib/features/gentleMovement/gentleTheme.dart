import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/appFonts.dart';
import 'gentleMovementCatalog.dart';

/// Brand book tokens used by Gentle Movement (the app-wide theme still uses older values).
class GmColors {
  static const cotton = Color(0xFFF5EFE3);
  static const card = Color(0xFFFBF7F0);
  static const border = Color(0xFFE7DDCF);
  static const plum = Color(0xFF6E4A55);
  static const rose = Color(0xFFC17A82);
  static const rosewater = Color(0xFFEBD7D6);
  /// Brand Terracotta #A85A44 is 4.35:1 on cotton; this shade passes 4.5:1 for text (5.0:1).
  static const terracotta = Color(0xFF9A5240);
  static const saffron = Color(0xFFC8893A);
  static const saffronSoft = Color(0xFFF7ECDC);
  static const walnut = Color(0xFF2A211E);
  static const muted = Color(0xFF6B5F5D);
}

class GmMotion {
  static const quick = Duration(milliseconds: 200);
  static const standard = Duration(milliseconds: 400);
  static const breath = Duration(seconds: 4);
  static const seed = Duration(milliseconds: 2400);
}

bool _isRtl(BuildContext context) =>
    const {'fa', 'ps'}.contains(Localizations.localeOf(context).languageCode);

/// App fonts (Yaldevi / Vazirmatn) for every text in the feature, buttons and chips included.
/// shortcut: local to Gentle Movement; drop once the app-wide theme moves to the brand fonts.
Widget gmTheme(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  final font = _isRtl(context) ? AppFonts.dari : AppFonts.english;
  return Theme(
    data: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: font)),
    child: DefaultTextStyle.merge(style: TextStyle(fontFamily: font), child: child),
  );
}

/// Persian digits (۰-۹) in Dari and Pashto.
String gmDigits(BuildContext context, String s) => _isRtl(context)
    ? s.replaceAllMapped(RegExp('[0-9]'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)])
    : s;

const _safetyKey = 'gm_safety_level';

Future<SafetyLevel?> loadSafetyLevel() async {
  final i = (await SharedPreferences.getInstance()).getInt(_safetyKey);
  return i == null ? null : SafetyLevel.values[i];
}

Future<void> saveSafetyLevel(SafetyLevel level) async =>
    (await SharedPreferences.getInstance()).setInt(_safetyKey, level.index);

/// Pomegranate seed: done (plum), now (rose, glowing), next (rosewater).
class Seed extends StatelessWidget {
  final Color color;
  final double size;
  const Seed({super.key, required this.color, this.size = 14});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(size, size * 14 / 12),
        painter: _SeedPainter(color),
      );
}

class _SeedPainter extends CustomPainter {
  final Color color;
  _SeedPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 12;
    final p = Path()
      ..moveTo(6 * s, 1 * s)
      ..cubicTo(9 * s, 4.5 * s, 10.5 * s, 7.5 * s, 9 * s, 10.5 * s)
      ..cubicTo(8 * s, 12.5 * s, 4 * s, 12.5 * s, 3 * s, 10.5 * s)
      ..cubicTo(1.5 * s, 7.5 * s, 3 * s, 4.5 * s, 6 * s, 1 * s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SeedPainter old) => old.color != color;
}

/// Primary plum button, 52 dp tall.
class GmButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  const GmButton({super.key, required this.label, this.onPressed, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const size = Size.fromHeight(52);
    return outlined
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              shape: shape,
              foregroundColor: GmColors.plum,
              side: const BorderSide(color: GmColors.plum),
            ),
            child: Text(label),
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: size,
              shape: shape,
              backgroundColor: GmColors.plum,
            ),
            child: Text(label),
          );
  }
}
