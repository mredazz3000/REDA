import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';

/// بطاقة REDA الأساسية: حواف دائرية، خلفية زمردية، وحد ذهبي خفيف.
class RedaCard extends StatelessWidget {
  const RedaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.borderColor,
    this.gradient,
    this.radius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Gradient? gradient;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final BorderRadius shape = BorderRadius.circular(radius);
    final BoxDecoration decoration = BoxDecoration(
      color: gradient == null ? RedaColors.card : null,
      gradient: gradient,
      borderRadius: shape,
      border: Border.all(color: borderColor ?? RedaColors.gold.withValues(alpha: 0.14)),
    );
    final Widget content = Padding(padding: padding, child: child);
    if (onTap == null) {
      return Container(decoration: decoration, child: content);
    }
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          splashColor: RedaColors.gold.withValues(alpha: 0.10),
          highlightColor: RedaColors.gold.withValues(alpha: 0.05),
          child: content,
        ),
      ),
    );
  }
}
