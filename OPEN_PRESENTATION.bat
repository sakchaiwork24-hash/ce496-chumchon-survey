@echo off
chcp 65001 >nul
title CE496 Presentation Launcher - เสียงชุมชน (team-2569-0010)
echo ============================================================
echo   CE496 Final Project - เสียงชุมชน (กลุ่มแมวอ้วนน)
echo   กำลังเปิด Android Emulator + หน้าแอป Web + สไลด์ PDF...
echo ============================================================

REM 1. เปิดหน้าแอป Web สำรอง (โหลดทันทีจาก http://127.0.0.1:8080/), สไลด์ PDF และแผนภาพระบบ
start "" "http://127.0.0.1:8080/"
start "" "C:\Users\ds\projects\MaewUan_Submission\MaewUan_team-2569-0010_Slides.pdf"
start "" "C:\Users\ds\projects\chumchon_survey\docs\system_architecture.html"

REM 2. เปิดหน้าต่าง PowerShell รัน flutter analyze + flutter test โชว์ผลสด
start "CE496 Live Tests" powershell -NoExit -Command "cd 'C:\Users\ds\projects\chumchon_survey'; flutter analyze; flutter test -r expanded"

REM 3. เปิดหน้าต่าง Android Emulator test_avd แบบเห็นหน้าต่างจริง (และเปิดแอปให้อัตโนมัติ)
rmdir /s /q "%USERPROFILE%\.android\avd\test_avd.avd\hardware-qemu.ini.lock" 2>nul
del /f /q "%USERPROFILE%\.android\avd\test_avd.avd\*.lock" 2>nul
start "Android Emulator - test_avd" "C:\Users\ds\AppData\Local\Android\Sdk\emulator\emulator.exe" -avd test_avd -no-snapshot-load -no-audio -gpu auto

echo.
echo กำลังรอ Android Emulator บูตเพื่อเปิดแอป "เสียงชุมชน" อัตโนมัติ (~15-20 วินาที)...
:WAIT_BOOT
timeout /t 2 /nobreak >nul
for /f "delims=" %%i in ('adb -s emulator-5554 shell getprop sys.boot_completed 2^>nul') do set BOOT=%%i
if not "%BOOT%"=="1" goto WAIT_BOOT

adb -s emulator-5554 shell pm clear th.ac.bu.ce496.chumchon_survey >nul 2>&1
adb -s emulator-5554 shell am start -n th.ac.bu.ce496.chumchon_survey/.MainActivity
echo.
echo [OK] เปิดแอป "เสียงชุมชน" บน Android Emulator เรียบร้อยแล้ว!
pause
