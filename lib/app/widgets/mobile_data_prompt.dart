import 'package:material_ui/material_ui.dart';

import '../theme/reda_theme.dart';

/// سؤال التنزيل على بيانات الموبايل، بيتشارك بين المكتبة والتلاوات.
///
/// بيرجع `true` لو المستخدم وافق على التنزيل على البيانات. الرفض أو قفل السؤال
/// معناه مفيش تنزيل.
Future<bool> confirmDownloadOnMobileData(
  BuildContext context, {
  required String headline,
  required String details,
  bool rtl = false,
  Color? backgroundColor,
  Color? titleColor,
  Color? bodyColor,
  Color? confirmColor,
  Color? cancelColor,
}) async {
  final Widget dialog = AlertDialog(
    backgroundColor: backgroundColor,
    title: Text(
      headline,
      style: titleColor == null ? null : TextStyle(color: titleColor),
    ),
    content: Text(
      '$details. التنزيل على بيانات الموبايل بياخد من باقة النت بتاعتك.',
      style: TextStyle(height: 1.8, color: bodyColor),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: Text(
          'استنى الواي فاي',
          style: cancelColor == null ? null : TextStyle(color: cancelColor),
        ),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: Text(
          'نزّل على البيانات',
          style: TextStyle(color: confirmColor ?? RedaColors.gold),
        ),
      ),
    ],
  );
  final bool? answer = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => rtl
        ? Directionality(textDirection: TextDirection.rtl, child: dialog)
        : dialog,
  );
  return answer ?? false;
}
