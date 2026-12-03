import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';

/// 누르면 살짝 줄어드는 터치 래퍼
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.95, this.haptic = true});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onLongPress: widget.onLongPress,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class GradientAvatar extends StatelessWidget {
  final UserLite user;
  final double size;
  final bool ring;
  final bool active;
  const GradientAvatar(this.user, {super.key, this.size = 40, this.ring = false, this.active = true});

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: user.colors)),
      alignment: Alignment.center,
      child: Text(user.initial, style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w900, color: Colors.black.withValues(alpha: 0.78))),
    );
    if (!ring) return inner;
    final pad = size * 0.07;
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: active ? AppGradients.ring : null,
        color: active ? null : AppColors.surface3,
      ),
      child: Container(
        padding: EdgeInsets.all(pad * 0.8),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.bg),
        child: inner,
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;
  final double fontSize;
  const Tag(this.text, {super.key, this.color = AppColors.sub, this.icon, this.filled = false, this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * 0.75, vertical: fontSize * 0.32),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: fontSize + 2, color: filled ? Colors.black : color), SizedBox(width: fontSize * 0.3)],
        Text(text, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, color: filled ? Colors.black : color, height: 1.2)),
      ]),
    );
  }
}

class PartTag extends StatelessWidget {
  final BodyPart part;
  final double fontSize;
  const PartTag(this.part, {super.key, this.fontSize = 11});

  @override
  Widget build(BuildContext context) => Tag(part.label, color: part.color, fontSize: fontSize);
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color color;
  final Color textColor;
  final double height;
  final bool outlined;
  const PrimaryButton(
    this.label, {
    super.key,
    this.icon,
    this.onTap,
    this.gradient,
    this.color = AppColors.lime,
    this.textColor = Colors.black,
    this.height = 56,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = outlined ? color : textColor;
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: outlined ? null : gradient,
          color: outlined ? Colors.transparent : (gradient == null ? color : null),
          border: outlined ? Border.all(color: color.withValues(alpha: 0.5), width: 1.5) : null,
          borderRadius: BorderRadius.circular(height / 2.6),
          boxShadow: outlined || onTap == null
              ? null
              : [BoxShadow(color: (gradient?.colors.first ?? color).withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8))],
        ),
        alignment: Alignment.center,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: fg, size: 22), const SizedBox(width: 8)],
          Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg, letterSpacing: -0.2)),
        ]),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(20, 28, 20, 12)});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(child: Text(title, style: AppText.h2)),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(action!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.sub)),
          ),
      ]),
    );
  }
}

class Card2 extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final VoidCallback? onTap;
  const Card2({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color = AppColors.surface, this.radius = 24, this.onTap});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), border: Border.all(color: Colors.white.withValues(alpha: 0.04))),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, scale: 0.98, child: box);
  }
}

/// 둥근 아이콘 버튼
class RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color color;
  final Color bg;
  final Widget? badge;
  const RoundIcon(this.icon, {super.key, this.onTap, this.size = 44, this.color = AppColors.text, this.bg = AppColors.surface, this.badge});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, color: color, size: size * 0.5),
        ),
        if (badge != null) Positioned(right: -2, top: -2, child: badge!),
      ]),
    );
  }
}

/// 장식용 빛번짐 원 (카드 배경)
class GlowBlob extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;
  const GlowBlob(this.color, {super.key, this.size = 220, this.opacity = 0.55});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: opacity), color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

String formatNum(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  final mm = m.toString().padLeft(2, '0'), ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

void showSoon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what 기능은 준비 중이에요 🛠️'), duration: const Duration(milliseconds: 1400)));
}

/// 바텀시트 상단 손잡이
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          width: 40,
          height: 4,
          decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(2)),
        ),
      );
}
