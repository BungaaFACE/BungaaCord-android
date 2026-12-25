# release.ps1
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "BungaaCord Android - Сборка с публикацией"
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

function Import-EnvFile([string]$path) {
    if (-not (Test-Path $path)) {
        return
    }
    Get-Content $path | ForEach-Object {
        if ($_ -match "^\s*([^=]+)=(.*)") {
            [Environment]::SetEnvironmentVariable($matches[1].Trim(), $matches[2].Trim(), "Process")
        }
    }
}

Import-EnvFile ".env.build"
if (-not [Environment]::GetEnvironmentVariable("GH_TOKEN")) {
    Import-EnvFile "..\BungaaCord-desktop\.env.build"
}

$GH_TOKEN = [Environment]::GetEnvironmentVariable("GH_TOKEN")
if (-not $GH_TOKEN) {
    Write-Host "Ошибка: GH_TOKEN не найден в .env.build" -ForegroundColor Red
    exit 1
}
Write-Host "GH_TOKEN Found!"

$gradleFile = Join-Path $PSScriptRoot "app\build.gradle.kts"
$gradleText = Get-Content $gradleFile -Raw
if ($gradleText -notmatch 'appVersionName\s*=\s*"([^"]+)"') {
    Write-Host "Ошибка: не найден appVersionName в app\build.gradle.kts" -ForegroundColor Red
    exit 1
}
$versionName = $matches[1]
if ($versionName -notmatch '^(\d+)\.(\d+)\.(\d+)$') {
    Write-Host "Ошибка: versionName должен быть вида 0.0.1, сейчас: $versionName" -ForegroundColor Red
    exit 1
}
$major = [int]$matches[1]
$minor = [int]$matches[2]
$patch = [int]$matches[3]
if ($minor -gt 99 -or $patch -gt 99) {
    Write-Host "Ошибка: minor и patch в versionName должны быть от 0 до 99, сейчас: $versionName" -ForegroundColor Red
    exit 1
}
$versionCode = $major * 10000 + $minor * 100 + $patch
Write-Host "Версия: $versionName (versionCode $versionCode)"

Push-Location $PSScriptRoot
try {
    & .\gradlew.bat assembleRelease
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Ошибка сборки APK" -ForegroundColor Red
        exit 1
    }
} finally {
    Pop-Location
}

$apkSource = Join-Path $PSScriptRoot "app\build\outputs\apk\release\app-release.apk"
if (-not (Test-Path $apkSource)) {
    Write-Host "Ошибка: APK не найден: $apkSource" -ForegroundColor Red
    exit 1
}

$apkName = "BungaaCord-$versionName.apk"
$apkPath = Join-Path $PSScriptRoot "app\build\outputs\apk\release\$apkName"
Copy-Item $apkSource $apkPath -Force

$headers = @{
    Authorization = "Bearer $GH_TOKEN"
    Accept        = "application/vnd.github+json"
    "User-Agent"  = "BungaaCord-Android-Release"
}

$githubRepo = "BungaaFACE/BungaaCord-android"

$releaseJson = @{
    tag_name = $versionName
    name     = "BungaaCord Android $versionName"
    body     = "Мобильная версия $versionName"
    draft    = $false
    prerelease = $false
} | ConvertTo-Json
$releaseBody = [System.Text.Encoding]::UTF8.GetBytes($releaseJson)

try {
    $release = Invoke-RestMethod -Method Post -Uri "https://api.github.com/repos/$githubRepo/releases" -Headers $headers -Body $releaseBody -ContentType "application/json; charset=utf-8"
} catch {
    $status = $_.Exception.Response.StatusCode.value__
    if ($status -eq 422) {
        Write-Host "Релиз $versionName уже существует, загружаю APK в него" -ForegroundColor Yellow
        $release = Invoke-RestMethod -Method Get -Uri "https://api.github.com/repos/$githubRepo/releases/tags/$versionName" -Headers $headers
    } else {
        Write-Host "Ошибка создания релиза: $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

$existing = @($release.assets) | Where-Object { $_.name -eq $apkName }
foreach ($asset in $existing) {
    Invoke-RestMethod -Method Delete -Uri "https://api.github.com/repos/$githubRepo/releases/assets/$($asset.id)" -Headers $headers | Out-Null
}

$uploadUrl = "https://uploads.github.com/repos/$githubRepo/releases/$($release.id)/assets?name=$apkName"
$uploadHeaders = @{
    Authorization = "Bearer $GH_TOKEN"
    Accept        = "application/vnd.github+json"
    "User-Agent"  = "BungaaCord-Android-Release"
    "Content-Type" = "application/vnd.android.package-archive"
}
Invoke-RestMethod -Method Post -Uri $uploadUrl -Headers $uploadHeaders -InFile $apkPath | Out-Null

Write-Host ""
Write-Host "Сборка и публикация завершены успешно!" -ForegroundColor Green
Write-Host "Релиз: https://github.com/$githubRepo/releases/tag/$versionName"
