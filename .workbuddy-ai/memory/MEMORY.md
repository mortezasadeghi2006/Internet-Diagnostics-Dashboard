# حافظه پروژه IDD (my_app)

- اپ فلاتر: تست سرعت (Cloudflare) + تست دسترسی سایت‌ها + دانلود منیجر زمان‌بندی‌دار. زبان رابط فارسی RTL، تم تیره با رنگ سایان `#00F2FE` و ویجت‌های `NeuCard`/`NeuButton`، فونت `Vazirmatn`.
- **نکته محیط کاربر (رفع شد، دائمی):** میرور myket کاملاً Connection reset می‌داد. متغیرهای محیطی User در ویندوز (`PUB_HOSTED_URL` و `FLUTTER_STORAGE_BASE_URL`) به `https://pub.dev` و `https://storage.googleapis.com` تغییر داده شدند (قبلاً هر دو روی `https://pub.myket.ir` بودند و بیلد release موتور فلاتر را از `pub.myket.ir/download.flutter.io` نمی‌توانست دانلود کند). در `android/build.gradle.kts` آدرس `https://storage.googleapis.com/download.flutter.io` هم به‌صورت صریح اولین مخزن در `allprojects.repositories` قرار گرفت و پشت آن google، mavenCentral و Aliyun هستند.
- `pub.dev` و `storage.googleapis.com` دسترسی مستقیم و سریع دارند. `dl.google.com` روی بعضی مسیرها ۴۰۴ برمی‌گرداند و میرورهای Aliyun (`maven.aliyun.com/repository/google` و `/central`) فعال‌اند. روی سیستم فقط build-tools 36.0.0 و platform android-36 نصب است، بنابراین compileSdk و buildTools پلاگین‌ها در `android/build.gradle.kts` به ۳۶ مهار شده است.
- SDK فلاتر در `C:\src\flutter` و Android SDK در `C:\Users\morte\AppData\Local\Android\sdk`.
- سندباکس `reg.exe` را بلاک می‌کند؛ `flutter devices` به خاطر چک Edge به `reg` می‌زند و خطا می‌گیرد (تست و analyze مشکلی ندارند).
- ناوبری صفحات با `IndexedStack` در `lib/screens/navigation_wrapper.dart` است تا تب‌ها state و دانلود فعال را از دست ندهند؛ تب‌ها را به ویجت‌هایی تبدیل نکن که state در آن‌ها با تعویض تب پاک شود.
