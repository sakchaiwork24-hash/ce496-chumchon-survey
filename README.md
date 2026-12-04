# เสียงชุมชน (Chumchon Survey) — CE496 Final Project (v2.0.0)

แอปพลิเคชัน **สำรวจชุมชน (Community Surveys)** พัฒนาด้วย **Flutter (Material 3)** เชื่อมต่อกับ **Community API Lab** (`https://buapi.gamification.in.th`) แบบครบวงจรทั้ง 6 resources

> **v2.0.0 — อัปเดตแก้ไขตามฟีดแบคอาจารย์หลังพรีเซนต์**: (1) เพิ่มระบบ Error Localization & Fault Isolation 3 ชั้น ระบุจุดพังระดับ Section/Record/Field แทนที่จะพังทั้งหน้า และ (2) อัปเกรดฟีเจอร์ F1/F3/F4/F5 ให้เป็นภารกิจครบวงจร (ดูตารางหมวด 2 และหมวด 5)

- **วิชา**: CE496 / CE454 Mobile Application Development (ปีการศึกษา 2569 ภาคเรียนที่ 1 — Bangkok University)
- **ผู้จัดทำ**: ศักดิ์ชัย ดิษฐสร (รหัสนักศึกษา `1660903475`)
- **กลุ่ม**: แมวอ้วนน (Solo Developer — 1 คน รับผิดชอบครบทุกส่วน: วิเคราะห์, ออกแบบ, พัฒนา UI/API/Local Storage, ทดสอบ และจัดทำเอกสาร)
- **Team ID**: `team-2569-0010`
- **หัวข้อโครงงาน**: สำรวจชุมชน (`community-surveys`)
- **กำหนดนำเสนอ**: 4 ธันวาคม 2569 (ทีมละ 15 นาที รวม Demo และ Q&A รายบุคคล)

### ลิงก์และรายการส่งงาน Final Project (ครบ 4 รายการตามประกาศ MS Teams)

| # | รายการส่งมอบ | ลิงก์ / ไฟล์ที่ตรวจสอบแล้ว |
| :-: | :--- | :--- |
| **1** | **ไฟล์ Android Release APK** | [ดาวน์โหลด Release APK v2.0.0 (GitHub Releases)](https://github.com/sakchaiwork24-hash/ce496-chumchon-survey/releases/tag/v2.0.0) — Universal APK (`MaewUan_team-2569-0010_v2.0.0.apk`, `~50.7 MB`) + ZIP สำรอง ฝังสิทธิ์ `INTERNET` + ชื่อแอป `เสียงชุมชน` + `TEAM_ID=team-2569-0010` |
| **2** | **ลิงก์ YouTube สาธิตการใช้งานจริง** | [https://youtu.be/cmNaPAX41z8](https://youtu.be/cmNaPAX41z8) (อัดจาก Release APK v2.0.0 โชว์ฟีเจอร์ F1–F5 อัปเกรดครบ + ระบบ Error Isolation 3 ชั้น) — เวอร์ชัน v1.0.0 เดิม: [https://youtu.be/4eQJ00W8VA4](https://youtu.be/4eQJ00W8VA4) |
| **3** | **Source Code & README** | [https://github.com/sakchaiwork24-hash/ce496-chumchon-survey](https://github.com/sakchaiwork24-hash/ce496-chumchon-survey) (GitHub Public Repository, commit ล่าสุด `v2.0.0`) + ZIP สำรอง |
| **4** | **สไลด์นำเสนอ (PDF)** | `docs/CE496_FinalProject_MaewUan.pdf` (15 หน้า — เดิม 13 หน้า + แทรก 2 สไลด์ใหม่: อัปเดต v2.0.0 และ Error Isolation 3 ชั้น + อัปเดตตัวเลขผลทดสอบ/ฟีเจอร์ทั่วทั้งชุด) |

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

## 2. สรุป 5 ฟีเจอร์หลักตามเกณฑ์โครงงาน (`criteria.pdf`) — v2.0.0 ครบวงจรทุกฟีเจอร์

| # | ฟีเจอร์หลัก | ภารกิจผู้ใช้และกติกา (v2.0.0) | API & ข้อมูลบนเครื่อง | ผลลัพธ์ที่ตรวจสอบได้จริง |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **ค้นหา/กรอง/ปักหมุด + สร้างแบบสำรวจใหม่** | ค้นหา กรองตามชุมชนหรือที่ปักหมุด **และสร้างแบบสำรวจ+คำถามใหม่แบบ 2 ขั้นตอน** (Step 1 สร้าง survey → Step 2 สร้างคำถาม) หาก Step 2 พังหลัง Step 1 สำเร็จแล้ว กดส่งซ้ำได้เฉพาะ Step 2 โดยไม่สร้าง survey ซ้ำ | `GET/POST /surveys`, `POST /questions` + `shared_preferences` (Bookmarks) | สร้างแบบสำรวจสำเร็จขึ้นรายการใหม่ทันที; จำลอง Step 2 พังแล้วกดส่งซ้ำ ยืนยันไม่มี survey ซ้ำ |
| **2** | **ทำแบบสำรวจหลายคำถาม + แก้ไข/ลบคำตอบตัวเอง** | สลับตอบได้หลายคำถามในแบบสำรวจเดียว บันทึกร่างอัตโนมัติ ส่งคำตอบจริง และ **แก้ไข/ลบคำตอบของตัวเองได้ภายหลัง** พร้อมแยกโหลด 4 ส่วน (`questions`/`responses`/`results`/`issues`) เป็นอิสระจากกัน | `GET /questions`, `GET/POST/PATCH/DELETE /responses`, `/issues`, `/results` + Local Draft Auto-Save | ปิดหน้า/รีเฟรชเปิดใหม่ร่างไม่หาย; แก้ไข/ลบคำตอบแล้วเห็นผลทันทีจาก `/responses` แม้ `/results` หรือ `/issues` ล่มอยู่ |
| **3** | **เสนอ/โหวตประเด็น + เปลี่ยนสถานะ + ยกระดับเป็นโพล** | เสนอประเด็น โหวตสนับสนุน (+1 กันโหวตซ้ำ) **และเลื่อนสถานะ `proposed → reviewing → approved` ผ่าน PATCH ได้จริง** จากนั้นกด **"ยกระดับเป็นโพลโหวต"** ส่งประเด็นที่อนุมัติแล้วไปเปิดร่างโพลใน F4 ทันที | `GET /surveys`, `GET/POST/PATCH /issues` + Local Issue Draft & Vote Guard | เห็นสถานะเปลี่ยนจริงหลัง PATCH กลับมาจาก API; กดยกระดับแล้วเห็นร่างโพลใน F4 เติมชื่อ/ประเด็นต้นทางให้อัตโนมัติ |
| **4** | **โหวตโพล + สร้างโพลใหม่ + ปิด/เปิดรับโหวต** | โหวตโพลที่มีอยู่ (กันโหวตซ้ำ) **สร้างโพลใหม่ 2–5 ตัวเลือกได้เอง (POST)** และ **ปิด/เปิดรับโหวตได้ (PATCH status)** พร้อมสรุปตัวเลือกที่นำอยู่ | `GET/POST /polls`, `PATCH /polls/:id` + Local Poll Vote History | สร้างโพลใหม่เห็นผลทันที; กดปิดโหวตแล้วสถานะเปลี่ยนเป็น "ปิดโหวตแล้ว" ยืนยันจาก API |
| **5** | **แดชบอร์ด: Dual KPI + เทียบ 2 ชุมชน + กรองคะแนนต่ำ** | แสดง Dual KPI, **เปรียบเทียบ 2 หัวข้อคะแนนสูง-ต่ำสุดแบบ Side-by-Side พร้อมส่วนต่างคะแนน** กรองเฉพาะหัวข้อที่ต่ำกว่า 3.5 และกดสร้างประเด็นด่วนจากหัวข้อนั้นได้ทันที (เชื่อมต่อ F3) | `GET /results`, `/responses`, `/surveys`, `/issues` | เห็นการ์ดเปรียบเทียบ + ตัวเลขส่วนต่างจริง; กดกรอง `< 3.5` แล้วรายการลดลงตามจริง |

### ระบบรับมือข้อผิดพลาดแบบ 3 ชั้น (v2.0.0 — แก้ฟีดแบคอาจารย์ข้อ "รู้ได้ยังไงว่าพังตรงไหน")

| ชั้น | ทำอะไร | ตัวอย่างผลลัพธ์ |
| :-: | :--- | :--- |
| **1. Section Fault Isolation** | แยกโหลดแต่ละ API เป็นอิสระต่อหน้า (เช่น F2 แยก 4 ส่วน, F5 แยก 4 ส่วน) — ส่วนไหนพังแสดง banner เฉพาะส่วนนั้นพร้อมปุ่ม "ลองโหลดเฉพาะส่วนนี้" ส่วนที่เหลือใช้งานได้ปกติ | `/results` ล่ม แต่หน้าแบบสำรวจ/ฟอร์มตอบยังกดส่งได้ตามปกติ |
| **2. Partial List Recovery** | ถ้า list หนึ่งมีบางรายการ field ผิด type จะข้ามแค่รายการนั้น ไม่ทิ้งทั้ง list (throw error เฉพาะกรณีทุกรายการพังหมด) พร้อมแถบเตือนระบุ record `#id` และ field ที่ผิด | 12 รายการ เสีย 1 ยังเห็นอีก 11 รายการตามปกติ + รู้ว่า record ไหน field ไหนเพี้ยน |
| **3. In-App Error Diagnostics Log** | `ErrorLogService` + `ErrorDiagnosticsSheet` เก็บทุก error ในเซสชัน (API/JSON/Partial-item/Runtime) พร้อม Screen → Section → Endpoint → Record → Field, กดคัดลอกรายงานทั้งหมดได้ | เปิดจากไอคอนแมลงมุมมุมขวาบน AppBar เห็น log ละเอียดทุกจุดพังแบบ real-time |

---

## 3. เอกสารและสื่อประกอบการนำเสนอ (`docs/`)

| ไฟล์ | คำอธิบาย |
| :--- | :--- |
| `docs/CE496_FinalProject_MaewUan.pptx` | สไลด์นำเสนอภาษาไทย 13 หน้า (ฝังภาพหน้าจอจริงจาก Chrome Web + แผนภาพสถาปัตยกรรม + ข้อจำกัด & แหล่งอ้างอิง) |
| `docs/CE496_FinalProject_MaewUan.pdf` | สไลด์นำเสนอเวอร์ชัน PDF สำรอง (ส่งออกจาก PowerPoint กันฟอนต์ไทยเพี้ยน) |
| `docs/system_architecture.html` | แผนภาพสถาปัตยกรรมระบบแบบ Interactive HTML/SVG (มีโหมด Dark/Light และ 3 Guided Views) |
| `docs/system_architecture.png` | ภาพ PNG ความละเอียดสูงของแผนภาพสถาปัตยกรรมสำหรับประกอบเอกสารและสไลด์ |
| `docs/TEST_REPORT.md` | รายงานผลทดสอบที่ทำซ้ำได้ (`flutter analyze` 0 issues, `flutter test` 27/27 ผ่าน v2.0.0, Live Write Smoke Test, Visual QA) |
| `docs/DEMO_SCRIPT_AND_QA.md` | สคริปต์เดโมสดทีละนาที (12–15 นาที) + คลังคำถาม Q&A รายบุคคล 12 ข้อพร้อมอ้างอิงโค้ดจริง |
| `docs/QA_CHEATSHEET_1PAGE.md` | โพยสรุปสอบปากเปล่า Q&A หน้าเดียวสำหรับทบทวนด่วนก่อนเข้าห้องสอบ |
| `docs/screenshots/` | ภาพหน้าจอจริง 6 หน้าจอจับจาก `build/web` ที่เชื่อมต่อ API จริง (`0` console errors) |

---

## 4. สถาปัตยกรรมและโครงสร้างโค้ดหลัก

```mermaid
flowchart TD
    APP["Flutter Material 3 App\n(4 Tabs + SurveyDetail + DemoInspector + ErrorDiagnostics)"] --> API["CommunitySurveyApiService\n(http + utf8.decode + 40s timeout\nHeader: X-Team-ID)"]
    APP --> LOC["LocalStorageService\n(shared_preferences:\nBookmarks / Drafts / Vote Guards)"]
    APP --> ERR["ErrorLogService\n(Layer 3 Black-Box Diagnostics)"]

    API --> S["GET & POST /community-surveys/surveys"]
    API --> Q["GET & POST /community-surveys/questions\n(survey_id)"]
    API --> R["GET, POST, PATCH & DELETE /community-surveys/responses\n(survey_id, question_id)"]
    API --> I["GET, POST & PATCH /community-surveys/issues\n(survey_id, status)"]
    API --> P["GET, POST & PATCH /community-surveys/polls\n(issue_id)"]
    API --> RES["GET /community-surveys/results\n(survey_id)"]
```

- `lib/config/app_config.dart` — ตั้งค่า `API_BASE_URL`, `TEAM_ID`, และ timeout 40 วินาที
- `lib/models/common_models.dart` — Models ที่มีการตรวจชนิดข้อมูลเข้มเข้ม (`JsonGuard`, `ApiException`, `DataFormatException`, `MediaAttribution`) **+ `SectionState<T>`/`ParsedListResult<T>`/`ItemParseIssue`** สำหรับ Layer 1/2 Fault Isolation
- `lib/services/api_service.dart` — CRUD Client ครบทั้ง 6 resources, ส่ง `"title"` ทุกครั้งใน `POST`/`PATCH`, ตรวจ `data` Map ไม่เชื่อแค่ HTTP 200, อ่าน `X-Scenario` และ `X-Request-ID`, รองรับ `DemoFaultMode` ครบ 5 โหมด (รวม `slow` 3 วินาที), **บันทึก error ทุกจุดเข้า `ErrorLogService` อัตโนมัติ**
- `lib/services/local_storage_service.dart` — จัดเก็บ Bookmarks, Draft Auto-Save และ Vote Guards บนเครื่องผ่าน `shared_preferences`
- `lib/services/error_log_service.dart` *(ใหม่ v2.0.0)* — Layer 3 In-App Black-Box Diagnostics Log เก็บ error ทุกหมวด (API/JSON/Partial-item/Runtime) พร้อมพิกัด Screen→Section→Endpoint→Record→Field
- `lib/widgets/state_views.dart` — `EmptyStateView`, `ErrorRetryView`, **`SectionErrorBanner`/`PartialParseWarningBanner`** (ใหม่ v2.0.0 — Layer 1/2 UI), `MediaHeaderBanner` (รองรับ `image_url == null` และแสดง credit/license/source_url/license_url ครบ)
- `lib/widgets/error_diagnostics_sheet.dart` *(ใหม่ v2.0.0)* — หน้าจอ Layer 3 แสดง log พร้อม filter ตามหมวดและปุ่มคัดลอกรายงาน
- `lib/widgets/demo_inspector_sheet.dart` — เมนูโหมดเดโม (เปลี่ยน `X-Team-ID` ทดสอบ HTTP 403 และจำลอง Error 4+1 กรณีสด)
- `lib/screens/` — 5 หน้าจอหลัก (`surveys_tab.dart`, `survey_detail_screen.dart`, `issues_tab.dart`, `polls_tab.dart`, `dashboard_tab.dart`) — ทุกหน้าแยกโหลดข้อมูลเป็น `SectionState` อิสระตาม Layer 1
- `lib/main.dart` — ผูก `FlutterError.onError` เข้า `ErrorLogService` (ดัก UI Runtime Error ด้วย) และจัดการ cross-tab handoff (F3 ยกระดับ → F4, F5 คะแนนต่ำ → F3)

---

## 5. การรับมือข้อผิดพลาดและผลทดสอบยืนยัน

1. **ไม่มีข้อมูล (Empty State)**: แสดงข้อความอธิบายพร้อมปุ่มทางไปต่อ (`ล้างตัวกรองทั้งหมด` / `เสนอประเด็นใหม่` / `โหลดข้อมูลใหม่`)
2. **โหลดช้า (`slow` 3 วินาที) / API ขัดข้อง / HTTP 401·403·429·500**: ตั้ง timeout 40 วินาที ล็อกปุ่มระหว่างโหลด แสดง `X-Scenario` และ `X-Request-ID` พร้อมปุ่ม `ลองใหม่อีกครั้ง` — **v2.0.0: พังแยกเฉพาะ Section ที่เสีย ส่วนอื่นในหน้าเดียวกันยังใช้งานได้ปกติ (Layer 1)**
3. **ข้อมูลผิดรูปแบบ (`invalid_json`, `wrong_type`, `missing_field`)**: โยน `DataFormatException` และแสดงหน้า `ข้อมูลจาก API ผิดรูปแบบ` เฉพาะกรณีทุกรายการใน list พังหมด — **v2.0.0: ถ้าพังแค่บางรายการใน list จะข้ามเฉพาะรายการนั้น พร้อมระบุ record `#id` และ field ที่ผิด (Layer 2)** ไม่ล่มและไม่หลอกว่าว่าง
4. **บันทึกพลาด (`POST` / `PATCH` / `DELETE` ล้มเหลว หรือตอบ HTTP 200 แต่ไม่ยืนยัน `data`)**: ล็อกปุ่มกันกดส่งซ้ำ เก็บข้อมูลที่พิมพ์ไว้ทั้งในฟอร์มและ Local Draft เพื่อกดส่งซ้ำได้ทันที — **v2.0.0: F1 สร้างแบบสำรวจ 2 ขั้นตอน กดส่งซ้ำได้เฉพาะขั้นที่พังโดยไม่สร้างซ้ำขั้นที่ผ่านแล้ว**
5. **ไม่รู้ว่าพังจุดไหน (v2.0.0 ใหม่)**: `ErrorDiagnosticsSheet` (ไอคอนแมลงมุมมุมขวาบน AppBar) เก็บ error ทุกจุดในเซสชันพร้อมพิกัด Screen → Section → Endpoint → Record `#id` → Field → Expected/Actual Type และปุ่มคัดลอกรายงานทั้งหมด

### ผลการตรวจสอบล่าสุด (4 ธันวาคม 2569 — v2.0.0)
- `flutter analyze`: **No issues found!**
- `flutter test -r expanded`: **27 / 27 All tests passed!** (เดิม 17 + เพิ่มใหม่ 10 กรณีครอบคลุม 3-Layer Error Isolation และฟีเจอร์เต็มวงจร F1–F5 ทั้งหมด)
- ระหว่างขยายชุดทดสอบ v2.0.0 พบและแก้บั๊กจริง 2 จุดที่ยังไม่เคยถูกตรวจพบมาก่อน (เพราะชุดทดสอบเดิมไม่เคยคอมไพล์ผ่าน): (1) `TextEditingController` ใน `_openEditResponseDialog` ถูก dispose ขณะ dialog ยังปิดไม่เสร็จ ทำให้แอปเด้ง error ตอนแก้ไขคำตอบ, (2) การ์ดในแท็บแบบสำรวจ overflow บนจอหน้าจอแคบ (Chrome Web Mockup 460px) — แก้ทั้งสองจุดแล้วและยืนยันด้วยเทสต์
- **Android 14 Release APK Live Verification (v2.0.0)**: บิลด์ `app-release.apk` ใหม่, ติดตั้งจริงผ่าน `adb install -r` บน Android 14, ทดสอบใช้งานครบ 5 ฟีเจอร์เวอร์ชันอัปเกรด + 3-Layer Error Isolation + `am force-stop` เปิดใหม่ยืนยัน Local Persistence
- Live Browser Visual QA (Playwright Chromium): live HTTP API calls, `0` console errors, `0` page errors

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
  - **v2.0.0**: ออกแบบระบบ Error Localization 3 ชั้น (`ErrorLogService`, `SectionState`, `ParsedListResult`) หลังได้รับฟีดแบคจากอาจารย์ และอัปเกรดฟีเจอร์ F1/F3/F4/F5 ให้เป็นภารกิจครบวงจร
  - เขียนชุดทดสอบอัตโนมัติ 27 กรณี (`test/models_and_api_test.dart`, `test/local_storage_test.dart`, `test/widget_flows_test.dart`, `test/v2_fault_isolation_and_features_test.dart`) และเอกสารประกอบการนำเสนอ
- **การตรวจสอบและทดสอบด้วยตนเอง**:
  - ตรวจสอบ static analysis ด้วย `flutter analyze` (`0 issues`) และรัน `flutter test -r expanded` (`27/27 passed`)
  - ระหว่างตรวจสอบชุดทดสอบ v2.0.0 ที่ AI เขียน พบเองว่ามี 3 จุดเขียนผิด (`test(...)` แทนที่จะเป็น `testWidgets(...)`) ทำให้ไฟล์ทดสอบคอมไพล์ไม่ผ่านมาก่อน จึงแก้ไขและรันยืนยันซ้ำจนผ่านจริงทุกเคส พร้อมพบบั๊กจริงเพิ่มอีก 2 จุดระหว่างแก้ (ดูหมวด 5)
  - ทดสอบเขียน–อ่าน–แก้ไข–ลบกับเซิร์ฟเวอร์จริง (`team-2569-0010`) และตรวจความสะอาดของข้อมูลหลังทดสอบ
  - ทดสอบ build จริงทั้ง Web (`flutter build web`) และ Android APK (`flutter build apk --debug`) พร้อมตรวจสอบหน้าจอจริงทุกแท็บและทำความเข้าใจโค้ดทุกโมดูลเพื่อตอบคำถาม Q&A รายบุคคลได้ครบถ้วน
