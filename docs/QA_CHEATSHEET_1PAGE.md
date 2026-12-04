# โพยสรุปหน้าเดียวสำหรับสอบปากเปล่า Q&A (6 / 30 คะแนน)

**ผู้จัดทำ**: ศักดิ์ชัย ดิษฐสร (`1660903475`) | **กลุ่ม**: แมวอ้วนน (`team-2569-0010`) | **หัวข้อ**: สำรวจชุมชน (`community-surveys`)

---

## 1. ตัวเลข & คำสั่งที่ต้องจำให้ขึ้นใจ (กรอบนำเสนอ 15 นาที: สไลด์ 4 + เดโม 5.5 + Q&A 5.5)
- **ไฟล์ส่งงานหลัก (v2.0.0)**: Release APK `~50.7 MB` (ฝัง `INTERNET` + ชื่อ `เสียงชุมชน` + `TEAM_ID=team-2569-0010`) · YouTube: `https://youtu.be/cmNaPAX41z8` · GitHub: `sakchaiwork24-hash/ce496-chumchon-survey`
- **คำสั่งติดตั้ง/รัน**: `adb install -r chumchon_survey_team-2569-0010_release.apk` (หลักบน Android) | สำรอง Web: `flutter run -d chrome --dart-define=TEAM_ID=team-2569-0010`
- **6 Resources ที่เชื่อมจริง**: `surveys`, `questions`, `responses`, `issues`, `polls`, `results` (ข้อมูลตั้งต้น 12 รายการ/เส้น)
- **เขียนจริง 3 เส้น (เกินเกณฑ์ 2 เส้น)**: `POST /responses` (F2) · `POST /issues` + `PATCH /issues/:id` (F3) · `PATCH /polls/:id` (F4)
- **Local Storage 3 กลุ่ม (`shared_preferences`)**: `Bookmarks`, `Draft Auto-Save (Survey & Issue)`, `Vote Guards (Issue/Poll/Submitted)`
- **ผลทดสอบ (v2.0.0)**: `flutter analyze` = **0 issues** | `flutter test` = **27/27 ผ่าน** | Android 14 Release APK = **ติดตั้ง/force-stop/CRUD ผ่านครบ + คืนค่าสะอาด 12/12**

---

## 2. แผนที่โค้ด: อาจารย์ถามตรงไหน ชี้ไฟล์ไหนทันที?

| ถ้าอาจารย์ถามเรื่อง... | ชี้ไฟล์ & ชื่อคลาส/เมธอด | คำตอบสั้น 1 ประโยค |
| :--- | :--- | :--- |
| ทำไม Release APK เรียก API บน Android ได้ | `android/app/src/main/AndroidManifest.xml` | เพิ่ม `<uses-permission android:name="android.permission.INTERNET" />` ใน main manifest เพราะ Flutter ใส่ให้เฉพาะโหมด debug ถ้าไม่เพิ่ม Release APK จะต่อเน็ตไม่ได้ |
| ส่ง `X-Team-ID` / เปลี่ยน Team ID | `lib/config/app_config.dart` + `api_service.dart` (`_headers`) | อ่านจาก `--dart-define=TEAM_ID` แนบทุก request และเปลี่ยนสดได้ใน `DemoInspectorSheet` |
| ทำไมภาษาไทยไม่เพี้ยน | `api_service.dart` (`_decodeJsonObject`) | ใช้ `utf8.decode(response.bodyBytes, allowMalformed: false)` ไม่พึ่ง `response.body` |
| กติกา `POST` / `PATCH` | `api_service.dart` (`_writeItem`) | บังคับมี `title` ไม่ว่างทุกครั้ง และตรวจว่า `decoded['data']` เป็น `Map` ไม่เชื่อแค่ HTTP 200 |
| แยก JSON เสียออกจาก Empty | `common_models.dart` (`JsonGuard`) + `state_views.dart` (`ErrorRetryView`) | ฟิลด์ขาด/ชนิดผิดโยน `DataFormatException` ขึ้นการ์ดสีแยกต่างหาก ไม่หลอกผู้ใช้ว่าว่าง |
| บันทึกพลาดไม่ทำข้อความหาย | `survey_detail_screen.dart` (`_submit`), `issues_tab.dart` (`_submit`) | ล็อก `_isSubmitting` กันกดซ้ำ; ใน `catch` ไม่ล้าง TextField และเรียก `_persistDraft()` ซ้ำ |
| รูป `image_url == null` + เครดิต | `common_models.dart` (`MediaAttribution`) + `state_views.dart` (`MediaHeaderBanner`) | แปลง relative URL กับ `apiBaseUrl`; ถ้าเป็น `null` แสดงแบนเนอร์ไล่เฉด; มีภาพโชว์ครบ 4 ฟิลด์อ้างอิง |
| ข้อมูลอยู่รอดหลังรีเฟรช (`F5`) | `lib/services/local_storage_service.dart` | เก็บผ่าน `shared_preferences` (Web=`localStorage`, Android=`SharedPreferences`) คีย์ขึ้นต้น `ce496_` |
| แท็บ Dashboard อัปเดตอัตโนมัติ | `lib/main.dart` (`_refreshSignal`) + `dashboard_tab.dart` | ทุกครั้งที่เขียนสำเร็จเรียก `onDataMutated()` เพิ่ม `_refreshSignal` ให้ทุกแท็บรีโหลดและโชว์ทั้ง `/results` + `API จริง X คำตอบ` |
| ทำไมใช้ `package:material_ui` | `pubspec.yaml` + ทุกไฟล์หน้าจอ | เครื่องใช้ Flutter `3.50.1` ที่ `flutter create` แยก `material_ui` และเตือน deprecate `flutter/material.dart` (widget ภายในเหมือนที่เรียนทุกอย่าง) |
| F3 (ประเด็น) ต่างจาก F4 (โพล) ยังไง | `issues_tab.dart` vs `polls_tab.dart` | **F3** = เสนอปัญหาใหม่ (`POST /issues`) + กรองสถานะ/เรียงตามโหวต; **F4** = ลงมติหลายตัวเลือกที่ต่อยอดจาก `issue_id` + สัดส่วน % + วันปิดโหวต |
| ทำไมมีปุ่ม `DemoInspector` ในแอป | `demo_inspector_sheet.dart` | เป็น **Dev/Demo Tool** ช่วยโชว์ Error 4+1 เคส + HTTP 403 จริงในวันตรวจ (โค้ดรับ Error จริงจากเซิร์ฟเวอร์ครบแล้ว และใน Production จะปิดด้วย feature flag) |

---

## 3. แนวตอบคำถามวิเคราะห์ปัญหา & เสนอวิธีแก้ (4 จาก 6 คะแนน!)

1. **ปัญหา Race Condition ตอนโหวต (`PATCH vote_count + 1`)**
   - *วิเคราะห์*: คำนวณฝั่ง client แล้วส่ง `PATCH` หาก 2 คนโหวตพร้อมกันอาจเกิด Lost Update
   - *วิธีแก้*: เปลี่ยน Backend เป็น atomic endpoint (`POST /issues/:id/upvote`) หรือใช้ `ETag`/`version` Optimistic Locking + ตาราง `votes(user_id, target_id)` unique constraint
2. **ข้อจำกัดการกันโหวตซ้ำด้วย `shared_preferences`**
   - *วิเคราะห์*: กันได้เฉพาะเครื่อง/เบราว์เซอร์เดิม ถ้าล้าง cache หรือเปลี่ยนเครื่องจะโหวตซ้ำได้
   - *วิธีแก้*: เพิ่มระบบ Auth (LINE Login / OTP / OAuth2) แล้วบังคับ 1 คน 1 สิทธิ์ที่ฝั่ง Server
3. **ข้อจำกัดการโหลดข้อมูลเมื่อชุมชนโต (1,000+ รายการ)**
   - *วิเคราะห์*: ปัจจุบันดึง `page=1&limit=100` มากรองฝั่ง client และ `IndexedStack` โหลดทุกแท็บพร้อมกันตอนเปิด
   - *วิธีแก้*: ใช้ Server-side pagination + Infinite Scroll, ส่ง `search`/`status` ไปกรองฝั่ง API พร้อม Debounce 300ms (มีพารามิเตอร์รองรับใน `api_service.dart` แล้ว), และทำ Lazy-load เฉพาะแท็บที่เปิดจริง
4. **เปิดเผยการใช้ AI (AI Disclosure)**
   - *พูดตรงๆ*: ใช้ Antigravity AI ช่วยสำรวจ API schema, ร่างโครงสร้างโค้ด/ชุดทดสอบ และทำเอกสาร แต่ตรวจสอบและรันทดสอบจริงเองทั้งหมด (`flutter analyze`, `17/17 tests`, Live API, Chrome Web/APK) และเข้าใจการทำงานทุกไฟล์ในโปรเจกต์

---

## 4. ลำดับคลิกเดโมสด 6 ขั้นตอน (5.5 นาทีบน Android Release APK `test_avd`)
1. **F1 สำรวจ (40 วิ)**: ค้นหา `"ความสะอาด"` (หรือ `"12/1"`) → ล้าง → กรองชุมชน → **ปักหมุด** การ์ดแรก → กดชิป `ปักหมุด (1)`
2. **F2 ทำแบบสำรวจ (1.25 นาที)**: ชี้การ์ดเชื่อมโยง (`/results` + `/issues`) → เลือกคะแนน+พิมพ์ข้อความ → กดย้อนกลับโชว์ป้าย `มีร่างค้างไว้` → **ปัดปิดแอปออกจาก Recent Apps แล้วเปิดแอป `"เสียงชุมชน"` ใหม่** → โชว์ปักหมุด+กู้ร่างอัตโนมัติ → กดส่งจริงโชว์ `รหัส #<id>`
3. **F3 ประเด็น (50 วิ)**: กด `สนับสนุน (+1)` (ยอดเพิ่ม + ล็อก `โหวตแล้ว`) → กด FAB `เสนอประเด็นใหม่` → ส่งจริง
4. **F4 โพลโหวต (30 วิ)**: ชี้ `จากประเด็น:` → เลือกตัวเลือก → กด `ยืนยันโหวต` (เปอร์เซ็นต์เปลี่ยน + ล็อก `คุณโหวตแล้ว`)
5. **F5 สรุปผล (30 วิ)**: ชี้ `API จริง 13 คำตอบ` และ `ประเด็นชุมชน 13 เรื่อง` ที่เพิ่มสด + การ์ด `หัวข้อควรเร่งปรับปรุงอันดับ 1` + ความเห็นล่าสุดที่เพิ่งพิมพ์
6. **Demo Inspector (`tune` มุมขวาบน · 1.75 นาที)**: กดไล่ `Empty` → `Malformed JSON` → `Network Error` → `Write Failure (โชว์ข้อความไม่หาย)` → `ใส่รหัสผิด (HTTP 403 จริง)` → กด `คืนค่าปกติ`

---

## 5. v2.0.0 — อัปเดตแก้ฟีดแบคอาจารย์ (รู้จุดพัง + ฟีเจอร์บางเกินไป)

| อาจารย์ถาม | ชี้ไฟล์ & คลาส | คำตอบสั้น 1 ประโยค |
| :--- | :--- | :--- |
| รู้ได้ยังไงว่าพังตรงไหน ไม่ใช่ทั้งหน้า | `common_models.dart` (`SectionState`) + `state_views.dart` (`SectionErrorBanner`) | ทุกหน้าแยกโหลดแต่ละ API เป็น `SectionState` อิสระ ส่วนไหนพังขึ้น banner เฉพาะส่วนนั้น ส่วนอื่นใช้งานต่อได้ |
| ถ้า list มีบางรายการเสีย ทำยังไง | `common_models.dart` (`ParsedListResult`, `ItemParseIssue`) | ข้ามเฉพาะรายการที่ field ผิด type พร้อมระบุ record `#id` + field ที่เสีย ไม่ทิ้งทั้ง list (throw จริงเฉพาะพังหมดทุกตัว) |
| ดู log error รวมได้ที่ไหน | `error_log_service.dart` + `error_diagnostics_sheet.dart` | ไอคอนแมลงมุม (`bug_report`) มุมขวาบน AppBar เปิด log ทุก error ในเซสชันพร้อมคัดลอกรายงานได้ |
| F3 ทำอะไรเพิ่มจาก v1 | `issues_tab.dart` (`_advanceStatus`, `escalate_issue_poll_<id>`) | เลื่อนสถานะ `proposed→reviewing→approved` ผ่าน `PATCH /issues/:id` จริง และกดยกระดับส่งต่อไปเปิดร่างโพลใน F4 อัตโนมัติ |
| ทำไมเพิ่งแก้คืนก่อนส่ง | — | อาจารย์ให้ feedback หลังพรีเซนต์และเปิดให้แก้ส่งใหม่ก่อน 23:59 คืนเดียวกัน จึงอัปเกรดเป็น v2.0.0 ตรงจุดที่ถูกทัก |
