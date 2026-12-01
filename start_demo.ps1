<#
.SYNOPSIS
    One-click CE496 Final Project Live Demo Launcher (Chumchon Survey / MaewUan).
.DESCRIPTION
    Prepares Flutter PATH, verifies live BU Community API reachability, opens the
    PowerPoint slide deck and interactive architecture diagram, and starts the
    Flutter web app on Chrome with X-Team-ID configured.
.EXAMPLE
    .\start_demo.ps1
    .\start_demo.ps1 -TeamId "team-2569-0010" -RunTests
    .\start_demo.ps1 -SkipDocs
    .\start_demo.ps1 -UseFastWebBuild
#>
[CmdletBinding()]
param(
    [string]$TeamId = "team-2569-0010",
    [switch]$SkipDocs,
    [switch]$RunTests,
    [switch]$UseFastWebBuild,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$ProjectRoot = $PSScriptRoot
$SlidesPptx  = Join-Path $ProjectRoot "docs\CE496_FinalProject_MaewUan.pptx"
$SlidesPdf   = Join-Path $ProjectRoot "docs\CE496_FinalProject_MaewUan.pdf"
$ArchHtml    = Join-Path $ProjectRoot "docs\system_architecture.html"
$QaSheet     = Join-Path $ProjectRoot "docs\QA_CHEATSHEET_1PAGE.md"
$WebBuildDir = Join-Path $ProjectRoot "build\web"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  CE496 Final Project Demo Launcher — เสียงชุมชน (แมวอ้วนน)" -ForegroundColor Cyan
Write-Host "  ผู้จัดทำ: ศักดิ์ชัย ดิษฐสร (1660903475) | Team ID: $TeamId" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 1. Ensure Flutter is on PATH
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    $fallbackFlutter = "C:\src\flutter\bin"
    if (Test-Path (Join-Path $fallbackFlutter "flutter.bat")) {
        $env:Path = "$fallbackFlutter;$env:Path"
        Write-Host "[OK] เพิ่ม Flutter PATH อัตโนมัติ ($fallbackFlutter)" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] ไม่พบคำสั่ง flutter ในเครื่อง กรุณาติดตั้ง Flutter SDK หรือเพิ่มลง PATH" -ForegroundColor Red
        exit 1
    }
} else {
    Write-Host "[OK] พบคำสั่ง Flutter พร้อมใช้งาน" -ForegroundColor Green
}

Set-Location $ProjectRoot

# 2. Quick live API pre-flight check (non-fatal so offline error UI can still be demoed)
$apiPingUrl = "https://buapi.gamification.in.th/api/v1/community-surveys/surveys?page=1&limit=1"
try {
    $resp = Invoke-WebRequest -Uri $apiPingUrl -Headers @{ "X-Team-ID" = $TeamId; "Accept" = "application/json" } -TimeoutSec 8 -UseBasicParsing
    Write-Host "[OK] เชื่อมต่อ BU Community API สำเร็จ (HTTP $($resp.StatusCode) • $TeamId)" -ForegroundColor Green
} catch {
    Write-Host "[WARN] เชื่อมต่อ API กลางไม่สำเร็จในตอนนี้ (ตรวจสอบ Wi-Fi) — แอปยังเปิดได้และจะแสดงหน้า Error/Retry" -ForegroundColor Yellow
}

# 3. Optional repeatable automated verification
if ($RunTests) {
    Write-Host ""
    Write-Host "[STEP] กำลังรัน flutter analyze และ flutter test..." -ForegroundColor Cyan
    if (-not $DryRun) {
        flutter analyze
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        flutter test -r expanded
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } else {
        Write-Host "  [DryRun] flutter analyze && flutter test -r expanded" -ForegroundColor DarkGray
    }
}

# 4. Ensure dependencies are installed
if (-not (Test-Path (Join-Path $ProjectRoot ".dart_tool\package_config.json"))) {
    Write-Host "[STEP] กำลังติดตั้ง dependencies (flutter pub get)..." -ForegroundColor Cyan
    if (-not $DryRun) {
        flutter pub get
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
}

# 5. Open presentation deck & interactive system diagram
if (-not $SkipDocs) {
    Write-Host ""
    Write-Host "[STEP] กำลังเปิดสไลด์นำเสนอและแผนภาพสถาปัตยกรรม..." -ForegroundColor Cyan
    if (Test-Path $SlidesPptx) {
        Write-Host "  -> Slides (PPTX): $SlidesPptx" -ForegroundColor White
        if (-not $DryRun) { Start-Process $SlidesPptx }
    } elseif (Test-Path $SlidesPdf) {
        Write-Host "  -> Slides (PDF) : $SlidesPdf" -ForegroundColor White
        if (-not $DryRun) { Start-Process $SlidesPdf }
    }
    if (Test-Path $ArchHtml) {
        Write-Host "  -> Diagram HTML : $ArchHtml" -ForegroundColor White
        if (-not $DryRun) { Start-Process $ArchHtml }
    }
}

Write-Host ""
Write-Host "[INFO] ไฟล์เอกสารสำรอง:" -ForegroundColor Gray
Write-Host "  • PDF สำรอง : $SlidesPdf" -ForegroundColor Gray
Write-Host "  • โพย Q&A   : $QaSheet" -ForegroundColor Gray
Write-Host "  • ล้างข้อมูลเครื่องก่อนเดโม: กดไอคอนตั้งค่า (มุมขวาบนแอป) -> 'ล้าง Local'" -ForegroundColor Yellow
Write-Host ""

# 6. Launch Flutter App on Chrome
if ($UseFastWebBuild) {
    if (-not (Test-Path (Join-Path $WebBuildDir "index.html"))) {
        Write-Host "[STEP] ยังไม่มี build\web กำลังบิลด์ให้ก่อน..." -ForegroundColor Cyan
        if (-not $DryRun) {
            flutter build web --dart-define="TEAM_ID=$TeamId"
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        }
    }
    $demoUrl = "http://127.0.0.1:8080/"
    Write-Host "[STEP] เปิดโหมด Fast Web Build ที่ $demoUrl (กด Ctrl+C เพื่อหยุดเซิร์ฟเวอร์)" -ForegroundColor Green
    if ($DryRun) {
        Write-Host "  [DryRun] python -m http.server 8080 --bind 127.0.0.1 --directory build\web + open Chrome" -ForegroundColor DarkGray
        exit 0
    }
    Start-Process $demoUrl
    python -m http.server 8080 --bind 127.0.0.1 --directory $WebBuildDir
} else {
    Write-Host "[STEP] กำลังเปิดแอป Flutter สดบน Chrome (--dart-define=TEAM_ID=$TeamId)..." -ForegroundColor Green
    Write-Host "       (กด r = Hot Reload | กด R = Hot Restart | กด q = ปิดแอป)" -ForegroundColor DarkGray
    Write-Host ""
    if ($DryRun) {
        Write-Host "  [DryRun] flutter run -d chrome --dart-define=TEAM_ID=$TeamId" -ForegroundColor DarkGray
        exit 0
    }
    flutter run -d chrome --dart-define="TEAM_ID=$TeamId"
}
