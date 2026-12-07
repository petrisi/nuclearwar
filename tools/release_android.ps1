# Release-sign the Android APK for Nuclear War.
# Secrets (keystore + password) live in tools/keystore/, which is GITIGNORED:
# they are local-only working copies, keep a backup elsewhere.
# The password is injected into export_presets.cfg only for the duration of the
# export and restored afterwards, so it never gets committed.
# Usage: pwsh -File tools/release_android.ps1   (from anywhere)
$ErrorActionPreference = "Stop"
$proj  = Split-Path -Parent $PSScriptRoot
$root  = Split-Path -Parent $proj
$godot = "$root\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $godot)) { $godot = "godot" }
$ks    = "$proj\tools\keystore\release.keystore"
$pw    = (Get-Content "$proj\tools\keystore\release-keystore-password.txt" -Raw).Trim()
$cfg   = "$proj\export_presets.cfg"
$backup = Get-Content $cfg -Raw
$inject = @"

keystore/release="$($ks -replace '\\','/')"
keystore/release_user="nuclearwar"
keystore/release_password="$pw"
"@
Set-Content $cfg ($backup + $inject) -NoNewline
try {
    & $godot --headless --path $proj --export-release "Android" build/android/nuclearwar-release.apk
    if ($LASTEXITCODE -ne 0) { throw "Android release export failed (exit $LASTEXITCODE)" }
} finally {
    Set-Content $cfg $backup -NoNewline
}
"OK: $proj\build\android\nuclearwar-release.apk"