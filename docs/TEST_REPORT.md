# รายงานผลการทดสอบระบบที่ทำซ้ำได้ (Repeatable Test Report)

- **โครงงาน**: เสียงชุมชน (`chumchon_survey`) — CE496 / CE454 Final Project
- **ผู้จัดทำ**: ศักดิ์ชัย ดิษฐสร (รหัสนักศึกษา `1660903475`)
- **กลุ่ม**: แมวอ้วนน (Solo Developer — 1 คน) | **Team ID**: `team-2569-0010`
- **API ปลายทาง**: `https://buapi.gamification.in.th/api/v1/community-surveys/*`
- **สภาพแวดล้อมทดสอบ**: Flutter `3.50.1` · Dart `3.14.0` · Android SDK `36.1.0` · Android 14 Emulator (`test_avd`, 1080×2400) · OpenJDK `21` · Chrome Web
- **วันที่ตรวจสอบล่าสุด**: 4 ธันวาคม 2569
- **หลักฐานวิดีโอทดสอบจริง (YouTube)**: [https://youtu.be/4eQJ00W8VA4](https://youtu.be/4eQJ00W8VA4)

---

## 1. คำสั่งสำหรับรันทดสอบซ้ำด้วยตนเอง (Repeatable Commands)

อาจารย์หรือผู้ตรวจสามารถรันคำสั่งต่อไปนี้ในโฟลเดอร์ `chumchon_survey` เพื่อยืนยันผลซ้ำได้ทันที (ชุดทดสอบอัตโนมัติใช้ `MockClient` และ `SharedPreferences.setMockInitialValues({})` จึงไม่สร้างข้อมูลขยะบนเซิร์ฟเวอร์จริง):

```bash
flutter pub get
flutter analyze
flutter test -r expanded
flutter build apk --release --dart-define=TEAM_ID=team-2569-0010
adb install -r build/app/outputs/flutter-apk/app-release.apk
flutter build web --dart-define=TEAM_ID=team-2569-0010
```

---

## 2. สรุปภาพรวมผลการตรวจสอบ (Executive Summary)

| รายการตรวจสอบ | เครื่องมือ / คำสั่ง | ผลลัพธ์จริง | สถานะ |
| :--- | :--- | :--- | :---: |
| **Static Analysis & Lint** | `flutter analyze` | `No issues found!` (0 errors, 0 warnings, 0 infos) | PASS |
| **Automated Unit & Widget Tests** | `flutter test -r expanded` | **17 / 17 ผ่านทั้งหมด** (12 วินาที) | PASS |
| **Android Universal Release APK** | `flutter build apk --release --dart-define=TEAM_ID=team-2569-0010` | `√ Built app-release.apk` (**49.9 MB**, SHA256 `32927D82...87A2B5F`, ฝังสิทธิ์ `INTERNET` + ชื่อแอป `เสียงชุมชน`) | PASS |
| **Android 14 Live Install & E2E Run** | `adb install -r` บน Emulator `test_avd` (Android 14) | ติดตั้งสำเร็จ, ครบ 5 ฟีเจอร์ + `am force-stop` เปิดใหม่ยืนยัน Local Persistence + เขียนจริง 3 เส้น + Error 4+1 & HTTP 403 + คืนค่า API สะอาด 12/12 | PASS |
| **Live CORS Preflight** | `OPTIONS /community-surveys/responses` | HTTP `204`, Allow-Origin `*`, Allow-Headers ครบ `X-Team-ID` | PASS |
| **Live Reversible Write Smoke Test** | `POST → GET → PATCH → DELETE` (Live API) | ผ่านครบ 3 เส้นเขียน (`responses`, `issues`, `polls`) และลบคืนค่า 12 รายการตั้งต้น | PASS |
| **Live Chrome Web Visual QA** | Playwright Chromium (`430×900 @2x`) | 14 live API GET `200 OK`, `0` console errors, `0` page errors, 6 หน้าจอชัดเจน | PASS |
| **Production Web Build** | `flutter build web --dart-define=TEAM_ID=...` | `√ Built build\web` (icon font tree-shaken 99.6%) | PASS |

---

## 3. รายละเอียดชุดทดสอบอัตโนมัติ 17 กรณี (`flutter test -r expanded`)

### 3.1 Unit Tests — API Service & Strict Models (`test/models_and_api_test.dart`: 7/7 ผ่าน)

| # | ชื่อกรณีทดสอบ | สิ่งที่ตรวจสอบ | เกณฑ์ Rubric ที่ครอบคลุม | ผล |
| :-: | :--- | :--- | :--- | :-: |
| 1 | `parses Thai UTF-8 surveys and sends X-Team-ID header` | แนบ `X-Team-ID: team-2569-0010`, ถอดรหัส UTF-8 ภาษาไทย, แปลง relative `image_url`, อ่าน `image_credit`/`image_license` | API Auth + UTF-8 + Media Attribution | PASS |
| 2 | `throws DataFormatException on invalid_json (never empty)` | JSON เสียโยน `DataFormatException` พร้อมเก็บ `X-Scenario` และ `X-Request-ID` | Error เคส 3 (Malformed ≠ Empty) | PASS |
| 3 | `throws DataFormatException on wrong_type and missing_field` | ฟิลด์ `title` เป็น `int` หรือขาด `data` List ถูกจับได้ทุกกรณี | Error เคส 3 (Schema Guard) | PASS |
| 4 | `throws ApiException with metadata on HTTP 403 TEAM_NOT_REGISTERED` | แยกโค้ด `TEAM_NOT_REGISTERED` + `statusCode: 403` + `X-Request-ID` | Error เคส 2 (HTTP Auth Error) | PASS |
| 5 | `PATCH /issues/:id and PATCH /polls/:id always send non-empty title` | ยืนยันว่าทั้งสองเส้น `PATCH` ส่งฟิลด์ `title` ไม่ว่างตามสเปก BU API | API Write Rules | PASS |
| 6 | `does not trust HTTP 200 with empty list on POST write fault` | เมื่อเซิร์ฟเวอร์ตอบ HTTP `200` แต่ `data: []` (โหมด `empty`) แอปปฏิเสธไม่ถือว่าบันทึกสำเร็จ | Error เคส 4 (Write Verification) | PASS |
| 7 | `DemoFaultMode.slow delays GET and POST then completes cleanly` | ยืนยันโหมด `slow` หน่วงทั้ง `GET` และ `POST` ก่อนส่งคำขอจริง และอ่าน `image_license_url` ครบ | Error เคส 2 (Slow) + License URL | PASS |

### 3.2 Unit Tests — Local Storage Persistence (`test/local_storage_test.dart`: 3/3 ผ่าน)

| # | ชื่อกรณีทดสอบ | สิ่งที่ตรวจสอบ | เกณฑ์ Rubric ที่ครอบคลุม | ผล |
| :-: | :--- | :--- | :--- | :-: |
| 8 | `bookmarks persist across separate service instances` | ปักหมุดแล้วสร้าง `LocalStorageService` ใหม่จำลองเปิดแอปใหม่ ค่าปักหมุดยังอยู่ครบ | Local Storage (Survives Restart) | PASS |
| 9 | `survey draft auto-save restores and clears properly` | บันทึกร่างคะแนน + ข้อความภาษาไทย กู้คืนได้ครบ และล้างออกหลังส่งสำเร็จ | Local Draft Auto-Save (F2) | PASS |
| 10 | `issue draft & duplicate vote guards persist reliably` | บันทึกร่างประเด็นใหม่, ประวัติ `upvoteIssue`, และประวัติ `votePoll` อยู่รอดหลังรีสตาร์ต | Local Vote Guard & Draft (F3/F4) | PASS |

### 3.3 Widget Integration Tests — ครบทั้ง 5 ฟีเจอร์และ 4 เคสข้อผิดพลาด (`test/widget_flows_test.dart`: 7/7 ผ่าน)

| # | ชื่อกรณีทดสอบ | สิ่งที่ตรวจสอบ | เกณฑ์ Rubric ที่ครอบคลุม | ผล |
| :-: | :--- | :--- | :--- | :-: |
| 11 | `displays distinct Malformed Data error (not Empty State)` | JSON เสียขึ้นการ์ด `"ข้อมูลจาก API ผิดรูปแบบ"` พร้อมปุ่ม `"ลองใหม่อีกครั้ง"` | Error เคส 3 (UI Separation) | PASS |
| 12 | `displays Empty State with actionable button when API returns []` | รายการว่างขึ้น `"ยังไม่มีแบบสำรวจชุมชนในขณะนี้"` + ปุ่ม `"โหลดข้อมูลใหม่"` | Error เคส 1 (Empty + Action) | PASS |
| 13 | `network error shows Retry button and recovers when retried` | HTTP `500` ขึ้นการ์ดข้อผิดพลาด -> กด `"ลองใหม่อีกครั้ง"` -> โหลดรายการกลับมาสำเร็จ | Error เคส 2 (Retry Recovery) | PASS |
| 14 | `Feature 2: shows linked context, preserves form on write failure, then succeeds` | แสดงการ์ดเชื่อมโยง `/results` + `/issues`; จำลองบันทึกพลาดข้อความ+ร่างยังอยู่ครบ -> กดส่งใหม่สำเร็จและยืนยันรหัส `#99` | Feature 2 + Multi-Resource + Error เคส 4 | PASS |
| 15 | `Feature 3: IssuesTab creates issue (preserving draft on failure) & upvotes once` | โหวตสนับสนุน (`24 → 25`, ล็อก `"โหวตแล้ว"`) + สร้างประเด็นใหม่ (เก็บฟอร์มเมื่อพัง → ส่งสำเร็จ `POST /issues`) | Feature 3 + Write + Vote Guard | PASS |
| 16 | `Feature 4: PollsTab retains choice on write failure, votes PATCH /polls/:id, locks duplicate vote` | จำลองโหวตพังตัวเลือกยังอยู่ -> ส่ง `PATCH /polls/1` อัปเดตเป็น `13 (42%)` และขึ้นป้าย `"คุณโหวตแล้ว"` | Feature 4 + Write + Vote Guard | PASS |
| 17 | `Feature 5: DashboardTab displays both synthetic summary KPIs and live /responses metrics` | แสดงครบทั้งคะแนนเฉลี่ยรวม (`4.10 / 5`), ค่าเฉลี่ยจริง (`API จริง 4.00/5`), ยอดรวม (`42`), จำนวนคำตอบจริง (`API จริง 1 คำตอบ`) | Feature 5 (Dual KPI Dashboard) | PASS |

---

## 4. ผลทดสอบกับเซิร์ฟเวอร์จริง (Live API Reversible Smoke Test)

ทดสอบยิงตรงไปยัง `https://buapi.gamification.in.th/api/v1/community-surveys/*` ด้วย `X-Team-ID: team-2569-0010`:

1. **CORS Preflight (`OPTIONS /responses`)**: ได้รับ HTTP `204` พร้อม `Access-Control-Allow-Origin: *`, `Access-Control-Allow-Methods: GET, POST, PATCH, DELETE, OPTIONS`, `Access-Control-Allow-Headers: Content-Type, X-Team-ID, Authorization` (ยืนยันว่ารันบน Chrome Web ไม่มีปัญหา CORS)
2. **Feature 2 Write (`POST /responses` → `GET /responses` → `DELETE`)**:
   - สร้างคำตอบภาษาไทยสำเร็จ HTTP `201` (`id: 4e15595118ea`), `GET /responses` ยืนยันยอดเพิ่มจาก `12 → 13`, ลบออกด้วย `DELETE` กลับเป็น `12`
3. **Feature 3 Write (`POST /issues` → `PATCH /issues/:id` → `DELETE`)**:
   - สร้างประเด็นใหม่สำเร็จ HTTP `201` (`id: 152812e82900`), อัปเดตโหวต `PATCH` พร้อม `title` สำเร็จ HTTP `200` (`vote_count: 1 → 2`), ลบออกด้วย `DELETE` กลับเป็น `12`
4. **Feature 4 Write (`POST /polls` → `PATCH /polls/:id` → `DELETE`)**:
   - สร้างโพลชั่วคราวสำเร็จ HTTP `201` (`id: 0f19571b12a3`), โหวต `PATCH` พร้อม `title` สำเร็จ HTTP `200` (`vote_counts: [10, 5] → [10, 6]`), ลบออกด้วย `DELETE` กลับเป็น `12`
5. **Post-Cleanup Verification**: ตรวจสอบทุก resource (`surveys`, `questions`, `responses`, `issues`, `polls`, `results`) คงเหลือข้อมูลตั้งต้นสะอาดตรง `12` รายการต่อเส้น ไม่มีข้อมูลทดสอบตกค้าง

---

## 5. ผลตรวจคุณภาพหน้าจอจริงบนเบราว์เซอร์ (Live Visual QA)

เปิด `build/web` ผ่าน Playwright Chromium ขนาดมือถือ `430×900` (`deviceScaleFactor: 2`) เชื่อมต่อ API จริง `team-2569-0010`:
- บันทึกคำขอ API จริงทั้งหมด **14 Requests** — ได้ `HTTP 200 OK` ทั้งหมด (`0` failed requests)
- `0` Console Errors และ `0` Uncaught Page Errors
- **ข้อบกพร่องที่ตรวจพบและแก้ไขระหว่าง Visual QA**: รอบแรกพบข้อความรองบนการ์ด KPI ของ `DashboardTab` ถูกตัดท้าย (`...`) บนจอแคบ 430px จึงปรับขนาด padding/avatar และข้อความเป็น `API จริง 3.75/5` / `API จริง 12 คำตอบ` แล้วรันทดสอบ + บิลด์ + จับภาพยืนยันใหม่จนแสดงครบถ้วน 100%
- ภาพหน้าจอหลักฐานทั้งหมดเก็บอยู่ที่ `docs/screenshots/01_surveys_tab.png` ถึง `06_demo_inspector.png`
