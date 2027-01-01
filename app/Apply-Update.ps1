# Swaps a downloaded update into the launcher's folder once the launcher has closed, then opens it again.
# The launcher runs this from a copy in the temp folder after checking the download. Don't run it by hand.
# Settings, key bindings, shaders, mods and your own start button stay. If anything fails, the folder goes back the way it was.
param([int]$WaitFor = 0, [string]$From, [string]$To, [string]$Start = '', [string]$Clean = '', [switch]$SwapButton, [switch]$Quiet)
$ErrorActionPreference = 'Stop'
$To = [IO.Path]::GetFullPath($To); $From = [IO.Path]::GetFullPath($From).TrimEnd('\'); $log = Join-Path $To 'update.log'
function Write-Log([string]$t) { try { [IO.File]::AppendAllText($log, "$(Get-Date -Format s) $t`r`n") } catch { } }
function Show-Problem([string]$t) {
    Write-Log $t
    if (-not $Quiet) { Add-Type -AssemblyName PresentationFramework; [void][Windows.MessageBox]::Show($t, 'Launcher update') }
}
# These get swapped whole, so art that isn't in the new version doesn't stay behind.
$Whole = @('app', 'assets.pack', 'repo-art', 'extras') + $(if ($SwapButton) { 'assets\button' } else { @() })

if ($WaitFor) { $p = Get-Process -Id $WaitFor -ErrorAction SilentlyContinue; if ($p -and -not $p.WaitForExit(60000)) { Show-Problem "The launcher didn't close, so the update wasn't installed."; exit 1 } }
# VODKA from anywhere, and every other program that runs out of this folder. Its files can't be swapped while it's open.
$home0 = $To.TrimEnd('\') + '\'; $open = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'vodka' -or $(try { "$($_.Path)".StartsWith($home0, [StringComparison]::OrdinalIgnoreCase) } catch { $false }) } | Select-Object -First 1
if ($open) { Show-Problem "$(if ($open.Name -eq 'vodka') { 'VODKA' } else { $open.Name }) is running, so the update wasn't installed. Close the game and update again."; exit 1 }
if (-not (Test-Path -LiteralPath (Join-Path $From 'app\Look.ps1')) -or -not (Test-Path -LiteralPath $To)) { Show-Problem "The update files weren't where they should be, so nothing was changed."; exit 1 }

$old = Join-Path $To ".update-old-$(Get-Date -Format yyyyMMddHHmmss)"; $moved = @(); $backed = @(); $made = @()
Write-Log "updating from $From"
try {
    [void][IO.Directory]::CreateDirectory($old)
    foreach ($w in $Whole) { $p = Join-Path $To $w; if (Test-Path -LiteralPath $p) { $b = Join-Path $old $w; [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($b)); Move-Item -LiteralPath $p $b; $moved += $w } }
    foreach ($f in @(Get-ChildItem -LiteralPath $From -Recurse -File -Force)) {
        $rel = $f.FullName.Substring($From.Length + 1); $dest = Join-Path $To $rel
        # A start button you picked stays yours, unless its art was pulled.
        if (-not $SwapButton -and $rel -like 'assets\button\*' -and (Test-Path -LiteralPath (Join-Path $To 'assets\button'))) { continue }
        if ($rel -eq 'vodka\bindings.ini' -and [IO.File]::Exists($dest)) { continue }   # keys you changed stay changed
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        if ([IO.File]::Exists($dest)) {
            $b = Join-Path $old $rel; [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($b)); [IO.File]::Copy($dest, $b, $true); $backed += $rel
            [IO.File]::Copy($f.FullName, $dest, $true)
        } else { [IO.File]::Copy($f.FullName, $dest, $false); $made += $rel }
    }
} catch {
    $why = $_.Exception.Message; Write-Log "failed: $why"; $ok = $true
    foreach ($rel in $made) { try { [IO.File]::Delete((Join-Path $To $rel)) } catch { $ok = $false } }
    foreach ($rel in $backed) {
        $here = Join-Path $To $rel; $was = Join-Path $old $rel
        try { [IO.File]::Copy($was, $here, $true) } catch { if ((Get-FileHash -LiteralPath $here).Hash -ne (Get-FileHash -LiteralPath $was).Hash) { $ok = $false } }
    }
    foreach ($w in $moved) { try { $p = Join-Path $To $w; if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }; Move-Item -LiteralPath (Join-Path $old $w) $p } catch { $ok = $false } }
    if ($ok) { Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue; Show-Problem "The update couldn't be installed, so everything was put back the way it was. ($why)" }
    else { Show-Problem "The update couldn't be installed, and some files couldn't be put back. The old ones are in $old. ($why)" }
    exit 1
}
Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
Write-Log "updated: $($backed.Count) files replaced, $($made.Count) added"
if ($Clean) {
    $t = [IO.Path]::GetFullPath($Clean).TrimEnd('\'); $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    if ($t.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -and $t -like '*-update') { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
}
if ($Start) { $s = Join-Path $To $Start; if (Test-Path -LiteralPath $s) { Start-Process -FilePath $s -WorkingDirectory $To } }
exit 0
