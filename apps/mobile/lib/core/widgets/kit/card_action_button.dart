import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// The one obvious action on a card (Blinkit / Zepto style): a compact white
/// button with a brand-colour outline, a slightly thicker bottom edge for a
/// raised look, and a bold, letter-spaced brand-colour label.
///
/// [onPressed] null = disabled. [busy] shows a small spinner and ignores taps.
/// The label never wraps: it scales down to fit instead.
class CardActionButton extends StatefulWidget {
  const CardActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  /// Slightly tighter padding and the chip font, for dense rows.
  final bool small;

  static const double minHeight = 40;
  static const double minWidth = 64;
  static const double _radius = 12;
  static const double _edge = 1.5;
  static const double _bottomEdge = 3.5;
  static const double _pressedBottomEdge = 1.5;
  static const double _pressedShift = 2;
  static const double disabledOpacity = 0.55;

  @override
  State<CardActionButton> createState() => _CardActionButtonState();
}

class _CardActionButtonState extends State<CardActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final onPressed = widget.onPressed;
    final icon = widget.icon;
    final busy = widget.busy;
    final small = widget.small;
    final enabled = onPressed != null && !busy;
    final color = AppColors.violet;
    final pressed = _pressed && enabled;
    final fontSize = small ? AppFont.chip : AppFont.cardTitle;
    const edge = CardActionButton._edge;
    final button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CardActionButton.minHeight,
          minWidth: CardActionButton.minWidth,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          transform: Matrix4.translationValues(
            0,
            pressed ? CardActionButton._pressedShift : 0,
            0,
          ),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(CardActionButton._radius),
          ),
          padding: EdgeInsets.fromLTRB(
            edge,
            edge,
            edge,
            pressed
                ? CardActionButton._pressedBottomEdge
                : CardActionButton._bottomEdge,
          ),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              CardActionButton._radius - edge,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              onHighlightChanged: (v) {
                if (mounted && _pressed != v) setState(() => _pressed = v);
              },
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: small ? 12 : 16,
                  vertical: 6,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: color,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (icon != null) ...[
                              Icon(icon, size: 18, color: color),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w800,
                                    fontSize: fontSize,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return onPressed == null
        ? Opacity(opacity: CardActionButton.disabledOpacity, child: button)
        : button;
  }
}
