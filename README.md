# เสียงชุมชน (Chumchon Survey) — CE496 Final Project

แอปพลิเคชัน **สำรวจชุมชน (Community Surveys)** พัฒนาด้วย **Flutter (Material 3)** เชื่อมต่อกับ **Community API Lab** (`https://buapi.gamification.in.th`) แบบครบวงจรทั้ง 6 resources

- **วิชา**: CE496 / CE454 Mobile Application Development (ปีการศึกษา 2569 ภาคเรียนที่ 1 — Bangkok University)
- **ผู้จัดทำ**: ศักดิ์ชัย ดิษฐสร (รหัสนักศึกษา `1660903475`)
- **กลุ่ม**: แมวอ้วนน (Solo Developer — 1 คน รับผิดชอบครบทุกส่วน: วิเคราะห์, ออกแบบ, พัฒนา UI/API/Local Storage, ทดสอบ และจัดทำเอกสาร)
- **Team ID**: `team-2569-0010`
- **หัวข้อโครงงาน**: สำรวจชุมชน (`community-surveys`)
- **กำหนดนำเสนอ**: 4 ธันวาคม 2569 (ทีมละ 15 นาที รวม Demo และ Q&A รายบุคคล)

### ลิงก์และรายการส่งงาน Final Project (ครบ 4 รายการตามประกาศ MS Teams)

| # | รายการส่งมอบ | ลิงก์ / ไฟล์ที่ตรวจสอบแล้ว |
| :-: | :--- | :--- |
| **1** | **ไฟล์ Android Release APK** | [ดาวน์โหลด Release APK v1.0.0 (GitHub Releases)](https://github.com/sakchaiwork24-hash/ce496-chumchon-survey/releases/tag/v1.0.0) — Universal APK (`49.86 MB`) และ ARM64 APK (`17.47 MB`) ฝังสิทธิ์ `INTERNET` + ชื่อแอป `เสียงชุมชน` + `TEAM_ID=team-2569-0010` |
| **2** | **ลิงก์ YouTube สาธิตการใช้งานจริง** | [https://youtu.be/4eQJ00W8VA4](https://youtu.be/4eQJ00W8VA4) (ความยาว 4:54 · 1080p อัดจาก Release APK บน Android 14 ครบ 5 ฟีเจอร์ + ปิดแอปเปิดใหม่ + Error 4+1 & HTTP 403) |
| **3** | **Source Code & README** | [https://github.com/sakchaiwork24-hash/ce496-chumchon-survey](https://github.com/sakchaiwork24-hash/ce496-chumchon-survey) (GitHub Public Repository + ZIP สำรอง) |
| **4** | **สไลด์นำเสนอ (PDF)** | `docs/CE496_FinalProject_MaewUan.pdf` (13 หน้า ส่งออกจาก PowerPoint ฟอนต์ไทยคมชัด) |

---

## 1. วิธีติดตั้ง ตั้งค่า และรันโปรเจกต์

### ความต้องการของระบบ
- **Flutter SDK**: 3.50+ (Dart 3.14+)
- **Android SDK + JDK 21** (สำหรับติดตั้ง/บิลด์ Android Release APK และรันบน Android Emulator / มือถือจริง)
- **Chrome** (สำหรับเดโมสำรองบน Web)

### ขั้นตอนรันและติดตั้งทดสอบ

#### วิธีที่ 1: ติดตั้งไฟล์ Release APK ลง Android โดยตรง (แนะนำสำหรับตรวจงาน)
```bash
# ติดตั้งลง Android Emulator หรือมือถือที่เปิด USB Debugging
adb install -r chumchon_survey_team-2569-0010_release.apk

# หรือบิลด์ Universal Release APK ใหม่จากซอร์สโค้ด (ฝัง Team ID ของกลุ่ม)
cd chumchon_survey
flutter pub get
flutter build apk --release --dart-define=TEAM_ID=team-2569-0010
# ไฟล์ผลลัพธ์อยู่ที่: build/app/outputs/flutter-apk/app-release.apk (49.9 MB)
```

#### วิธีที่ 2: รันจากซอร์สโค้ดบน Android / Chrome Web
```bash
cd chumchon_survey
flutter pub get

# รันบน Android Emulator หรือมือถือ Android ที่เชื่อมต่ออยู่
flutter run --dart-define=TEAM_ID=team-2569-0010

# รันเดโมสำรองบน Chrome Web (หรือดับเบิลคลิก START_DEMO.bat บน Windows)
flutter run -d chrome --dart-define=TEAM_ID=team-2569-0010

# รันตรวจสอบโค้ดและชุดทดสอบอัตโนมัติที่ทำซ้ำได้
flutter analyze
flutter test -r expanded
```

> หมายเหตุ: หากไม่ระบุ `--dart-define=TEAM_ID=...` แอปจะใช้ค่าเริ่มต้น `team-2569-0010` และสามารถเปลี่ยน `X-Team-ID` สดระหว่างตรวจได้จากไอคอนตั้งค่า (`tune`) มุมขวาบนของ AppBar (ไฟล์ `android/app/src/main/AndroidManifest.xml` ประกาศ `<uses-permission android:name="android.permission.INTERNET" />` ครบถ้วนสำหรับโหมด Release)

---

## 2. สรุป 5 ฟีเจอร์หลักตามเกณฑ์โครงงาน (`criteria.pdf`)

| # | ฟีเจอร์หลัก | ภารกิจผู้ใช้และกติกา | API & ข้อมูลบนเครื่อง | ผลลัพธ์ที่ตรวจสอบได้จริง |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **ค้นหา กรอง และปักหมุดแบบสำรวจ** | ค้นหาด้วยคำค้น กรองตามชื่อชุมชน (`location.name`) หรือเฉพาะรายการที่ปักหมุด พร้อมป้ายสถานะร่าง/ตอบแล้ว | `GET /surveys` + `shared_preferences` (Bookmarks) | ปักหมุดแล้วรีเฟรช (`F5`)/ปิดแอปเปิดใหม่ รายการปักหมุดและตัวกรองยังอยู่ครบ |
| **2** | **ทำแบบสำรวจพร้อมร่างอัตโนมัติ & การ์ดเชื่อมโยง** | โหลดคำถาม (`survey_id`) พร้อมการ์ดสรุปคะแนนเฉลี่ย (`/results`) และประเด็นที่เกี่ยวข้อง (`/issues`), บันทึกร่างอัตโนมัติระหว่างพิมพ์ และส่งคำตอบจริง | `GET /questions`, `/issues`, `/results`, `GET & POST /responses` + Local Draft Auto-Save | ปิดหน้า/รีเฟรชเปิดใหม่ร่างไม่หาย; หลังส่งโหลด `/responses` กลับมาแสดงรหัส `#id` ทันที |
| **3** | **เสนอประเด็นชุมชนและโหวตสนับสนุน** | กรองตามสถานะ (`proposed/reviewing/approved`) เรียงตามโหวต/ความเร่งด่วน เสนอเรื่องใหม่ (มีร่างอัตโนมัติ) และกดโหวตสนับสนุน (+1) พร้อมกันโหวตซ้ำ | `GET /surveys`, `GET, POST & PATCH /issues` + Local Issue Draft & Vote Guard | เห็นประเด็นใหม่และยอด `vote_count` ที่เพิ่มขึ้นจริงหลังโหลดกลับจาก API |
| **4** | **โหวตโพลตัดสินใจชุมชนแบบเรียลไทม์** | แสดงโพลเชื่อมโยง `issue_id` พร้อมแถบเปอร์เซ็นต์ ตรวจสถานะเปิดโหวต กันโหวตซ้ำ และส่งผลโหวตจริง | `GET /issues`, `GET & PATCH /polls/:id` + Local Poll Vote History | โหลด `/polls` กลับมาแสดงจำนวนโหวตและเปอร์เซ็นต์ที่อัปเดตทันที |
| **5** | **แดชบอร์ดสรุปผลและเปรียบเทียบคะแนน** | แสดง Dual KPI (คะแนนรวม & ยอดผู้ตอบจาก `/results` คู่กับค่าเฉลี่ยและจำนวนคำตอบจริงจาก `/responses`), หาหัวข้อคะแนนต่ำสุดอันดับ 1 และฟีดความเห็นล่าสุด | `GET /results`, `/responses`, `/surveys`, `/issues` | ตัวเลข `API จริง X คำตอบ` และฟีดความเห็นอัปเดตทันทีหลังส่ง Feature 2 |

---

## 3. เอกสารและสื่อประกอบการนำเสนอ (`docs/`)

| ไฟล์ | คำอธิบาย |
| :--- | :--- |
| `docs/CE496_FinalProject_MaewUan.pptx` | สไลด์นำเสนอภาษาไทย 13 หน้า (ฝังภาพหน้าจอจริงจาก Chrome Web + แผนภาพสถาปัตยกรรม + ข้อจำกัด & แหล่งอ้างอิง) |
| `docs/CE496_FinalProject_MaewUan.pdf` | สไลด์นำเสนอเวอร์ชัน PDF สำรอง (ส่งออกจาก PowerPoint กันฟอนต์ไทยเพี้ยน) |
| `docs/system_architecture.html` | แผนภาพสถาปัตยกรรมระบบแบบ Interactive HTML/SVG (มีโหมด Dark/Light และ 3 Guided Views) |
| `docs/system_architecture.png` | ภาพ PNG ความละเอียดสูงของแผนภาพสถาปัตยกรรมสำหรับประกอบเอกสารและสไลด์ |
| `docs/TEST_REPORT.md` | รายงานผลทดสอบที่ทำซ้ำได้ (`flutter analyze` 0 issues, `flutter test` 17/17 ผ่าน, Live Write Smoke Test, Visual QA) |
| `docs/DEMO_SCRIPT_AND_QA.md` | สคริปต์เดโมสดทีละนาที (12–15 นาที) + คลังคำถาม Q&A รายบุคคล 12 ข้อพร้อมอ้างอิงโค้ดจริง |
| `docs/QA_CHEATSHEET_1PAGE.md` | โพยสรุปสอบปากเปล่า Q&A หน้าเดียวสำหรับทบทวนด่วนก่อนเข้าห้องสอบ |
| `docs/screenshots/` | ภาพหน้าจอจริง 6 หน้าจอจับจาก `build/web` ที่เชื่อมต่อ API จริง (`0` console errors) |

---

## 4. สถาปัตยกรรมและโครงสร้างโค้ดหลัก

```mermaid
flowchart TD
    APP["Flutter Material 3 App\n(4 Tabs + SurveyDetail + DemoInspector)"] --> API["CommunitySurveyApiService\n(http + utf8.decode + 40s timeout\nHeader: X-Team-ID)"]
    APP --> LOC["LocalStorageService\n(shared_preferences:\nBookmarks / Drafts / Vote Guards)"]

    API --> S["GET /community-surveys/surveys"]
    API --> Q["GET /community-surveys/questions\n(survey_id)"]
    API --> R["GET & POST /community-surveys/responses\n(survey_id, question_id)"]
    API --> I["GET, POST & PATCH /community-surveys/issues\n(survey_id)"]
    API --> P["GET & PATCH /community-surveys/polls\n(issue_id)"]
    API --> RES["GET /community-surveys/results\n(survey_id)"]
```

- `lib/config/app_config.dart` — ตั้งค่า `API_BASE_URL`, `TEAM_ID`, และ timeout 40 วินาที
- `lib/models/` — Models ที่มีการตรวจชนิดข้อมูลเข้มงวด (`JsonGuard`, `ApiException`, `DataFormatException`, `MediaAttribution`)
- `lib/services/api_service.dart` — CRUD Client ครบทั้ง 6 resources, ส่ง `"title"` ทุกครั้งใน `POST`/`PATCH`, ตรวจ `data` Map ไม่เชื่อแค่ HTTP 200, อ่าน `X-Scenario` และ `X-Request-ID`, รองรับ `DemoFaultMode` ครบ 5 โหมด (รวม `slow` 3 วินาที)
- `lib/services/local_storage_service.dart` — จัดเก็บ Bookmarks, Draft Auto-Save และ Vote Guards บนเครื่องผ่าน `shared_preferences`
- `lib/widgets/state_views.dart` — `EmptyStateView`, `ErrorRetryView` (แยก `DataFormatException` ออกจาก Empty ชัดเจน), `MediaHeaderBanner` (รองรับ `image_url == null` และแสดง credit/license/source_url/license_url ครบ)
- `lib/widgets/demo_inspector_sheet.dart` — เมนูโหมดเดโม (เปลี่ยน `X-Team-ID` ทดสอบ HTTP 403 และจำลอง Error 4+1 กรณีสด)
- `lib/screens/` — 5 หน้าจอหลัก (`surveys_tab.dart`, `survey_detail_screen.dart`, `issues_tab.dart`, `polls_tab.dart`, `dashboard_tab.dart`)

---

## 5. การรับมือข้อผิดพลาดและผลทดสอบยืนยัน

1. **ไม่มีข้อมูล (Empty State)**: แสดงข้อความอธิบายพร้อมปุ่มทางไปต่อ (`ล้างตัวกรองทั้งหมด` / `เสนอประเด็นใหม่` / `โหลดข้อมูลใหม่`)
2. **โหลดช้า (`slow` 3 วินาที) / API ขัดข้อง / HTTP 401·403·429·500**: ตั้ง timeout 40 วินาที ล็อกปุ่มระหว่างโหลด แสดง `X-Scenario` และ `X-Request-ID` พร้อมปุ่ม `ลองใหม่อีกครั้ง`
3. **ข้อมูลผิดรูปแบบ (`invalid_json`, `wrong_type`, `missing_field`)**: โยน `DataFormatException` และแสดงหน้า `ข้อมูลจาก API ผิดรูปแบบ` (ไม่ล่มและไม่หลอกว่าว่าง)
4. **บันทึกพลาด (`POST` / `PATCH` ล้มเหลว หรือตอบ HTTP 200 แต่ไม่ยืนยัน `data`)**: ล็อกปุ่มกันกดส่งซ้ำ เก็บข้อมูลที่พิมพ์ไว้ทั้งในฟอร์มและ Local Draft เพื่อกดส่งซ้ำได้ทันที

### ผลการตรวจสอบล่าสุด (4 ธันวาคม 2569)
- `flutter analyze`: **No issues found!**
- `flutter test -r expanded`: **17 / 17 All tests passed!** (ครอบคลุม Unit 7, Local Storage 3, Widget ครบทั้ง 5 ฟีเจอร์และ 4 เคสข้อผิดพลาด 7)
- **Android 14 Release APK Live Verification**: บิลด์ `app-release.apk` (`49.9 MB`), ติดตั้งจริงผ่าน `adb install -r` บน Android 14 (`test_avd`), ทดสอบใช้งานครบ 5 ฟีเจอร์ + `am force-stop` เปิดใหม่ยืนยัน Local Persistence + เขียนจริง 3 เส้น (`POST /responses`, `POST/PATCH /issues`, `PATCH /polls`) + ล้างข้อมูลกลับ 12/12 สะอาด (หลักฐานวิดีโอ: [https://youtu.be/4eQJ00W8VA4](https://youtu.be/4eQJ00W8VA4))
- Live Browser Visual QA (Playwright Chromium): 14 live HTTP 200 API calls, `0` console errors, `0` page errors

---

## 6. ข้อจำกัดของระบบและแนวทางพัฒนาต่อ (Limitations ตามเกณฑ์หน้า 8)

1. **การป้องกันโหวตซ้ำด้วย `shared_preferences`**: กันโหวตซ้ำได้เฉพาะอุปกรณ์/เบราว์เซอร์เดียวกัน หากล้าง cache หรือเปลี่ยนเครื่องจะโหวตซ้ำได้ → *แนวทางพัฒนาต่อ*: เพิ่มระบบยืนยันตัวตน (LINE Login / OTP / OAuth2) และตรวจสอบสิทธิ์ 1 คน 1 สิทธิ์ที่ฝั่ง Server
2. **ความเสี่ยง Race Condition ในการโหวต (`PATCH vote_count + 1`)**: ปัจจุบันคำนวณยอดโหวตใหม่จากฝั่ง Client แล้วส่ง `PATCH` → *แนวทางพัฒนาต่อ*: ปรับ Backend ให้รองรับ Atomic Increment (`POST /issues/:id/upvote`) หรือใช้ Optimistic Locking (`ETag`/`version`)
3. **การโหลดข้อมูลปริมาณมาก**: ปัจจุบันดึงรายการชุดละ `limit=100` และโหลดแท็บผ่าน `IndexedStack` → *แนวทางพัฒนาต่อ*: เพิ่ม Infinite Scroll Pagination, Debounce search ฝั่ง Server และ Lazy-load รายแท็บ
4. **ภาพประกอบตั้งต้นและปุ่มช่วยสาธิต (`DemoInspectorSheet`)**: ข้อมูลตั้งต้น 12 รายการของ `community-surveys` มี `image_url == null` ทุกตัว (แอปพร้อมแสดงภาพและเครดิต/ใบอนุญาตครบ 4 ฟิลด์ทันทีเมื่อ API ส่ง URL มา) และปุ่ม `tune` มุมขวาบนมีไว้เพื่อช่วยสาธิต 4+1 เคสข้อผิดพลาดในวันนำเสนอ ในระบบ Production จริงจะปิดด้วย feature flag

---

## 7. แหล่งอ้างอิง (References ตามเกณฑ์หน้า 8 ข้อ 3)

- **Community API Lab (Bangkok University)**: `https://buapi.gamification.in.th/docs` (ชุดข้อมูล `community-surveys`, `X-Team-ID: team-2569-0010`)
- **เกณฑ์โครงงานและเอกสารประกอบการสอน CE496 / CE454**: `https://buapi.gamification.in.th/register/criteria.pdf` และสไลด์รายวิชา CE496 เทอม 69/1
- **Flutter SDK & Dart Documentation**: Flutter `3.50.1` / Dart `3.14.0` (`https://docs.flutter.dev`) และ `package:material_ui` (`^1.1.0`)
- **แพ็กเกจหลักที่ใช้**:
  - `http ^1.6.0` — `https://pub.dev/packages/http`
  - `shared_preferences ^2.5.6` — `https://pub.dev/packages/shared_preferences`
- **ไอคอนและเครดิตภาพ**: ใช้ Material Icons จาก Flutter SDK และรองรับฟิลด์ `image_credit`, `image_license`, `image_source_url`, `image_license_url` ตามสเปก API

---

## 8. รายงานการใช้เครื่องมือ AI (AI Disclosure ตามเกณฑ์หน้า 8)

- **เครื่องมือที่ใช้**: Antigravity AI Assistant
- **ส่วนที่ให้ AI ช่วย**:
  - ตรวจสอบ API Catalog / Schema ของ `buapi.gamification.in.th/api/v1/community-surveys/*` และวิเคราะห์เกณฑ์คะแนนจาก `criteria.pdf`
  - ออกแบบสถาปัตยกรรมโมเดล Strict JSON Validation (`JsonGuard`), ชั้นบริการ `CommunitySurveyApiService`, `LocalStorageService` และหน้าจอ Flutter Material 3 ทั้ง 5 ฟีเจอร์
  - เขียนชุดทดสอบอัตโนมัติ 17 กรณี (`test/models_and_api_test.dart`, `test/local_storage_test.dart`, `test/widget_flows_test.dart`) และเอกสารประกอบการนำเสนอ
- **การตรวจสอบและทดสอบด้วยตนเอง**:
  - ตรวจสอบ static analysis ด้วย `flutter analyze` (`0 issues`) และรัน `flutter test -r expanded` (`17/17 passed`)
  - ทดสอบเขียน–อ่าน–แก้ไข–ลบกับเซิร์ฟเวอร์จริง (`team-2569-0010`) และตรวจความสะอาดของข้อมูลหลังทดสอบ
  - ทดสอบ build จริงทั้ง Web (`flutter build web`) และ Android APK (`flutter build apk --debug`) พร้อมตรวจสอบหน้าจอจริงทุกแท็บและทำความเข้าใจโค้ดทุกโมดูลเพื่อตอบคำถาม Q&A รายบุคคลได้ครบถ้วน
