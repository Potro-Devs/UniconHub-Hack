import 'package:flutter/material.dart';

import '../core/brand.dart';

class AxiTitle extends StatelessWidget {
  const AxiTitle(this.text, {super.key, this.size = 28, this.color});
  final String text;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Baloo2',
      fontFamilyFallback: const ['Atkinson'],
      fontSize: size,
      fontWeight: FontWeight.w800,
      height: 1.08,
      color: color ?? AxiColors.ink,
    ),
  );
}

class AxiCard extends StatelessWidget {
  const AxiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      border: Border.all(color: AxiColors.border),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class AxiButton extends StatelessWidget {
  const AxiButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.secondary = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 50),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        backgroundColor: secondary ? Colors.white : AxiColors.primary,
        foregroundColor: secondary ? AxiColors.ink : Colors.white,
        disabledBackgroundColor: AxiColors.lilac,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: secondary
              ? const BorderSide(color: Color(0xFFC9D1E0))
              : BorderSide.none,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}

class AxiChip extends StatelessWidget {
  const AxiChip(this.label, {super.key, this.selected = false, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ActionChip(
    label: Text(
      label,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AxiColors.muted,
      ),
    ),
    onPressed: onTap,
    backgroundColor: selected ? AxiColors.primary : Colors.white,
    side: BorderSide(color: selected ? AxiColors.primary : AxiColors.border),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
  );
}

class AvatarBadge extends StatelessWidget {
  const AvatarBadge(
    this.initials, {
    super.key,
    this.color = AxiColors.lilac,
    this.size = 44,
  });
  final String initials;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      initials,
      style: TextStyle(
        fontSize: size * .32,
        fontWeight: FontWeight.w800,
        color: AxiColors.ink,
      ),
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AxiTitle(title),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                style: const TextStyle(color: AxiColors.muted, fontSize: 15),
              ),
            ],
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class SkillBar extends StatelessWidget {
  const SkillBar(this.label, this.value, {super.key, this.note});
  final String label;
  final num value;
  final String? note;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      const SizedBox(height: 7),
      Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: value / 100,
                minHeight: 9,
                color: AxiColors.primary,
                backgroundColor: AxiColors.bg,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${value.round()}%',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
      const SizedBox(height: 7),
      Text(
        '${AxiColors.level(value)}${note == null ? '' : ' · $note'}',
        style: const TextStyle(color: AxiColors.muted, fontSize: 13),
      ),
    ],
  );
}

String initialsOf(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .take(2)
    .map((s) => s.isEmpty ? '' : s[0])
    .join();
Widget spaced(List<Widget> children, {double gap = 14}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) SizedBox(height: gap),
      children[i],
    ],
  ],
);
void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
