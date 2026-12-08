# Build va cai app len may gia lap Android.
# Gradle khong chay duoc trong thu muc co dau ("Đấu thầu") nen script chep ma sang C:\Users\<ban>\siam-build roi build o do.
# Chay: powershell -ExecutionPolicy Bypass -File scripts\build-android.ps1
param(
  [string]$Flutter = "C:\dev\flutter\bin\flutter.bat",
  [string]$ApiBase = "http://10.0.2.2:8080"   # 10.0.2.2 = may tinh cua ban, nhin tu may gia lap
)
$src = Join-Path $PSScriptRoot "..\mobile"
$dst = Join-Path $env:USERPROFILE "siam-build\mobile"
robocopy $src $dst /MIR /XD build .dart_tool .gradle /NFL /NDL /NJH /NJS | Out-Null
Set-Location $dst
& $Flutter pub get
& $Flutter build apk --debug --dart-define=API_BASE=$ApiBase
$adb = Join-Path $env:LOCALAPPDATA "Android\sdk\platform-tools\adb.exe"
& $adb install -r "build\app\outputs\flutter-apk\app-debug.apk"
& $adb shell monkey -p vn.siam.siam_bidding -c android.intent.category.LAUNCHER 1 | Out-Null
Write-Host "Da cai app. APK: $dst\build\app\outputs\flutter-apk\app-debug.apk"
