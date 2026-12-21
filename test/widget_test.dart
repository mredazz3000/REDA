import 'package:flutter_test/flutter_test.dart';
import 'package:reda/main.dart';

void main() {
  testWidgets('app builds and shows REDA', (WidgetTester tester) async {
    await tester.pumpWidget(const RedaApp());
    await tester.pump();
    expect(find.text('REDA'), findsOneWidget);
  });

  test('12 hour formatting', () {
    expect(to12Hour('05:13'), '5:13 ص');
    expect(to12Hour('16:59'), '4:59 م');
    expect(to12Hour('12:00'), '12:00 م');
    expect(to12Hour('00:05'), '12:05 ص');
  });

  test('hijri date in arabic', () {
    expect(hijriToArabic('11-07-1448'), '11 رجب 1448 هـ');
  });

  test('minutes parsing', () {
    expect(toMinutes('05:13'), 313);
    expect(toMinutes('16:59'), 1019);
  });
}
