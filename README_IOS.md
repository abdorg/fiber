# Fiber Installation — خطوات بناء ملف iOS IPA عبر GitHub و Codemagic

هذا المجلد جاهز للرفع مباشرة إلى **GitHub** واستخدامه مع **Codemagic**.

## 1. رفع المشروع إلى GitHub
1. أنشئ مستودعاً جديداً (Repository) على GitHub (مثلاً: `fiber-installation-app`).
2. فك ضغط هذا الملف على حاسوبك وارفع **محتويات المجلد** (بحيث يكون `pubspec.yaml` و`codemagic.yaml` و`lib/` و`ios/` في الجذر) إلى المستودع.
   ```bash
   git init
   git add .
   git commit -m "Initial Flutter project with Codemagic config"
   git branch -M main
   git remote add origin https://github.com/<USERNAME>/<REPO>.git
   git push -u origin main
   ```

## 2. ربط المستودع مع Codemagic وبناء الـ `.ipa`
1. سجّل الدخول إلى [codemagic.io](https://codemagic.io/) عبر حسابك في GitHub.
2. اضغط **Add application** واختر مستودعك.
3. سيقرأ Codemagic ملف `codemagic.yaml` تلقائياً ويعرض لك مسارين (Workflows):
   - **`iOS Unsigned IPA`**: يبني ملف `FiberInstallation-unsigned.ipa` **بدون الحاجة لشهادة Apple Developer** (مناسب للتثبيت عبر AltStore / Sideloadly).
   - **`iOS Signed IPA`**: يبني ملف `.ipa` موقّع (Ad Hoc أو App Store / TestFlight) — يتطلب إضافة شهادة Apple Developer وملف Provisioning Profile في إعدادات Codemagic وتعديل `bundle_identifier` عند الحاجة.
4. اضغط **Start new build** وانتظر حتى ينتهي البناء، ثم حمّل ملف `.ipa` من قسم **Artifacts**.

## ملاحظات مهمة
- تمت إضافة صلاحيات الكاميرا ومكتبة الصور ومشاركة الملفات داخل `ios/Runner/Info.plist`.
- تم تضمين جميع إصلاحات `lib/` الأخيرة (بما فيها حالة `Planifier` وتوحيد الصور الـ 19 وإرسال `X-User-Token` وإصلاح `status_badge.dart`).
- إذا أردت تغيير اسم الحزمة (`com.appsbranded.fiberApp`) عدّله في `ios/Runner.xcodeproj/project.pbxproj` وفي `codemagic.yaml`.
