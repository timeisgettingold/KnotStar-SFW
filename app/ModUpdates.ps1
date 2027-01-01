# Looks for newer versions of the mods on the Mods page. Nothing is asked until somebody presses the button. Then it's one request to GitHub for
# each mod that says where it lives, for its newest release. Nothing gets downloaded or installed here. Needs Mods.ps1 and Update.ps1.
#   ViceHook, VISE     their own GitHub pages
#   ViceHook Lua mods  the ones with repo = owner/name in their manifest.ini, the same line ViceHook's own check reads
$HookRepo = '0x000NULL/vicehook'; $ViseRepo = 'letilav0/VISE'; $MostRepos = 30   # GitHub answers 60 of these an hour
$script:modUpd = @{ Jobs = $null; At = $null; New = @{} }
# "v1.2", "1.2.0" and "mod-1.2.0.0" are all the same version. Text from outside only ever gets shown as these numbers.
function ConvertTo-ModVersion([string]$text) {
    if ($text -match '(?<![\d.])\d{1,5}(\.\d{1,5}){1,3}(?![\d.])') { $t = $matches[0] } elseif ($text -match '^\s*[vV]?(\d{1,5})\s*$') { $t = $matches[1] } else { return $null }
    $n = @($t -split '\.'); while ($n.Count -lt 4) { $n += '0' }; [version]($n -join '.')
}
function Format-ModVersion([version]$v) { if ($v.Revision) { "$v" } else { $v.ToString(3) } }
function Read-ModManifest([string]$file) {
    $m = @{}; if (-not [IO.File]::Exists($file) -or (New-Object IO.FileInfo $file).Length -gt 65536) { return $m }
    foreach ($l in [IO.File]::ReadAllLines($file)) { if ($l -match '^\s*(repo|version)\s*=\s*(.*?)\s*$') { $m[$matches[1].ToLowerInvariant()] = $matches[2] } }
    $m
}
function Test-Repo([string]$repo) { $repo -match '^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}\z' -and ($repo -split '/')[1] -notin '.', '..' }
# Where one row of the list gets its updates, and what it is now.
function Get-ModSources([string]$dir, $mod) {
    foreach ($p in $mod.Parts) {
        try {
            if ($p.Kind -eq 'vise') { $r = $ViseRepo; $has = (Get-Loaders $dir).Version }
            elseif ($p.Rel -eq 'mods/ViceHook.dll') { $r = $HookRepo; $has = "$(Get-DllVersion $p.Path)" }
            elseif ($p.Kind -eq 'lua') { $m = Read-ModManifest (Join-Path $p.Path 'manifest.ini'); $r = $m.repo; $has = $m.version }
            else { continue }
        } catch { continue }
        $v = ConvertTo-ModVersion $has; if ((Test-Repo $r) -and $v) { [pscustomobject]@{ Repo = $r.ToLowerInvariant(); Page = "https://github.com/$r/releases/latest"; Has = $v } }
    }
}
# The newer version of a row, if the last check found one. It goes away by itself once the new one is in.
function Get-ModNews([string]$dir, $mod) {
    if (-not $script:modUpd.New.Count) { return }
    foreach ($s in Get-ModSources $dir $mod) { $n = $script:modUpd.New[$s.Repo]; if ($n -and $n -gt $s.Has) { $ours = $s.Repo -eq $HookRepo -and $Ed.bundled; return [pscustomobject]@{ Text = "$(Format-ModVersion $n) is out. You have $(Format-ModVersion $s.Has).$(if ($ours) { " Our mods were tested with $($Ed.bundled.hook)." })"; Page = $s.Page } } }
}
function Test-ComesWithUs($mod) { $Ed.bundled -and @($Ed.bundled.mods | Where-Object { $_.main -in @($mod.Parts | ForEach-Object Rel) }).Count -gt 0 }

function Start-ModCheck {
    $dir = Get-ModDir; if (-not $dir -or $script:modUpd.Jobs) { return }
    $repos = @($script:mods | ForEach-Object { Get-ModSources $dir $_ } | ForEach-Object Repo | Select-Object -Unique -First $MostRepos)
    $script:modUpd.New = @{}; if (-not $repos.Count) { Complete-ModCheck @(); return }
    $ModUpdates.IsEnabled = $false; $ModNote.Text = 'Asking GitHub about your mods...'; $script:modUpd.At = Get-Date
    $script:modUpd.Jobs = @(foreach ($r in $repos) { $j = try { & $script:Fetch "https://api.github.com/repos/$r/releases/latest" } catch { $null }; @{ Repo = $r; Job = $j } }); $modUpdTimer.Start()
}
function Complete-ModCheck([string[]]$failed) {
    $modUpdTimer.Stop(); $script:modUpd.Jobs = $null; $ModUpdates.IsEnabled = $true; Update-Mods; $dir = Get-ModDir; if (-not $dir) { return }
    $new = @(); $fine = 0; $lost = @(); $silent = 0; $ours = 0
    foreach ($m in $script:mods) {
        $s = @(Get-ModSources $dir $m)
        if (Get-ModNews $dir $m) { $new += $m.Name } elseif (Test-ComesWithUs $m) { $ours++ } elseif (-not $s.Count) { if ($m.Kind -ne 'loose' -and -not @($m.Parts | Where-Object { $_.Rel -in 'mods/ViceMenu.asi', 'mods/ViceLua.asi' }).Count) { $silent++ } } elseif (@($s | Where-Object { $_.Repo -in $failed -or -not $script:modUpd.New.ContainsKey($_.Repo) }).Count) { $lost += $m.Name } else { $fine++ }
    }
    $say = @()
    if ($new.Count) { $say += "New version out: $($new -join ', ')." } elseif ($fine -and -not $lost.Count) { $say += 'Nothing new.' }
    if ($fine -and ($new.Count -or $lost.Count)) { $say += "$fine up to date." }
    if ($lost.Count) { $say += "GitHub had no answer for $($lost -join ', '). Try again later." }
    if ($silent) { $say += "$silent $(if ($silent -eq 1) { "doesn't say where its updates are" } else { "don't say where their updates are" }), so check by hand." }
    if ($ours) { $say += 'The ones that come with this launcher get theirs with the launcher.' }
    $ModNote.Text = $(if ($say.Count) { $say -join ' ' } else { 'No mods to check.' })
}
$modUpdTimer = New-Object Windows.Threading.DispatcherTimer; $modUpdTimer.Interval = [TimeSpan]::FromMilliseconds(200)
$modUpdTimer.Add_Tick({
        $jobs = $script:modUpd.Jobs; if (-not $jobs) { $modUpdTimer.Stop(); return }
        $open = @($jobs | Where-Object { $_.Job -and -not $_.Job.Task.IsCompleted }); if ($open.Count -and ((Get-Date) - $script:modUpd.At).TotalSeconds -le $CheckLimit) { return }
        foreach ($j in $open) { if ($j.Job.Client) { $j.Job.Client.CancelAsync() } }; $failed = @()
        foreach ($j in $jobs) {
            $v = $null; if ($j.Job -and $j.Job.Task.Status -eq 'RanToCompletion') { try { $v = ConvertTo-ModVersion "$(([Text.Encoding]::UTF8.GetString($j.Job.Task.Result) | ConvertFrom-Json).tag_name)" } catch { } }
            if ($v) { $script:modUpd.New[$j.Repo] = $v } else { $failed += $j.Repo }
            if ($j.Job -and $j.Job.Client -and $j.Job.Task.IsCompleted) { $j.Job.Client.Dispose() }
        }
        Complete-ModCheck $failed
    })
