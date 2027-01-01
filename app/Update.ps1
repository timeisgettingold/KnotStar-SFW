# Updates. The launcher downloads update.json and its signature from the repo. That's a plain download of two
# small files: no account, no ID, nothing about the player goes with it.
# Only an update.json signed with the key built into this launcher counts. Art it lists as pulled stops showing
# right away, and the update it points to gets installed only if the zip matches the size and fingerprint in it.
$pulledPath = Join-Path $Root 'pulled-art.json'
$CheckLimit = 20   # seconds to wait for update.json before giving up on an address
$StallLimit = 60   # seconds a download can sit still before it's stopped
$script:upd = @{ Job = $null; Download = $null; Latest = $null; Try = 0; Bad = @(); Dir = ''; Zip = ''; Cancelled = $false }
# gitgud.io only takes TLS 1.3, other sites still use 1.2. The numbers are 1.2 and 1.3, since older Windows doesn't know 1.3 by name.
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 -bor 12288 } catch { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 }
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

# These four are swapped out by the tests, so nothing there touches the internet or closes anything.
$script:Fetch = { param([string]$url)
    $c = New-Object Net.WebClient; $c.Headers['User-Agent'] = "$($Ed.windowTitle) $($Ed.version)"; $c.Headers['Cache-Control'] = 'no-cache'
    @{ Client = $c; Task = $c.DownloadDataTaskAsync([Uri]$url) }
}
$script:FetchFile = { param([string]$url, [string]$path)
    $c = New-Object Net.WebClient; $c.Headers['User-Agent'] = "$($Ed.windowTitle) $($Ed.version)"
    @{ Client = $c; Task = $c.DownloadFileTaskAsync([Uri]$url, $path) }
}
$script:RunUpdater = { param([string]$exe, [string]$argLine) Start-Process -FilePath $exe -ArgumentList $argLine -WindowStyle Hidden }
$script:CloseForUpdate = { $script:closeOk = $true; $window.Close() }

# ---------- pulled art ----------
# The last signed update.json is kept word for word with its signature, and it's checked again on every start.
# A list we didn't sign doesn't count. There's a second copy in the player's AppData, so editing or deleting the one here
# doesn't bring art back, and neither does unzipping an old download again. The newest signed one wins.
$seenPath = if ($Ed.update) { Join-Path $env:LOCALAPPDATA "KnotStar launchers\$($Ed.update.edition).json" } else { '' }
function Read-Seen {
    if (-not $Ed.update) { return $null }; $best = $null
    foreach ($p in $pulledPath, $seenPath) {
        if (-not [IO.File]::Exists($p)) { continue }
        try { $j = [IO.File]::ReadAllText($p) | ConvertFrom-Json; $r = Read-Manifest ([Convert]::FromBase64String($j.manifest)) ([Text.Encoding]::ASCII.GetBytes($j.sig)) } catch { continue }
        if (-not $r.Bad -and (-not $best -or [string]::CompareOrdinal("$($r.M.signed)", "$($best.signed)") -gt 0)) { $best = $r.M }
    }
    $best
}
function Save-Seen([byte[]]$data, [byte[]]$sigFile) {
    $t = ConvertTo-Json ([ordered]@{ about = 'The last signed update list. Changing it does nothing.'; manifest = [Convert]::ToBase64String($data); sig = [Text.Encoding]::ASCII.GetString($sigFile).Trim() })
    foreach ($p in $pulledPath, $seenPath) { try { [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($p)); [IO.File]::WriteAllText($p, $t) } catch { } }
}
function Read-Pulled { $m = Read-Seen; if ($m) { @(@($m.pulled) | Where-Object { $_ -is [string] -and $_ } | Select-Object -Unique) } else { @() } }
function Remove-Pulled([string[]]$ids) {
    $ids = @($ids | Where-Object { $_ }); if (-not $ids.Count) { return }
    $keep = { param($list) @($list) | Where-Object { $_ -and $_ -notin $ids } }
    $Ed.showcase = @($Ed.showcase | Where-Object { $_.id -notin $ids })
    foreach ($p in @($Ed.pages)) { $p.items = @(& $keep $p.items) }
    $Ed.pages = @($Ed.pages | Where-Object { @($_.items).Count })
    if ($Ed.sideArt) { foreach ($k in @($Ed.sideArt.PSObject.Properties.Name)) { $Ed.sideArt.$k = @(& $keep $Ed.sideArt.$k) } }
    $Ed.loading = @(& $keep $Ed.loading); $Ed.creditOrder = @(& $keep $Ed.creditOrder)
    if ($Ed.update -and $Ed.update.art -in $ids) { $Ed.update.art = '' }
}
# ---------- reading update.json ----------
function ConvertTo-Version([string]$v) {
    $t = "$v".Trim() -replace '^[vV]', ''; if ($t -notmatch '^\d{1,5}(\.\d{1,5}){0,3}$') { return $null }
    if ($t -notmatch '\.') { $t += '.0' }; [version]$t
}
function Test-Signed([byte[]]$data, [byte[]]$sig, [string]$key) {
    $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
    try { $rsa.PersistKeyInCsp = $false; $rsa.FromXmlString($key); $rsa.VerifyData($data, $sig, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1) }
    catch { $false } finally { $rsa.Dispose() }
}
function Read-Manifest([byte[]]$data, [byte[]]$sigFile) {
    try { $m = [Text.Encoding]::UTF8.GetString($data).TrimStart([char]0xFEFF) | ConvertFrom-Json; $sig = [Convert]::FromBase64String([Text.Encoding]::ASCII.GetString($sigFile).Trim()) } catch { return @{ Bad = 'garbled' } }
    if (-not (Test-Signed $data $sig $Ed.update.key)) { return @{ Bad = 'unsigned' } }
    $fine = $m.edition -eq $Ed.update.edition -and (ConvertTo-Version $m.version) -and "$($m.zip)" -like 'https://*' -and "$($m.sha256)" -match '^[0-9a-fA-F]{64}$' -and [long]$m.size -gt 0
    if (-not $fine) { return @{ Bad = 'wrong' } }
    @{ M = $m }
}
$script:pulled = @(Read-Pulled)
Remove-Pulled $script:pulled
function Test-Newer($m) { $m -and (ConvertTo-Version $m.version) -gt (ConvertTo-Version $Ed.version) }

# ---------- checking ----------
function Start-UpdateCheck {
    if (-not $Ed.update -or $script:upd.Job -or $script:upd.Download) { return }
    $script:upd.Try = 0; $script:upd.Bad = @(); Request-Manifest
}
function Request-Manifest {
    $url = @($Ed.update.urls)[$script:upd.Try]; $UpdateState.Text = 'Checking for updates...'; $UpdateCheck.IsEnabled = $false
    try { $script:upd.Job = @{ M = (& $script:Fetch $url); S = (& $script:Fetch ($url -replace 'update\.json', 'update.json.sig')); At = Get-Date } } catch { $script:upd.Job = $null; Skip-Address 'unreachable'; return }
    $updTimer.Start()
}
# That address didn't work out, so the next one gets a go: the plain file first, then gitgud's API, which its bot check lets through,
# then our copy on GitHub, for Windows 10, which can't connect to gitgud from here.
# Signed copies can live anywhere, so more mirrors can be added later.
function Skip-Address([string]$why) {
    $script:upd.Job = $null; $script:upd.Bad += $why; $script:upd.Try++
    if ($script:upd.Try -lt @($Ed.update.urls).Count) { Request-Manifest; return }
    $updTimer.Stop(); $UpdateCheck.IsEnabled = $true; $when = Get-Date -Format 'h:mm tt'
    $UpdateState.Text = $(if (@($script:upd.Bad | Where-Object { $_ -in 'unsigned', 'wrong' }).Count) { "Update info turned up that wasn't signed for this launcher, so it was ignored. Checked at $when." }
        elseif ('old' -in $script:upd.Bad) { "The update info was older than what this launcher has already seen, so it was ignored. Checked at $when." }
        else { "Couldn't get update info from gitgud.io or GitHub, so nothing changed. Checked at $when." })
}
function Use-Manifest($m) {
    $script:upd.Job = $null; $updTimer.Stop(); $UpdateCheck.IsEnabled = $true; $script:upd.Latest = $m; $when = Get-Date -Format 'h:mm tt'
    $now = @(@($m.pulled) | Where-Object { $_ -is [string] -and $_ } | Select-Object -Unique)
    $gone = @($now | Where-Object { $_ -notin $script:pulled -and ($Ed.pieces.$_ -or ($_ -eq 'button' -and $script:player)) })
    if (Test-Newer $m) {
        $UpdateHead.Text = "$($m.version) is out. You're on $($Ed.version)."
        $UpdateState.Text = $(if ($m.required) { 'This update is required.' } else { "This one's optional." })
        $UpdateNotes.Text = "$($m.notes)"; $UpdateNotes.Visibility = $(if ($m.notes) { 'Visible' } else { 'Collapsed' })
        $UpdateNow.Visibility = 'Visible'; $UpdateNeeded.Visibility = $(if ($m.required) { 'Visible' } else { 'Collapsed' })
        if ($script:updNav) { $script:updNav.Content = 'Updates (new)' }
    } else {
        $UpdateHead.Text = "You're on $($Ed.version)"; $UpdateState.Text = "You're up to date. Checked at $when."
        $UpdateNotes.Visibility = 'Collapsed'; $UpdateNow.Visibility = 'Collapsed'; $UpdateNeeded.Visibility = 'Collapsed'
        if ($script:updNav) { $script:updNav.Content = 'Updates' }
    }
    if ($gone.Count) { $UpdateState.Text += " Some art was pulled at its artist's request. It's gone the next time the launcher opens." }
}

# ---------- installing ----------
function Test-Busy { [bool](Get-Vodka) -or $script:state -ne 'idle' }
$busyText = 'Close the game and let shader preparation finish first. The build has to be closed for the update.'
function Start-UpdateInstall {
    $m = $script:upd.Latest; if (-not (Test-Newer $m) -or $script:upd.Download) { return }
    if (Test-Busy) { $UpdateState.Text = $busyText; return }
    Show-Ask "The launcher closes, swaps in $($m.version) and opens again. Your settings, shaders and mods stay." 'Update now' 'Not yet' { Start-UpdateDownload }
}
function Start-UpdateDownload {
    $m = $script:upd.Latest; if (Test-Busy) { $UpdateState.Text = $busyText; return }
    $dir = Join-Path ([IO.Path]::GetTempPath()) "$($Ed.update.edition)-update"
    try { if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }; [void][IO.Directory]::CreateDirectory($dir) } catch { $UpdateState.Text = "The update couldn't start. $($_.Exception.Message)"; return }
    $script:upd.Dir = $dir; $script:upd.Zip = Join-Path $dir 'update.zip'; $script:upd.Cancelled = $false
    try { $d = & $script:FetchFile $m.zip $script:upd.Zip; $d.At = Get-Date; $d.Seen = -1; $script:upd.Download = $d } catch { Stop-UpdateDownload "The download didn't start. $($_.Exception.Message)"; return }
    $UpdateNow.Visibility = 'Collapsed'; $UpdateCheck.IsEnabled = $false; $UpdateStop.Visibility = 'Visible'; $UpdateBar.Value = 0; $UpdateBar.Visibility = 'Visible'
    $UpdateState.Text = "Downloading $($m.version)..."; $updTimer.Start()
}
function Stop-UpdateDownload([string]$why) {
    $script:upd.Download = $null; $updTimer.Stop(); $UpdateStop.Visibility = 'Collapsed'; $UpdateBar.Visibility = 'Collapsed'; $UpdateCheck.IsEnabled = $true
    $UpdateNow.Visibility = $(if (Test-Newer $script:upd.Latest) { 'Visible' } else { 'Collapsed' }); $UpdateState.Text = $why
    try { if ($script:upd.Dir -and (Test-Path -LiteralPath $script:upd.Dir)) { Remove-Item -LiteralPath $script:upd.Dir -Recurse -Force } } catch { }
}
# Checks the download against update.json, then unzips it, refusing anything that would land outside its folder.
function Expand-Update([string]$zip, [string]$to, $m) {
    if ((New-Object IO.FileInfo $zip).Length -ne [long]$m.size) { throw "the download is the wrong size" }
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne "$($m.sha256)".ToUpperInvariant()) { throw "the download doesn't match its fingerprint" }
    $base = [IO.Path]::GetFullPath($to).TrimEnd('\') + '\'; $top = $null; $z = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($e in $z.Entries) {
            $n = $e.FullName -replace '/', '\'; $first = $n.Split('\')[0]
            if ($null -eq $top) { $top = $first } elseif ($first -ne $top) { throw "the zip has more than one folder in it" }
            $dest = [IO.Path]::GetFullPath((Join-Path $to $n)); if (-not $dest.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { throw "the zip tries to put files outside its folder" }
            if ($n.EndsWith('\')) { [void][IO.Directory]::CreateDirectory($dest); continue }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
        }
    } finally { $z.Dispose() }
    $new = Join-Path $to "$top"
    foreach ($must in "$($Ed.update.script).ps1", 'app\Look.ps1', 'app\Apply-Update.ps1') { if (-not $top -or -not (Test-Path -LiteralPath (Join-Path $new $must))) { throw "it isn't a $($Ed.windowTitle) download" } }
    $new
}
function Complete-Update {
    $m = $script:upd.Latest; $script:upd.Download = $null; $updTimer.Stop()
    try {
        $new = Expand-Update $script:upd.Zip (Join-Path $script:upd.Dir 'new') $m
        if (Test-Busy) { throw 'The game or its build started while it downloaded. Close it and update again' }
        $tool = Join-Path $script:upd.Dir 'Apply-Update.ps1'; Copy-Item -LiteralPath (Join-Path $Root 'app\Apply-Update.ps1') $tool -Force
        $swap = $(if ('button' -in @($m.pulled)) { ' -SwapButton' } else { '' })
        $line = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$tool`" -WaitFor $PID -From `"$new`" -To `"$Root`" -Start `"$($Ed.update.script).cmd`" -Clean `"$($script:upd.Dir)`"$swap"
        & $script:RunUpdater 'powershell.exe' $line
    } catch { Stop-UpdateDownload "The update wasn't installed: $($_.Exception.Message)."; return }
    $UpdateStop.Visibility = 'Collapsed'; $UpdateState.Text = "Installing $($m.version). The launcher opens again in a moment."
    & $script:CloseForUpdate
}

# ---------- the timer that watches both ----------
$updTimer = New-Object Windows.Threading.DispatcherTimer; $updTimer.Interval = [TimeSpan]::FromMilliseconds(250)
$updTimer.Add_Tick({
        $j = $script:upd.Job
        if ($j) {
            if (-not ($j.M.Task.IsCompleted -and $j.S.Task.IsCompleted)) {
                if (((Get-Date) - $j.At).TotalSeconds -gt $CheckLimit) { foreach ($x in $j.M, $j.S) { if ($x.Client) { $x.Client.CancelAsync() } }; Skip-Address 'unreachable' }
                return
            }
            if ($j.M.Task.Status -ne 'RanToCompletion' -or $j.S.Task.Status -ne 'RanToCompletion') { Skip-Address 'unreachable'; return }
            $r = Read-Manifest $j.M.Task.Result $j.S.Task.Result; if ($r.Bad) { Skip-Address $r.Bad; return }
            # Somebody replaying an old list could bring pulled art back, so anything older than the last one is skipped.
            $seen = Read-Seen; if ($seen -and [string]::CompareOrdinal("$($r.M.signed)", "$($seen.signed)") -lt 0) { Skip-Address 'old'; return }
            Save-Seen $j.M.Task.Result $j.S.Task.Result; Use-Manifest $r.M
            return
        }
        $d = $script:upd.Download; if (-not $d) { $updTimer.Stop(); return }
        $have = if ([IO.File]::Exists($script:upd.Zip)) { (New-Object IO.FileInfo $script:upd.Zip).Length } else { 0 }
        if ($have -ne $d.Seen) { $d.Seen = $have; $d.At = Get-Date }
        $UpdateBar.Value = [Math]::Min(100, 100 * $have / [double]$script:upd.Latest.size)
        if (-not $d.Task.IsCompleted) {
            if (((Get-Date) - $d.At).TotalSeconds -gt $StallLimit) { if ($d.Client) { $d.Client.CancelAsync() }; Stop-UpdateDownload 'The download stalled, so it was stopped. Try again later.' }
            return
        }
        if ($d.Task.Status -ne 'RanToCompletion') {
            $why = if ($script:upd.Cancelled) { 'Update cancelled.' } else { "The download failed.$(if ($d.Task.Exception) { " $($d.Task.Exception.GetBaseException().Message)" }) You can also get it in your browser, from the Releases page of our repo." }
            Stop-UpdateDownload $why; return
        }
        Complete-Update
    })

# ---------- the page ----------
function Initialize-Updates {
    if (-not $Ed.update) { return }
    $UpdateText.Text = "Updates fix things, and they're how art comes out when its artist asks for that. The launcher checks for one every time it opens."
    $UpdateHead.Text = "You're on $($Ed.version)"; $UpdateState.Text = 'Not checked yet.'
    $script:updatesSide = if ($Ed.update.art) { New-SideArt $UpdatesArt @($Ed.update.art) }
    $UpdateCheck.Add_Click({ Start-UpdateCheck }); $UpdateNow.Add_Click({ Start-UpdateInstall }); $UpdateNeeded.Add_Click({ Open-Page 'Updates' })
    $UpdateStop.Add_Click({ $d = $script:upd.Download; if ($d) { $script:upd.Cancelled = $true; if ($d.Client) { $d.Client.CancelAsync() } } })
    $script:updNav = @($Nav.Children | Where-Object { $_.Tag -eq 'Updates' })[0]
    if (-not $NoShow) { $window.Add_ContentRendered({ Start-UpdateCheck }) }
}
