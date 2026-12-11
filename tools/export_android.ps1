# Signed release APK + update check against the previous build.
# Usage: powershell -ExecutionPolicy Bypass -File tools\export_android.ps1
$ErrorActionPreference = "Continue"
$root = Split-Path $PSScriptRoot -Parent
$godot = "E:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
$bt = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" | Sort-Object Name | Select-Object -Last 1
$ver = (Select-String -Path "$root\export_presets.cfg" -Pattern '^version/name="(.*)"').Matches[0].Groups[1].Value
$name = "MonsterSquadPlus-$ver.apk"
$out = "$root\build\$name"
$prev = Get-ChildItem "$root\build\MonsterSquadPlus-*.apk" | Where-Object Name -ne $name | Sort-Object LastWriteTime | Select-Object -Last 1

$creds = "$env:USERPROFILE\.android\monstersquadplus-release.txt"
$kv = @{}
if (Test-Path $creds) {
	foreach ($l in Get-Content $creds) { if ($l -match "^(\w+)=(.*)$") { $kv[$Matches[1]] = $Matches[2].Trim() } }
}
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = if ($kv.keystore) { $kv.keystore } else { "$env:USERPROFILE\.android\monstersquadplus-release.keystore" }
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = if ($kv.alias) { $kv.alias } else { "monstersquadplus" }
if ($kv.password) {
	$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $kv.password
} else {
	$pw = Read-Host "Keystore password" -AsSecureString
	$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($pw))
}
Write-Host "Exporting $name ..."
try {
	& $godot --headless --path $root --export-release Android "build/$name" *> "$root\build\export_$ver.log"
} finally {
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
}
if (-not (Test-Path $out)) { Write-Host "FAILED: no APK. See build\export_$ver.log"; exit 1 }

function Get-Cert($apk) { (& "$($bt.FullName)\apksigner.bat" verify --print-certs $apk | Select-String "certificate SHA-256 digest").Line }
function Get-Code($apk) {
	$line = & "$($bt.FullName)\aapt.exe" dump badging $apk | Select-Object -First 1
	if ($line -match "\sversionCode='(\d+)'") { return [int]$Matches[1] }
	return 0
}

$newCert = Get-Cert $out
$oldCert = Get-Cert $prev.FullName
$newCode = Get-Code $out
$oldCode = Get-Code $prev.FullName
Write-Host "New:      $name  code $newCode"
Write-Host "Previous: $($prev.Name)  code $oldCode"
if ($newCert -eq $oldCert -and $newCode -gt $oldCode) {
	Write-Host "OK: same signing key and a higher version code - installs as an update." -ForegroundColor Green
} else {
	if ($newCert -ne $oldCert) { Write-Host "PROBLEM: signing key differs from $($prev.Name) - phones will refuse the update." -ForegroundColor Red }
	if ($newCode -le $oldCode) { Write-Host "PROBLEM: version code is not higher than $oldCode." -ForegroundColor Red }
	exit 1
}
