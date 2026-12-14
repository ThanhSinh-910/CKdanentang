param(
    [int]$DurationSeconds = 210,
    [string]$OutputFile = "deliverables\video\DNGO-Demo-HD.mp4"
)

$adb = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
if (-not (Test-Path $adb)) {
    Write-Error "Không tìm thấy adb.exe tại $adb"
    exit 1
}

$devices = & $adb devices | Select-String -Pattern "\bdevice$"
if (-not $devices) {
    Write-Error "Không có thiết bị Android hoặc Emulator nào đang kết nối qua ADB. Hãy cắm cáp USB (bật USB Debugging) hoặc mở Emulator từ Android Studio."
    exit 1
}

$apk = "deliverables\builds\DNGO-v1.0.0-signed.apk"
if (Test-Path $apk) {
    Write-Host "Cài đặt bản Production-Signed APK: $apk..." -ForegroundColor Cyan
    & $adb install -r $apk
}

Write-Host "Mở ứng dụng DNGO..." -ForegroundColor Cyan
& $adb shell am start -n com.dngo.app/.MainActivity

$remotePath = "/sdcard/dngo_demo_hd.mp4"
Write-Host "Bắt đầu quay video HD tối đa $DurationSeconds giây (nhấn Ctrl+C sớm để dừng hoặc chờ hết giờ)..." -ForegroundColor Green
& $adb shell screenrecord --size 720x1560 --bit-rate 5000000 --time-limit $DurationSeconds $remotePath

Start-Sleep -Seconds 2
$outDir = Split-Path -Parent $OutputFile
if ($outDir -and -not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
}
& $adb pull $remotePath $OutputFile
& $adb shell rm -f $remotePath

if (Test-Path $OutputFile) {
    $mb = [math]::Round((Get-Item $OutputFile).Length / 1MB, 2)
    Write-Host "Đã lưu video thành công: $OutputFile ($mb MB)" -ForegroundColor Green
} else {
    Write-Error "Không thể kéo file video về $OutputFile"
    exit 1
}
