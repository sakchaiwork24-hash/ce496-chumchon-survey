# เสียงชุมชน (Chumchon Survey) — CE496 Final Project

แอปพลิเคชัน **สำรวจชุมชน (Community Surveys)** พัฒนาด้วย **Flutter (Material 3)** เชื่อมต่อกับ **Community API Lab** (`https://buapi.gamification.in.th`) แบบครบวงจร

- **วิชา**: CE496 / CE454 Mobile Application Development (ปีการศึกษา 2569 ภาคเรียนที่ 1 — Bangkok University)
- **กลุ่ม**: แมวอ้วนน (Solo Developer — 1 คน)
- **Team ID**: `team-2569-0010`
- **หัวข้อโครงงาน**: สำรวจชุมชน (`community-surveys`)
- **กำหนดนำเสนอ**: 4 ธันวาคม 2569

---

## 1. วิธีติดตั้งและรันโปรเจกต์

### ความต้องการของระบบ
- **Flutter SDK**: 3.50+ (Dart 3.14+)
- **Chrome** (สำหรับรัน Web) และ/หรือ **Android SDK + JDK 21** (สำหรับ build/รัน Android APK)

### ขั้นตอนรันแอป
```bash
cd chumchon_survey
flutter pub get

# รันบน Chrome Web (ตามคู่มืออาจารย์)
flutter run -d chrome --dart-define=TEAM_ID=team-2569-0010

# หรือ build เป็น Android APK
flutter build apk --debug --dart-define=TEAM_ID=team-2569-0010

# รันตรวจสอบโค้ดและชุดทดสอบอัตโนมัติ
flutter analyze
flutter test -r expanded
```

> หมายเหตุ: หากไม่ระบุ `--dart-define=TEAM_ID=...` แอปจะใช้ค่าเริ่มต้น `team-2569-0010` และสามารถเปลี่ยน `X-Team-ID` สดระหว่างเดโมได้ที่ไอคอนตั้งค่า (`tune`) มุมขวาบนของ AppBar

---

## 2. สรุป 5 ฟีเจอร์หลักตามเกณฑ์โครงงาน (`criteria.pdf`)

| # | ฟีเจอร์หลัก | ภารกิจผู้ใช้และกติกา | API & ข้อมูลบนเครื่อง | ผลลัพธ์ที่ตรวจสอบได้จริง |
| :--- | :--- | :--- | :--- | :--- |
| **1** | **ค้นหา กรอง และปักหมุดแบบสำรวจ** | ค้นหาด้วยคำค้น กรองตามชื่อชุมชน (`location.name`) หรือเฉพาะรายการที่ปักหมุด | `GET /surveys` + `shared_preferences` (Bookmarks) | ปักหมุดแล้วรีเฟรช/ปิดแอปเปิดใหม่ รายการปักหมุดและตัวกรองยังอยู่ครบ |
| **2** | **ทำแบบสำรวจพร้อมบันทึกร่างอัตโนมัติ** | โหลดคำถามที่ผูกกับ `survey_id` ตรวจคะแนนบังคับ (`minimum..maximum`) บันทึกร่างอัตโนมัติระหว่างพิมพ์ และส่งคำตอบ | `GET /questions`, `GET & POST /responses` + Local Draft Auto-Save | ปิดหน้า/รีเฟรชเปิดใหม่ร่างคำตอบไม่หาย; เมื่อส่งแล้วโหลด `/responses` กลับมาแสดงคำตอบใหม่พร้อมรหัส `#id` ทันที |
| **3** | **เสนอประเด็นชุมชนและโหวตสนับสนุน** | กรองประเด็นตามสถานะ (`proposed/reviewing/approved`) เรียงตามคะแนนโหวต/ความเร่งด่วน เสนอเรื่องใหม่ (มีร่างอัตโนมัติ) และกดโหวตสนับสนุน (+1) พร้อมกันโหวตซ้ำ | `GET /surveys`, `GET, POST & PATCH /issues` + Local Issue Draft & Vote Guard | เห็นประเด็นใหม่และยอด `vote_count` ที่เพิ่มขึ้นจริงหลังโหลดกลับจาก API |
| **4** | **โหวตโพลตัดสินใจชุมชนแบบเรียลไทม์** | แสดงโพลที่เชื่อมโยงกับ `issue_id` พร้อมสัดส่วนเปอร์เซ็นต์ ตรวจสถานะเปิดโหวต กันโหวตซ้ำ และส่งผลโหวต | `GET /issues`, `GET & PATCH /polls/:id` + Local Poll Vote History | โหลด `/polls` กลับมาแสดงจำนวนโหวตและเปอร์เซ็นต์ที่อัปเดตทันที |
| **5** | **แดชบอร์ดสรุปผลและเปรียบเทียบคะแนน** | สรุป KPI รวม ค้นหาหัวข้อที่ได้คะแนนต่ำสุดที่ควรเร่งปรับปรุง เปรียบเทียบคะแนนรายชุมชน และแสดงความคิดเห็นล่าสุด | `GET /results`, `GET /responses`, `GET /surveys`, `GET /issues` | แถบคะแนนเฉลี่ยและฟีดความคิดเห็นสะท้อนคำตอบล่าสุดจาก Feature 2 ทันที |

---

## 3. สถาปัตยกรรมและแผนผังความสัมพันธ์ข้อมูล (6 API Resources)

```mermaid
flowchart TD
    APP["Flutter Material 3 App\n(4 Tabs + Detail Screen)"] --> API["CommunitySurveyApiService\n(http + utf8.decode + 40s timeout\nHeader: X-Team-ID)"]
    APP --> LOC["LocalStorageService\n(shared_preferences:\nBookmarks / Drafts / Vote Guards)"]

    API --> S["GET /community-surveys/surveys"]
    API --> Q["GET /community-surveys/questions\n(survey_id)"]
    API --> R["GET & POST /community-surveys/responses\n(survey_id, question_id)"]
    API --> I["GET, POST & PATCH /community-surveys/issues\n(survey_id)"]
    API --> P["GET & PATCH /community-surveys/polls\n(issue_id)"]
    API --> RES["GET /community-surveys/results\n(survey_id)"]
```

### โครงสร้างไฟล์หลัก
- `lib/config/app_config.dart` — ตั้งค่า `API_BASE_URL`, `TEAM_ID`, และ timeout 40 วินาที
- `lib/models/` — Models ที่มีการตรวจชนิดข้อมูลเข้มงวด (`JsonGuard`, `ApiException`, `DataFormatException`, `MediaAttribution`)
- `lib/services/api_service.dart` — CRUD Client ครบทั้ง 6 resources, ส่ง `"title"` ทุกครั้งใน `POST`/`PATCH`, ตรวจ response schema ไม่ดูแค่ HTTP 200, อ่าน `X-Scenario` และ `X-Request-ID`
- `lib/services/local_storage_service.dart` — จัดเก็บ Bookmarks, Draft Auto-Save และ Vote Guards บนเครื่องผ่าน `shared_preferences`
- `lib/widgets/state_views.dart` — UI รองรับ Empty State, Network/HTTP Error + Retry, Malformed JSON (แยกจาก Empty ชัดเจน), และ `MediaHeaderBanner` รองรับ `image_url == null` พร้อมแสดงเครดิต/ใบอนุญาตเมื่อมีภาพ
- `lib/widgets/demo_inspector_sheet.dart` — เมนูโหมดเดโม (เปลี่ยน `X-Team-ID` ทดสอบ HTTP 403 และจำลอง Error 4 กรณีสด)
- `lib/screens/` — 5 หน้าจอหลัก (`surveys_tab.dart`, `survey_detail_screen.dart`, `issues_tab.dart`, `polls_tab.dart`, `dashboard_tab.dart`)

---

## 4. การรับมือข้อผิดพลาดและวิธีเดโม 4 กรณีในวันนำเสนอ

1. **ไม่มีข้อมูล (Empty State)**: แสดงข้อความอธิบายพร้อมปุ่มทางไปต่อ (เช่น "ล้างตัวกรองทั้งหมด" / "เสนอประเด็นใหม่" / "โหลดข้อมูลใหม่")
2. **โหลดช้า / API ขัดข้อง / HTTP 401·403·429·500**: ตั้ง timeout 40 วินาที แสดงรหัสอ้างอิง `X-Scenario` และ `X-Request-ID` พร้อมปุ่ม "ลองใหม่อีกครั้ง"
3. **ข้อมูลผิดรูปแบบ (`invalid_json`, `wrong_type`, `missing_field`)**: โยน `DataFormatException` และแสดงหน้า "ข้อมูลจาก API ผิดรูปแบบ" (ไม่ล่ม และไม่หลอกผู้ใช้ว่า "ไม่มีข้อมูล")
4. **บันทึกพลาด (`POST` / `PATCH` ล้มเหลว หรือตอบ HTTP 200 แต่ไม่ยืนยัน `data`)**: ล็อกปุ่มกันกดส่งซ้ำระหว่างรอ, เก็บข้อความที่พิมพ์ไว้ทั้งบนหน้าจอและใน Local Draft เพื่อให้กดส่งซ้ำได้ทันที

> **การสาธิตสด**: กดไอคอนตั้งค่า (`tune`) มุมขวาบนของ AppBar เพื่อสลับโหมดทดสอบทั้ง 4 กรณี หรือกดปุ่ม `"ใส่รหัสผิด (ทดสอบ HTTP 403)"` เพื่อทดสอบสิทธิ์ `TEAM_NOT_REGISTERED` กับเซิร์ฟเวอร์จริงได้ทันที

---

## 5. รายงานการใช้เครื่องมือ AI (AI Disclosure ตามเกณฑ์หน้า 8)

- **เครื่องมือที่ใช้**: Antigravity AI Assistant
- **ส่วนที่ให้ AI ช่วย**:
  - ตรวจสอบ API Catalog / Schema ของ `buapi.gamification.in.th/api/v1/community-surveys/*` และวิเคราะห์เกณฑ์คะแนนจาก `criteria.pdf`
  - ออกแบบสถาปัตยกรรมโมเดล Strict JSON Validation (`JsonGuard`), ชั้นบริการ `CommunitySurveyApiService`, `LocalStorageService` และหน้าจอ Flutter Material 3 ทั้ง 5 ฟีเจอร์
  - เขียนชุดทดสอบอัตโนมัติ (`test/models_and_api_test.dart`, `test/local_storage_test.dart`, `test/widget_flows_test.dart`)
- **การตรวจสอบและทดสอบด้วยตนเอง**:
  - ตรวจสอบ static analysis ด้วย `flutter analyze` (0 issues)
  - รันชุดทดสอบอัตโนมัติด้วย `flutter test -r expanded` ครอบคลุม UTF-8 parsing, Local persistence, Error handling ทั้ง 4 กรณี และ Write-failure retention
  - ทดสอบ build จริงทั้ง Web (`flutter build web`) และ Android APK (`flutter build apk --debug`) พร้อมตรวจสอบโครงสร้างโค้ดให้สอดคล้องกับเนื้อหาวิชา CE496 เพื่อให้สามารถอธิบายการทำงานทุกโมดูลด้วยตนเองได้ครบถ้วน
