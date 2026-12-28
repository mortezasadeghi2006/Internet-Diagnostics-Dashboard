// تست دستی توابع خالص speed_math — با `dart test/speed_math_test.dart` اجرا می‌شود.
import '../lib/core/speed_math.dart';

int _passed = 0;

void check(String name, bool condition) {
  if (!condition) throw StateError('FAIL: $name');
  _passed++;
  print('ok - $name');
}

bool close(double a, double b, [double eps = 0.001]) => (a - b).abs() < eps;

void main() {
  // سرعت ثابت ۱۰ مگابایت بر ثانیه = ۸۰ Mbps
  final steady = [
    for (var t = 0; t <= 10000; t += 500)
      ByteSample(t, (t * 10000).toInt()), // 10,000 بایت در هر میلی‌ثانیه
  ];
  check('steady window rate', close(windowRateMbps(steady, 2000, 10000), 80));
  check('steady sliding rate', close(slidingRateMbps(steady, 5000), 80));

  // درون‌یابی بین نمونه‌ها: در t=1500 باید 15,000,000 بایت باشد
  check('interpolation', close(cumulativeBytesAt(steady, 1500), 15000000));

  // گرم‌شدن کند و بعد سرعت بالا: پنجره بعد از گرم‌شدن نباید رقیق شود.
  // ۰ تا ۲ ثانیه: ۱ MB/s، بعد از آن ۱۰ MB/s.
  final ramp = <ByteSample>[];
  for (var t = 0; t <= 10000; t += 250) {
    final bytes = t <= 2000 ? t * 1000 : 2000000 + (t - 2000) * 10000;
    ramp.add(ByteSample(t, bytes));
  }
  check('warmup excluded', close(windowRateMbps(ramp, 2000, 10000), 80));
  // اگر کل بازه حساب شود عدد کمتر می‌شود (رفتار قدیمی)
  check('full span diluted', windowRateMbps(ramp, 0, 10000) < 80);

  // دم کند بعد از پایان پنجره نباید نتیجه را پایین بیاورد
  final tail = List<ByteSample>.of(ramp)
    ..add(const ByteSample(20000, 82000000));
  check('tail ignored', close(windowRateMbps(tail, 2000, 10000), 80));

  check('median odd', median([30, 10, 20]) == 20);
  check('median even', median([10, 20, 30, 40]) == 25);
  check('jitter', close(jitterOf([10, 14, 12, 20]), (4 + 2 + 8) / 3));
  check('loss', close(lossPercent(8, 10), 20));

  check('gauge 0', gaugeFraction(0) == 0);
  check('gauge 1000', gaugeFraction(1000) == 1);
  check('gauge monotonic', gaugeFraction(50) < gaugeFraction(100));
  check('gauge 100 at tick', close(gaugeFraction(100), 6 / 9));

  final grade = gradeConnection(
    downloadMbps: 100,
    uploadMbps: 50,
    pingMs: 20,
    jitterMs: 3,
    loss: 0,
    loadedPingMs: 35,
  );
  check('grade excellent', grade.label == 'عالی' && grade.gaming);

  final subnet = calculateSubnet('192.168.1.10/24')!;
  check('subnet network', subnet.network == '192.168.1.0');
  check('subnet broadcast', subnet.broadcast == '192.168.1.255');
  check('subnet usable', subnet.usableHosts == 254);
  check('subnet first', subnet.firstHost == '192.168.1.1');
  check(
    'subnet mask form',
    calculateSubnet('10.0.0.5', '255.255.0.0')!.prefix == 16,
  );
  check('subnet invalid', calculateSubnet('999.1.1.1/24') == null);
  check('subnet /32', calculateSubnet('8.8.8.8/32')!.usableHosts == 1);

  print('\n$_passed checks passed');
}
