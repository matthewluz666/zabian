import 'package:flutter/material.dart';
import '../../core/theme.dart';

class HoloButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final bool isActive;
  final bool isRound;

  const HoloButton({
    super.key,
    required this.child,
    this.onPressed,
    this.color,
    this.size = 56,
    this.isActive = false,
    this.isRound = true,
  });

  @override
  State<HoloButton> createState() => _HoloButtonState();
}

class _HoloButtonState extends State<HoloButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.93).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Color get _color => widget.color ?? ZabianTheme.nebulaPurple;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) {
        _ctrl.reverse();
        widget.onPressed?.call();
      },
      onTapCancel: () => _ctrl.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: widget.isRound ? widget.size : null,
          height: widget.isRound ? widget.size : null,
          padding: widget.isRound
              ? null
              : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            shape: widget.isRound ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isRound ? null : BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: widget.isActive
                  ? [_color, _color.withOpacity(0.7)]
                  : [_color.withOpacity(0.2), _color.withOpacity(0.1)],
            ),
            border: Border.all(
              color: _color.withOpacity(widget.isActive ? 0.9 : 0.5),
              width: 1.5,
            ),
            boxShadow: widget.isActive
                ? [
                    BoxShadow(
                      color: _color.withOpacity(0.5),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ]
                : [],
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}
