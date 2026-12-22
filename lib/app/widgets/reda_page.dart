import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';

/// خلفية REDA المتدرجة، مشتركة بين كل الصفحات.
class RedaBackground extends StatelessWidget {
  const RedaBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[RedaColors.bgTop, RedaColors.bg, RedaColors.bgDeep],
          stops: <double>[0, 0.45, 1],
        ),
      ),
      child: child,
    );
  }
}

/// صفحة داخلية موحّدة: شريط علوي + خلفية متدرجة.
class RedaPage extends StatelessWidget {
  const RedaPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RedaColors.bg,
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(title),
            if (subtitle != null)
              Text(
                subtitle!,
                style: const TextStyle(
                  color: RedaColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: actions,
      ),
      body: RedaBackground(child: child),
    );
  }
}
