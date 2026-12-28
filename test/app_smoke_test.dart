import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/main.dart';

Future<void> _openDrawerAndTap(WidgetTester tester, String tileTitle) async {
  final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
  scaffold.openDrawer();
  await tester.pump(const Duration(milliseconds: 600));
  final target = find.text(tileTitle);
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 600));
  await _ensureDrawerClosed(tester);
}

Future<void> _ensureDrawerClosed(WidgetTester tester) async {
  final drawerFinder = find.byType(Drawer);
  if (drawerFinder.evaluate().isEmpty) return;
  // در RTL وضعیت بسته، منو خارج از لبه راست صفحه (عرض ۳۹۰) قرار می‌گیرد
  if (tester.getTopLeft(drawerFinder).dx < 380) {
    tester.state<ScaffoldState>(find.byType(Scaffold).first).closeDrawer();
    await tester.pump(const Duration(milliseconds: 600));
  }
}

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('tab 1 speed test renders without overflow', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const SpeedTestApp());
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('سنجش سرعت اینترنت'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('tab 2 shows sanction note without overflow', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const SpeedTestApp());
    await tester.pump(const Duration(seconds: 1));

    await _openDrawerAndTap(tester, 'تست دسترسی و پینگ سایت‌ها');
    expect(find.text('تست دسترسی سایت‌ها'), findsWidgets);
    expect(find.textContaining('نکته مهم:'), findsOneWidget);
    expect(find.textContaining('تحریم'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('tab 3 download manager validation and timer scheduling',
      (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const SpeedTestApp());
    await tester.pump(const Duration(seconds: 1));

    await _openDrawerAndTap(tester, 'دانلود منیجر (زمان‌بندی دار)');
    expect(find.text('دانلود منیجر و تایمر'), findsOneWidget);
    expect(find.text('افزودن به لیست دانلود'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // ورود لینک نامعتبر باید خطا بدهد
    await tester.enterText(find.byType(TextField).first, 'not-a-url');
    tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('لینک معتبر نیست'), findsOneWidget);

    // زمان‌بندی دانلود با تاخیر ۵ دقیقه
    await tester.tap(find.text('با تأخیر'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('5 دقیقه'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
        find.byType(TextField).first, 'https://example.com/test.zip');
    tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('زمان‌بندی‌شده برای'), findsOneWidget);
    expect(find.text('لغو تایمر'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // لغو تایمر
    tester
        .widget<ActionChip>(find.widgetWithText(ActionChip, 'لغو تایمر'))
        .onPressed!();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('دانلود لغو شد'), findsOneWidget);

    // برگشت به تب اول
    await _openDrawerAndTap(tester, 'صفحه اصلی (تست سرعت)');
    expect(find.text('سنجش سرعت اینترنت'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
