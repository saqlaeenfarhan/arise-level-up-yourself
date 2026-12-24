import 'package:flutter/material.dart';

import '../theme/system_theme.dart';

/// Solo Leveling holographic HUD frame with glowing corner brackets and subtle inner aura.
class SystemFrame extends StatelessWidget {
  const SystemFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.accentColor,
    this.isAlert = false,
    this.elevated = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? accentColor;
  final bool isAlert;
  final bool elevated;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final accent = isAlert ? hud.danger : (accentColor ?? hud.primary);
    final bg = elevated ? hud.surfaceElevated : hud.surface;

    Widget content = CustomPaint(
      painter: _CornerBracketPainter(
        color: accent,
        borderColor: isAlert
            ? hud.danger.withValues(alpha: 0.65)
            : accent.withValues(alpha: 0.28),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              bg.withValues(alpha: 0.96),
              Color.alphaBlend(
                accent.withValues(alpha: isAlert ? 0.10 : 0.045),
                bg,
              ),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: isAlert ? 0.22 : 0.08),
              blurRadius: isAlert ? 16 : 10,
              spreadRadius: 0,
            ),
          ],
        ),
        padding: padding,
        child: child,
      ),
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          splashColor: accent.withValues(alpha: 0.14),
          highlightColor: accent.withValues(alpha: 0.07),
          child: content,
        ),
      );
    }

    if (margin != null) {
      return Padding(padding: margin!, child: content);
    }
    return content;
  }
}

class _CornerBracketPainter extends CustomPainter {
  const _CornerBracketPainter({
    required this.color,
    required this.borderColor,
  });

  final Color color;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    final bracketPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.square;

    const len = 12.0;
    const inset = 1.0;

    // Top-left bracket
    canvas.drawLine(
      const Offset(inset, len),
      const Offset(inset, inset),
      bracketPaint,
    );
    canvas.drawLine(
      const Offset(inset, inset),
      const Offset(len, inset),
      bracketPaint,
    );

    // Top-right bracket
    canvas.drawLine(
      Offset(size.width - len, inset),
      Offset(size.width - inset, inset),
      bracketPaint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset),
      Offset(size.width - inset, len),
      bracketPaint,
    );

    // Bottom-left bracket
    canvas.drawLine(
      Offset(inset, size.height - len),
      Offset(inset, size.height - inset),
      bracketPaint,
    );
    canvas.drawLine(
      Offset(inset, size.height - inset),
      Offset(len, size.height - inset),
      bracketPaint,
    );

    // Bottom-right bracket
    canvas.drawLine(
      Offset(size.width - len, size.height - inset),
      Offset(size.width - inset, size.height - inset),
      bracketPaint,
    );
    canvas.drawLine(
      Offset(size.width - inset, size.height - len),
      Offset(size.width - inset, size.height - inset),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.borderColor != borderColor;
  }
}

/// Crisp uppercase section header with a neon indicator bar.
class SystemSectionHeader extends StatelessWidget {
  const SystemSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.accentColor,
  });

  final String title;
  final Widget? trailing;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final hud = context.hud;
    final color = accentColor ?? hud.primary;
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.7),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: hud.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
