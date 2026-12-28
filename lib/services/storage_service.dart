import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// ذخیره‌سازی ساده JSON در پوشه اسناد برنامه؛ بدون پکیج اضافه.
/// هر داده یک فایل جدا دارد: تاریخچه تست، سایت‌های سفارشی، دانلودها و...
class StorageService {
  static Future<File> _file(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/idd_$name.json');
  }

  static Future<dynamic> readJson(String name) async {
    try {
      final file = await _file(name);
      if (!await file.exists()) return null;
      final text = await file.readAsString();
      if (text.trim().isEmpty) return null;
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeJson(String name, Object data) async {
    try {
      final file = await _file(name);
      // نوشتن اتمیک: اول فایل موقت، بعد تغییر نام
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // ذخیره‌سازی نباید هیچ‌وقت برنامه را خراب کند
    }
  }

  static Future<List<Map<String, dynamic>>> readList(String name) async {
    final data = await readJson(name);
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  static Future<void> writeList(
    String name,
    List<Map<String, dynamic>> items,
  ) => writeJson(name, items);
}
