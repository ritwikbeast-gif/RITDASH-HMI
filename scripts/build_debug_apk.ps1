$ErrorActionPreference='Stop'
$proj = Split-Path -Parent $PSScriptRoot
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot"
$env:ANDROID_HOME = "C:\Android\sdk"
$env:ANDROID_SDK_ROOT = "C:\Android\sdk"
$env:Path = "C:\Program Files\Git\cmd;C:\src\flutter\bin;C:\Android\sdk\platform-tools;C:\Android\sdk\cmdline-tools\latest\bin;" + $env:Path
Set-Location $proj
flutter pub get
flutter build apk --debug
Copy-Item "build\app\outputs\flutter-apk\app-debug.apk" "build\app\outputs\flutter-apk\RITDASH-HMI-V1.0-BETA.apk" -Force
New-Item -ItemType Directory -Force -Path "deliverables" | Out-Null
Copy-Item "build\app\outputs\flutter-apk\RITDASH-HMI-V1.0-BETA.apk" "deliverables\RITDASH-HMI-V1.0-BETA.apk" -Force
Get-FileHash "deliverables\RITDASH-HMI-V1.0-BETA.apk" -Algorithm SHA256
