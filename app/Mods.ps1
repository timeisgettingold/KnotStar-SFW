# What the Mods page does to the build's folder. No window code in here. Needs Builds.ps1, which knows what each build can load.
# Where mods go, from VODKA's README and mods.rs, VISE's README and launcher guide, and ViceHook's README:
#   mods\*.dll, mods\*.asi        VODKA loads these. Off is "name.disabled".
#   mods\scripts\<mod>\main.lua   ViceHook's Lua mods. They have no off switch, so off is mods-off\scripts.
#   mods\stream\<mod>\            game files VISE swaps in. Off is mods-off\stream.
#   plugins\*.asi, scripts\*.luau, packages\<id>\   VISE. Off is the .disabled folder in each.
#   xinput1_4.dll                 VISE itself. Off is "xinput1_4.dll.off".
# Paths in here are relative to the build's folder, use forward slashes and name the "on" place.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem, Microsoft.VisualBasic
$ModRoots = 'mods', 'plugins', 'scripts', 'packages'
$ProxyNames = 'winmm.dll', 'version.dll', 'dinput8.dll', 'dxgi.dll', 'd3d11.dll', 'dsound.dll', 'winhttp.dll', 'wininet.dll', 'xinput1_3.dll', 'xinput9_1_0.dll'
$StreamTypes = '.zft', '.zdr', '.ztd', '.zcd', '.zdd', '.zbn', '.zmap', '.ztyp', '.zmt', '.awc', '.dat151'
$RunTypes = '.exe', '.msi', '.bat', '.cmd', '.ps1', '.vbs', '.js', '.hta', '.sh', '.py', '.jar', '.reg', '.lnk', '.scr', '.com'
$DocNames = '^(read.?me|licen[sc]e|copying|notice|changelog|credits|install|instructions|sha256sums)[^.]*(\.(txt|rtf|nfo|docx?))?$|\.(md|url|pdf|html?)$|^(thumbs\.db|desktop\.ini|\.ds_store)$'
$KindNames = @{ native = 'Mod'; plugin = 'VISE plugin'; script = 'VISE script'; package = 'VISE package'; lua = 'ViceHook Lua mod'; stream = 'Game file swap'; vise = 'Mod loader'; proxy = 'Loads beside the game'; loose = 'Game file swaps' }
$script:Bin = {
    param($path)
    if ([IO.Directory]::Exists($path)) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
    else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
}

# ---------- paths ----------
function Join-Mod([string]$dir, [string]$rel) { [IO.Path]::Combine($dir, $rel.Replace('/', '\')) }
function Test-There([string]$path) { [IO.File]::Exists($path) -or [IO.Directory]::Exists($path) }
function Test-SafePath([string]$rel) {
    foreach ($s in $rel -split '[\\/]') { if (-not $s -or $s -match '[<>:"|?*\x00-\x1f]|[. ]$|^(con|prn|aux|nul|com\d|lpt\d)(\.|$)') { return $false } }
    $true
}
# A folder that is really a link could point anywhere, so nothing is written or moved through one.
function Assert-NoLink([string]$dir, [string]$rel) {
    $at = $dir
    foreach ($s in $rel -split '/') {
        $at = [IO.Path]::Combine($at, $s)
        if ((Test-There $at) -and (Get-Item -LiteralPath $at -Force).LinkType -in 'Junction', 'SymbolicLink') { throw "$s is a link to another place, so it was left alone." }
    }
}
# Where an "on" path may sit while it's off. The first one is where it gets put.
function Get-OffPaths([string]$rel) {
    if ($rel -notlike '*/*') { return "$rel.off", "$rel.disabled" }
    if ($rel -match '^mods/(scripts|stream)/') { return ($rel -replace '^mods/', 'mods-off/') }
    if ($rel -like 'mods/*') { return "$rel.disabled", "$rel.off" }
    $root, $rest = $rel -split '/', 2
    "$root/.disabled/$rest", "$root/disabled/$rest", "$rel.off", "$rel.disabled"
}
# An update to something that's off goes into the copy that's off.
function Get-Landing([string]$dir, [string]$rel) {
    $unit = if ($rel -match '^(packages/[^/]+|mods/(?:scripts|stream)/[^/]+)/') { $matches[1] } else { $rel }
    if (-not (Test-There (Join-Mod $dir $unit))) { foreach ($o in Get-OffPaths $unit) { if (Test-There (Join-Mod $dir $o)) { return $o + $rel.Substring($unit.Length) } } }
    $rel
}

# "Riptide-1.16.2-vodka.zip" is just Riptide, so the next version is recognized as the same mod.
function Get-CleanName([string]$name) {
    $n = $name -replace ' \(\d+\)$' -replace '(^|[ _.-]+)v?\d+(\.\d+)+.*$' -replace '([ _.-]+(windows|win|win64|x64|portable|release|main|master|vodka))+$'
    if ($n -match '^(mods?|plugins|scripts|packages|release|download|bin|dist|v?\d*)$') { '' } else { $n }
}
function Test-Owns([string]$rel, [string]$file) { $file -eq $rel -or $file.StartsWith("$rel/", [StringComparison]::OrdinalIgnoreCase) }

# ---------- what the launcher remembers: which files came together, and the "all off" switch ----------
function Get-ModStore([string]$dir) {
    $s = $null; $f = Join-Mod $dir 'launcher-mods.json'
    if ([IO.File]::Exists($f)) { try { $s = [IO.File]::ReadAllText($f) | ConvertFrom-Json } catch { $s = $null } }
    [pscustomobject]@{ allOff = [bool]$s.allOff; parked = @($s.parked | Where-Object { $_ }); packs = @($s.packs | Where-Object { $_.name }) }
}
function Save-ModStore([string]$dir, $store) { [IO.File]::WriteAllText((Join-Mod $dir 'launcher-mods.json'), ($store | ConvertTo-Json -Depth 5)) }

# ---------- looking inside a mod ----------
$script:codeSeen = @{}
function Get-ModCode([string]$path) {
    $i = New-Object IO.FileInfo $path; $key = "$path|$($i.Length)|$($i.LastWriteTimeUtc.Ticks)"
    if (-not $script:codeSeen[$key]) {
        $b = [IO.File]::ReadAllBytes($path); $ok = $false; $t = ''
        if ($b.Length -gt 64 -and $b[0] -eq 0x4D -and $b[1] -eq 0x5A) {
            $at = [BitConverter]::ToInt32($b, 0x3C)
            $ok = $at -gt 0 -and $at + 24 -le $b.Length -and [BitConverter]::ToUInt32($b, $at) -eq 0x4550 -and [BitConverter]::ToUInt16($b, $at + 4) -eq 0x8664
            if ($ok) { $t = [Text.Encoding]::GetEncoding(28591).GetString($b) }
        }
        $has = { param($word) $t.IndexOf($word, [StringComparison]::OrdinalIgnoreCase) -ge 0 }
        $script:codeSeen[$key] = [pscustomobject]@{ Ok = $ok; Vise = (& $has 'vise_plugin_init'); Shvi = (& $has 'shvi_plugin_load'); Hook = (& $has 'ViceHook.dll'); Core = (& $has 'vise_core_bootstrap') }
    }
    $script:codeSeen[$key]
}
function Get-Loaders([string]$dir) {
    $bundle = $null; $f = Join-Mod $dir 'vise-bundle.json'
    if ([IO.File]::Exists($f)) { try { $bundle = [IO.File]::ReadAllText($f) | ConvertFrom-Json } catch { } }
    $on = { param($rel) [IO.File]::Exists((Join-Mod $dir $rel)) }
    $core = & $on 'vise_core.dll'; $ini = Join-Mod $dir 'vise.ini'; $own = $false
    if ([IO.File]::Exists($ini)) { foreach ($l in [IO.File]::ReadAllLines($ini)) { if ($l -match '^\s*(plugins|scripts)_dir\s*=\s*([^;#]*)' -and $matches[2].Trim() -ne $matches[1]) { $own = $true } } }
    [pscustomobject]@{
        Vise = $core -and ((& $on 'xinput1_4.dll') -or (& $on 'xinput1_4.dll.off') -or (& $on 'xinput1_4.dll.disabled')); ViseOn = $core -and (& $on 'xinput1_4.dll'); Version = "$($bundle.version)"
        Packages = @($bundle.features) -contains 'packages'; Luau = & $on 'plugins/vise-luau.asi'; Vfs = & $on 'plugins/vise-vfs.asi'; OwnFolders = $own
        Hook = & $on 'mods/ViceHook.dll'; Lua = (& $on 'mods/ViceMenu.asi') -or (& $on 'mods/ViceLua.asi')
    }
}

# ---------- what's installed ----------
function Get-Mods([string]$dir) {
    $has = Get-Loaders $dir; $all = New-Object Collections.ArrayList
    $add = {
        param($kind, $rel, $from, $name)
        $on = $from -eq $rel
        [void]$all.Add([pscustomobject]@{ Kind = $kind; Name = $(if ($name) { $name } else { ($rel -split '/')[-1] }); Rel = $rel; From = $from; Path = (Join-Mod $dir $from); On = $on; Note = ''; CanToggle = $true; CanRemove = $true; Pack = ''; Parts = @(); What = '' })
    }
    $names = { param($rel, $what) $p = Join-Mod $dir $rel; if ([IO.Directory]::Exists($p)) { Get-ChildItem -LiteralPath $p -Force -Directory:($what -eq 'folders') -File:($what -eq 'files') | Where-Object { $_.LinkType -notin 'Junction', 'SymbolicLink' } | ForEach-Object Name } }
    foreach ($n in @('xinput1_4.dll') + $ProxyNames) { foreach ($f in @($n) + (Get-OffPaths $n)) { if ([IO.File]::Exists((Join-Mod $dir $f))) {
                if ($n -eq 'xinput1_4.dll' -and $has.Vise) { & $add 'vise' $n $f "VISE $($has.Version)".Trim() } else { & $add 'proxy' $n $f }
            } } }
    foreach ($n in & $names 'mods' 'files') { if ($n -match '^(.+\.(?:dll|asi))(?:\.(?:off|disabled))?$') { & $add 'native' "mods/$($matches[1])" "mods/$n" } }
    foreach ($x in @('plugin', 'plugins', 'asi'), @('script', 'scripts', 'luau')) {
        foreach ($sub in '', '.disabled/', 'disabled/') { foreach ($n in & $names "$($x[1])/$sub".TrimEnd('/') 'files') { if ($n -match "^(.+\.$($x[2]))(?:\.(?:off|disabled))?$") { & $add $x[0] "$($x[1])/$($matches[1])" "$($x[1])/$sub$n" } } }
    }
    foreach ($sub in '', '.disabled/') { foreach ($n in & $names "packages/$sub".TrimEnd('/') 'folders') {
            $m = Join-Mod $dir "packages/$sub$n/vise.mod.json"; if (-not [IO.File]::Exists($m)) { continue }
            $title = ''; try { $title = "$(([IO.File]::ReadAllText($m) | ConvertFrom-Json).name)" } catch { }
            & $add 'package' "packages/$n" "packages/$sub$n" $title
        } }
    foreach ($root in 'mods', 'mods-off') {
        foreach ($n in & $names "$root/scripts" 'folders') { if ([IO.File]::Exists((Join-Mod $dir "$root/scripts/$n/main.lua"))) { & $add 'lua' "mods/scripts/$n" "$root/scripts/$n" } }
        foreach ($n in & $names "$root/stream" 'folders') { & $add 'stream' "mods/stream/$n" "$root/stream/$n" }
    }
    $loose = @(& $names 'mods/stream' 'files' | Where-Object { $StreamTypes -contains [IO.Path]::GetExtension($_) }).Count; $where = @(if ($loose) { 'mods\stream' })
    foreach ($n in & $names 'mods' 'folders') { if ($n -in 'common', 'platform', 'update', 'g', 'textures') { $c = @(Get-ChildItem -LiteralPath (Join-Mod $dir "mods/$n") -Recurse -File -Force).Count; if ($c) { $loose += $c; $where += "mods\$n" } } }
    if ($loose) { & $add 'loose' 'mods' 'mods' $(if ($loose -eq 1) { '1 loose file' } else { "$loose loose files" }); $all[-1].CanToggle = $false; $all[-1].CanRemove = $false; $all[-1].Note = "In $($where -join ', '). Use the mods folder to change these." }

    # Files a build can't load as a mod are its own business.
    $b = Get-Build $dir; $all = @($all | Where-Object { Test-Loads $b $_.Kind $_.Rel })
    $count = @{}; foreach ($m in $all) { $count[$m.Rel]++ }
    foreach ($m in $all) {
        if ($m.Kind -eq 'vise') { $m.CanRemove = $false }
        $why = ''
        if ($count[$m.Rel] -gt 1) { $why = 'There are two copies of this one. Remove the one you don''t want.'; $m.CanToggle = $false }
        elseif ($m.Kind -in 'plugin', 'script', 'package', 'stream', 'loose') {
            $why = if (-not $has.Vise) { 'Needs VISE.' } elseif (-not $has.ViseOn) { 'VISE is off, so this won''t load.' } elseif ($has.OwnFolders -and $m.Kind -in 'plugin', 'script') { 'Your vise.ini points VISE at other folders, so this may not load.' }
            elseif ($m.Kind -eq 'package' -and -not $has.Packages) { 'Needs a newer VISE.' } elseif ($m.Kind -in 'script', 'package' -and -not $has.Luau) { 'Needs vise-luau.asi turned on.' } elseif ($m.Kind -in 'stream', 'loose' -and -not $has.Vfs) { 'Needs vise-vfs.asi turned on.' }
        } elseif ($m.Kind -eq 'lua') { $why = if (-not $has.Hook) { 'Needs ViceHook.' } elseif (-not $has.Lua) { 'Needs ViceMenu.asi or ViceLua.asi.' } }
        elseif ($m.Kind -eq 'native' -and $m.Name -eq 'ViceHook.dll') { $why = if ($m.On -and $has.ViseOn) { 'VISE has its own copy of this. If your mods act up, turn one of them off.' } }
        elseif ($m.Kind -eq 'native') {
            $code = Get-ModCode $m.Path
            $why = if (-not $code.Ok) { 'This isn''t a 64-bit Windows mod, so it won''t load.' } elseif ($code.Hook -and -not $has.Hook -and -not $code.Vise) { 'Needs ViceHook.' } elseif (($code.Vise -or $code.Shvi) -and -not $code.Hook) { 'This one is made for VISE. Add it again to put it in the right place.' }
        }
        if ($why) { $m.Note = "$($m.Note) $why".Trim() }
    }
    $order = 'vise', 'proxy', 'native', 'lua', 'plugin', 'script', 'package', 'stream', 'loose'
    $all = @($all | Sort-Object { $order.IndexOf($_.Kind) }, Name, From); $rows = New-Object Collections.ArrayList; $taken = @{}
    foreach ($m in $all) { $m.Parts = @($m); $m.What = "$($KindNames[$m.Kind])$(if ($m.Kind -notin 'vise', 'loose') { ": $(($m.Rel -split '/')[-1])" })" }
    # One download is one row, however many files it has. ViceHook.dll stays by itself because mods share it.
    foreach ($p in (Get-ModStore $dir).packs) {
        if ($p.name -eq 'VISE') { continue }
        $parts = @(foreach ($m in $all) { if (-not $taken[$m.Path] -and $count[$m.Rel] -eq 1 -and $m.Kind -notin 'vise', 'loose' -and $m.Name -ne 'ViceHook.dll' -and @($p.files | Where-Object { Test-Owns $m.Rel $_ }).Count) { $m } })
        if (-not $parts.Count) { continue }
        foreach ($m in $parts) { $taken[$m.Path] = $true }
        $one = $parts[0].PSObject.Copy(); $one.Parts = $parts; $one.Pack = $p.name; if ($parts.Count -gt 1 -or $one.Kind -in 'native', 'plugin', 'script', 'proxy') { $one.Name = $p.name }
        if ($parts.Count -gt 1) {
            $one.On = [bool]@($parts | Where-Object On).Count; $files = @($parts | ForEach-Object { ($_.Rel -split '/')[-1] })
            $one.What = "$(@($parts | ForEach-Object { $KindNames[$_.Kind] } | Select-Object -Unique) -join ' and '): $(@($files | Select-Object -First 4) -join ', ')$(if ($files.Count -gt 4) { " and $($files.Count - 4) more" })"
            $one.Note = @($parts | Where-Object Note | ForEach-Object Note | Select-Object -Unique) -join ' '
        }
        [void]$rows.Add($one)
    }
    foreach ($m in $all) { if (-not $taken[$m.Path]) { [void]$rows.Add($m) } }
    @($rows | Sort-Object { $order.IndexOf($_.Kind) }, Name, From)
}

# ---------- turning on and off, taking out ----------
function Move-Mod([string]$from, [string]$to) {
    if (Test-There $to) { throw "$([IO.Path]::GetFileName($to)) is already there, so nothing was moved." }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
    if ([IO.Directory]::Exists($from)) { [IO.Directory]::Move($from, $to) } else { [IO.File]::Move($from, $to) }
}
function Set-Mod([string]$dir, $mod, [bool]$on) {
    $moved = New-Object Collections.ArrayList
    try {
        foreach ($m in $mod.Parts) {
            if ($m.On -eq $on) { continue }
            if (-not (Test-There $m.Path)) { throw "$($m.Name) isn't there any more." }
            $to = if ($on) { $m.Rel } else { @(Get-OffPaths $m.Rel)[0] }; Assert-NoLink $dir $m.From; Assert-NoLink $dir $to
            Move-Mod $m.Path (Join-Mod $dir $to); [void]$moved.Add(@($m.Path, (Join-Mod $dir $to)))
        }
    } catch { $why = $_.Exception.Message; foreach ($p in $moved) { Move-Mod $p[1] $p[0] }; throw $why }
}
# A build skips its own mods folder when its NO_MODS switch is 1. VISE and the files beside the program have to be parked.
function Set-AllMods([string]$dir, [bool]$on) {
    $s = Get-ModStore $dir; $beside = @(Get-Mods $dir | Where-Object Kind -in 'vise', 'proxy')
    if ($on) { foreach ($m in $beside) { if (-not $m.On -and $m.CanToggle -and $s.parked -contains $m.Rel) { Set-Mod $dir $m $true } }; $s.parked = @() }
    else { $s.parked = @($beside | Where-Object { $_.On -and $_.CanToggle } | ForEach-Object Rel); Save-ModStore $dir $s; foreach ($m in $beside) { if ($s.parked -contains $m.Rel) { Set-Mod $dir $m $false } } }
    $s.allOff = -not $on; Save-ModStore $dir $s
}
# Pictures and settings that came in the same download. Files that another mod uses too are left out.
function Get-Extras([string]$dir, $mod) {
    if (-not $mod.Pack) { return }
    $s = Get-ModStore $dir; $shared = @($s.packs | Where-Object name -ne $mod.Pack | ForEach-Object files)
    foreach ($f in @($s.packs | Where-Object name -eq $mod.Pack | ForEach-Object files)) {
        if ($f -notlike '*/ViceHook.dll' -and $shared -notcontains $f -and $f -notmatch '^(vodka|sdl3|d3d12|shader-replace)' -and $BuildExes -notcontains $f -and (Test-SafePath $f) -and -not @($mod.Parts | Where-Object { Test-Owns $_.Rel $f }).Count -and [IO.File]::Exists((Join-Mod $dir $f))) { $f }
    }
}
function Remove-Mod([string]$dir, $mod) {
    $extra = @(Get-Extras $dir $mod); foreach ($f in @($mod.Parts | ForEach-Object From) + $extra) { Assert-NoLink $dir $f }
    foreach ($m in $mod.Parts) { if (-not (Test-There $m.Path)) { throw "$($m.Name) isn't there any more." } }
    foreach ($m in $mod.Parts) { & $script:Bin $m.Path }
    foreach ($f in $extra) {
        $p = Join-Mod $dir $f; & $script:Bin $p; if ($f -notlike '*/*') { continue }
        $up = [IO.Path]::GetDirectoryName($p); $top = ($f -split '/')[0]; $stop = if ($ModRoots -contains $top) { (Join-Mod $dir $top).Length } else { $dir.Length }
        while ($up.Length -gt $stop -and -not @([IO.Directory]::GetFileSystemEntries($up)).Count) { [IO.Directory]::Delete($up); $up = [IO.Path]::GetDirectoryName($up) }
    }
    $s = Get-ModStore $dir; foreach ($k in $s.packs) { $k.files = @($k.files | Where-Object { Test-There (Join-Mod $dir (Get-Landing $dir $_)) }) }
    $s.packs = @($s.packs | Where-Object { $_.files.Count }); Save-ModStore $dir $s
}

# ---------- save copies ----------
# VODKA and its relatives keep the story saves in data\7952987A\saves (its import code calls that the active folder). Before a mod goes in
# or gets turned on, they're copied to save-copies, unless nothing changed since the last copy. The newest 10 stay.
$SaveCopyName = '^\d{4}-\d\d-\d\d \d\d-\d\d-\d\d( \d+)?$'
# Nothing for a build that doesn't say where its saves are.
function Get-SaveDir([string]$dir) {
    $b = Get-Build $dir; if (-not $b) { return Join-Mod $dir 'data/7952987A/saves' }
    if (-not $b.own) { Join-Mod (Get-BuildData $b) '7952987A/saves' } elseif ($b.saves) { Join-Mod $b.Home $b.saves }
}
function Get-SavePrint([string]$root) { @(Get-ChildItem -LiteralPath $root -Recurse -File -Force | ForEach-Object { "$($_.FullName.Substring($root.Length))|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" } | Sort-Object) -join "`n" }
function Get-SaveCopies([string]$dir) { $p = Join-Mod $dir 'save-copies'; if ([IO.Directory]::Exists($p)) { @(Get-ChildItem -LiteralPath $p -Directory | Where-Object Name -match $SaveCopyName | Sort-Object Name) } }
# Gives the new copy's name, or nothing when there was no need for one. Throws when it can't, so the mod stays out.
function Copy-Saves([string]$dir) {
    $from = "$(Get-SaveDir $dir)"; $half = ''; if (-not [IO.Directory]::Exists($from)) { return }; $near = Get-Below $from.Replace('\', '/') $dir.TrimEnd('\').Replace('\', '/')
    try {
        if ($near) { Assert-NoLink $dir $near }; Assert-NoLink $dir 'save-copies'
        $now = Get-SavePrint $from; if (-not $now) { return }
        $had = @(Get-SaveCopies $dir); if ($had.Count -and (Get-SavePrint $had[-1].FullName) -eq $now) { return }
        $size = (Get-ChildItem -LiteralPath $from -Recurse -File -Force | Measure-Object Length -Sum).Sum
        if ((New-Object IO.DriveInfo $dir).AvailableFreeSpace -lt $size + 200MB) { throw 'The drive is almost full.' }
        $root = Join-Mod $dir 'save-copies'; [void][IO.Directory]::CreateDirectory($root)
        $name = (Get-Date).ToString('yyyy-MM-dd HH-mm-ss'); $n = 1; $first = $name; while (Test-There (Join-Mod $root $name)) { $n++; $name = "$first $($n.ToString('000'))" }
        $half = Join-Mod $root "$name.part"
        foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File -Force) {
            $to = $half + $f.FullName.Substring($from.Length); [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.File]::Copy($f.FullName, $to); [IO.File]::SetLastWriteTimeUtc($to, $f.LastWriteTimeUtc)
        }
        if ((Get-SavePrint $half) -ne $now) { throw 'The copy didn''t match.' }
        [IO.Directory]::Move($half, (Join-Mod $root $name))
        $about = Join-Mod $root 'how to use these.txt'
        if (-not [IO.File]::Exists($about)) { [IO.File]::WriteAllText($about, "Every folder in here is a copy of your story saves, made right before a mod went in or got turned on.`r`n`r`nTo go back to one: close the game, then copy what's inside that folder over what's in $(if ($near) { $near.Replace('/', '\') } else { $from }).`r`nThe launcher keeps the newest 10. Older ones go to the Recycle Bin.`r`n") }
    } catch {
        $why = $_.Exception.Message; if ($half -and [IO.Directory]::Exists($half)) { try { [IO.Directory]::Delete($half, $true) } catch { } }
        throw "Your saves couldn't be copied first, so nothing was changed. $why"
    }
    foreach ($old in @(Get-SaveCopies $dir | Select-Object -SkipLast 10)) { try { & $script:Bin $old.FullName } catch { } }
    $name
}

# ---------- mods that got pulled ----------
# The signed update list can hold "mod:knotstar-something". Only our own mods can ever be taken out like this.
function Remove-PulledMods([string]$dir, [string[]]$pulled) {
    $ids = @($pulled | Where-Object { $_ -match '^mod:knotstar-[a-z0-9-]+$' } | ForEach-Object { $_.Substring(4) }); if (-not $ids.Count) { return }
    foreach ($m in @(Get-Mods $dir | ForEach-Object Parts | Where-Object { $_.Kind -eq 'lua' -and ($_.Rel -split '/')[-1] -in $ids })) {
        Assert-NoLink $dir $m.From; & $script:Bin $m.Path; ($m.Rel -split '/')[-1]
    }
    # The billboards are a plugin, not a Lua mod. Its pictures go with it.
    if ('knotstar-billboards' -in $ids) { foreach ($m in @(Get-Mods $dir | Where-Object { @($_.Parts | Where-Object Rel -eq 'mods/knotstar-magazines.asi').Count })) { Remove-Mod $dir $m; $b = Join-Mod $dir 'mods/knotstar-magazines'; if ([IO.Directory]::Exists($b)) { & $script:Bin $b }; 'Furry billboards' } }
}

# ---------- adding ----------
# A zip is unpacked into its own temporary folder first. Returns a name and a list of files.
function Read-ModSource([string]$path, [string]$stage) {
    $name = [IO.Path]::GetFileNameWithoutExtension($path); $base = $path
    if ([IO.Directory]::Exists($path)) {
        $name = [IO.Path]::GetFileName($path.TrimEnd('\'))
        if ((Get-Build $path) -or [IO.File]::Exists((Join-Mod $path 'game_scarlett_master.exe'))) { throw 'That''s a whole game or VODKA folder, or another build, not a mod.' }
    } elseif ($path -like '*.zip') {
        $base = [IO.Path]::Combine($stage, [Guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($base)
        try { $z = [IO.Compression.ZipFile]::OpenRead($path) } catch { throw 'The zip won''t open. Try downloading it again.' }
        try {
            $in = @($z.Entries | Where-Object { $_.FullName -notmatch '[\\/]$' }); $size = ($in | Measure-Object Length -Sum).Sum
            if ($in.Count -gt 20000 -or $size -gt 8GB -or $size -gt (New-Object IO.DriveInfo $base).AvailableFreeSpace - 1GB) { throw 'It''s too big to unpack here.' }
            foreach ($e in $in) { if (-not (Test-SafePath $e.FullName)) { throw "The zip tries to write outside its own folder or uses a bad file name, so it was left alone." } }
            foreach ($e in $in) { $to = Join-Mod $base $e.FullName; [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to) }
        } finally { $z.Dispose() }
    } elseif ($path -match '\.(7z|rar|tar|gz|xz)$') { throw 'Unpack it first, then drop the folder in here.' }
    else { return [pscustomobject]@{ Name = $name; Files = @([pscustomobject]@{ Rel = [IO.Path]::GetFileName($path); From = $path }) } }
    $base = [IO.Path]::GetFullPath($base).TrimEnd('\'); $files = @(Get-ChildItem -LiteralPath $base -Recurse -File -Force | Select-Object -First 20001)
    if ($files.Count -gt 20000) { throw 'There are too many files in there for one mod.' }
    [pscustomobject]@{ Name = $name; Files = @($files | ForEach-Object { [pscustomobject]@{ Rel = $_.FullName.Substring($base.Length + 1).Replace('\', '/'); From = $_.FullName } }) }
}
function Get-Parent([string]$rel) { if ($rel -like '*/*') { $rel.Substring(0, $rel.LastIndexOf('/')) } else { '' } }
function Get-Below([string]$rel, [string]$top) { if (-not $top) { $rel } elseif ($rel.StartsWith("$top/", [StringComparison]::OrdinalIgnoreCase)) { $rel.Substring($top.Length + 1) } }

# Says no to a mod the build isn't known to load, before anybody gets asked about it.
function Assert-Loads([string]$dir, $plan) {
    $b = Get-Build $dir; if (-not $b) { return }; $no = @()
    if (($plan.Vise -or 'VISE' -in $plan.Needs) -and -not (Test-Loads $b 'vise' '')) { $no += 'VISE' }
    if (('ViceHook' -in $plan.Needs -or @($plan.Files | Where-Object { $_.To -match '(^|/)ViceHook\.dll$|^mods/scripts/' }).Count) -and -not (Test-Loads $b 'lua' '')) { $no += 'ViceHook' }
    if (-not $no.Count) {
        foreach ($f in $plan.Files) {
            if ($f.To -match '^(plugins|scripts|packages)/|^mods/(stream|textures)/') { if (-not (Test-Loads $b 'vise' '')) { $no += 'VISE' } }
            elseif ($f.To -match '^mods/[^/]+\.(asi|dll)$') { if (-not (Test-Loads $b 'native' $f.To)) { $no += ".$($matches[1])" } }
            elseif ($f.To -match '^[^/]+\.dll$' -and -not (Test-Loads $b 'proxy' $f.To)) { $no += $f.To }
        }
    }
    if ($no.Count) { throw "It needs $(@($no | Select-Object -Unique) -join ' and ') to load, and that isn't known to work with $($b.name) from here. Nothing was added." }
}
# Decides where every file goes. Throws in plain words when there's nothing to add or it isn't safe to.
function Get-ModPlan([string]$dir, $source) {
    $has = Get-Loaders $dir; $name = ($source.Name -replace '[<>:"/\\|?*\x00-\x1f]', '').TrimEnd('. '); if (-not $name -or -not (Test-SafePath $name)) { $name = 'mod' }
    $files = @($source.Files | Where-Object { $_.Rel -notmatch '(^|/)(__MACOSX|\.git|\.github|\.vs)/' }); $clean = Get-CleanName $name
    $strip = { param($list)
        while ($list.Count) {
            $tops = @($list | ForEach-Object { ($_.Rel -split '/')[0] } | Select-Object -Unique); $t = $tops[0]; $rels = @($list | ForEach-Object Rel)
            if ($tops.Count -ne 1 -or $rels[0] -notlike '*/*' -or $ModRoots -contains $t -or $t -eq 'stream' -or $rels -contains "$t/main.lua" -or $rels -contains "$t/vise.mod.json") { break }
            $list = @($list | ForEach-Object { [pscustomobject]@{ Rel = $_.Rel.Substring($t.Length + 1); From = $_.From } })
        }
        , $list }
    $whole = & $strip $files
    if (@($whole | ForEach-Object Rel) -contains 'vise-bundle.json') { return Get-VisePlan $dir $whole }
    if (@($whole | Where-Object { $_.Rel -match '^(CMakeLists\.txt|Cargo\.toml|[^/]+\.(sln|vcxproj))$' }).Count) { throw 'This is the mod''s source code, not the finished mod. Get the download from its releases page.' }
    $own = @($whole | ForEach-Object { ($_.Rel -split '/')[-1] } | Where-Object { $BuildExes -contains $_ })[0]; if ($own) { throw "It comes with its own $own, so it has to be set up with its own installer." }
    # Some mods bring a whole VISE along. That part is left to VISE's own download, so an old copy never lands on a newer one.
    if (@($whole | Where-Object { $_.Rel -match '(^|/)vise_core\.dll$' }).Count) { $files = @($files | Where-Object { $_.Rel -notmatch '(^|/)(xinput1_4\.dll|vise_core\.dll|vise\.ini|vise-bundle\.json|profiles/[^/]+\.json|plugins/vise-[^/]+)$' }); $needVise = 'VISE' }
    $files = & $strip @($files | Where-Object { $leaf = ($_.Rel -split '/')[-1]; $RunTypes -contains [IO.Path]::GetExtension($leaf) -or $leaf -notmatch $DocNames -or $_.Rel -match '(^|/)assets/' })
    # Now that the wrapping folders are gone, folders of licenses and guides can go as well.
    $files = & $strip @($files | Where-Object { $_.Rel -notmatch '^([^/]+/)?(licen[sc]es?|docs)/' })
    $plan = [pscustomobject]@{ Name = $name; Vise = $false; Files = New-Object Collections.ArrayList; Needs = @($needVise | Where-Object { $_ }); Skipped = @() }
    $name = if ($clean) { $clean } else { $name }; $done = @{}; $put = { param($f, $to) $done[$f.Rel] = $true; [void]$plan.Files.Add([pscustomobject]@{ From = $f.From; To = $to }) }
    $hook = $has.Hook -or @($files | Where-Object { $_.Rel -match '(^|/)ViceHook\.dll$' }).Count
    $run = @($files | Where-Object { $RunTypes -contains [IO.Path]::GetExtension($_.Rel) }); foreach ($f in $run) { $done[$f.Rel] = $true }

    foreach ($f in $files | Where-Object { $_.Rel -match '(^|/)vise\.mod\.json$' }) {
        $top = Get-Parent $f.Rel; try { $j = [IO.File]::ReadAllText($f.From) | ConvertFrom-Json } catch { throw 'Its vise.mod.json is broken.' }
        $id = "$($j.id)"; if ($j.schema -ne 'vise.mod.v1' -or $id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$' -or $id.Contains('..') -or $id -in 'lib', 'examples' -or -not (Test-SafePath $id)) { throw 'Its vise.mod.json has a bad name in it.' }
        if ($has.Vise -and -not $has.Packages) { throw 'It needs a newer VISE. Update VISE first.' }
        foreach ($g in $files) { $b = Get-Below $g.Rel $top; if ($b -and -not $done[$g.Rel]) { & $put $g "packages/$id/$b" } }
        $plan.Needs += 'VISE'
    }
    foreach ($f in $files | Where-Object { $_.Rel -match '(^|/)main\.lua$' -and -not $done[$_.Rel] } | Sort-Object { $_.Rel.Length }) {
        if ($done[$f.Rel]) { continue }
        $top = Get-Parent $f.Rel; $own = if ($top) { ($top -split '/')[-1] } else { $name }
        foreach ($g in $files) { $b = Get-Below $g.Rel $top; if ($b -and -not $done[$g.Rel]) { & $put $g "mods/scripts/$own/$b" } }
        if (-not $hook) { $plan.Needs += 'ViceHook' }
    }
    # The author already sorted these into mods, plugins and scripts. A scripts folder full of .lua is ViceHook's, .luau is VISE's.
    $luaOnly = @($files | Where-Object { $_.Rel -match '^scripts/.*\.lua$' }).Count -and -not @($files | Where-Object { $_.Rel -match '^scripts/.*\.luau$' }).Count
    foreach ($f in $files) {
        if ($done[$f.Rel] -or $f.Rel -notmatch '^(mods|plugins|scripts)/') { continue }
        if ($luaOnly -and $f.Rel -like 'scripts/*') { & $put $f "mods/$($f.Rel)"; continue }
        & $put $f $f.Rel; if ($f.Rel -match '\.(asi|luau)$' -and $f.Rel -notlike 'mods/*') { $plan.Needs += 'VISE' }
    }
    $left = @($files | Where-Object { -not $done[$_.Rel] }); $ext = { param($f) [IO.Path]::GetExtension($f.Rel).ToLowerInvariant() }
    $homes = @{}; $bins = @($left | Where-Object { (& $ext $_) -in '.asi', '.dll' })
    foreach ($f in $bins | Sort-Object { ($_.Rel -split '/').Count }, { (& $ext $_) -eq '.dll' }) {
        $leaf = ($f.Rel -split '/')[-1]; $top = Get-Parent $f.Rel
        # A .dll in a folder below the mod is a part of it and has to stay in that folder.
        if (-not $homes.ContainsKey($top) -and @($homes.Keys | Where-Object { Get-Below $f.Rel $_ }).Count) { continue }
        $code = Get-ModCode $f.From
        if (-not $code.Ok) { throw "$leaf isn't a 64-bit Windows mod." }
        if ($leaf -eq 'xinput1_4.dll') { throw 'It''s a mod loader that uses xinput1_4.dll. For VISE, add the whole VISE zip.' }
        if ($leaf -in 'SDL3.dll', 'D3D12Core.dll', 'vise_core.dll') { throw "$leaf belongs to VODKA or VISE, so it was left alone." }
        if ($ProxyNames -contains $leaf) { if (-not $homes.ContainsKey($top)) { $homes[$top] = '' }; & $put $f $leaf.ToLowerInvariant(); continue }
        if (-not $homes.ContainsKey($top)) {
            $homes[$top] = 'mods'
            if ($leaf -eq 'ViceHook.dll') { }
            elseif ($code.Vise -and ($has.Vise -or -not $code.Hook) -or $code.Shvi) { $homes[$top] = 'plugins'; $plan.Needs += 'VISE' }
            elseif ($code.Hook -and -not $hook) { if ($has.Vise) { $homes[$top] = 'plugins' } else { $plan.Needs += 'ViceHook' } }
        }
        & $put $f "$($homes[$top])/$leaf".TrimStart('/')
    }
    $luau = @($left | Where-Object { (& $ext $_) -eq '.luau' } | Sort-Object { ($_.Rel -split '/').Count })
    if ($luau.Count) { $plan.Needs += 'VISE'; $top = Get-Parent $luau[0].Rel; if (-not $homes.ContainsKey($top)) { $homes[$top] = 'scripts' }; foreach ($f in $luau) { $b = Get-Below $f.Rel $top; if ($b) { & $put $f "scripts/$b" } } }
    foreach ($f in $left) {
        if ($done[$f.Rel]) { continue }
        $e = & $ext $f
        if ($StreamTypes -contains $e) { & $put $f "mods/stream/$name/$($f.Rel -replace '^stream/', '')"; $plan.Needs += 'VISE' }
        elseif ($e -eq '.dgtex') { & $put $f "mods/textures/$(($f.Rel -split '/')[-1])"; $plan.Needs += 'VISE' }
        elseif ($e -ne '.rpf') {
            # Settings and pictures travel with the mod they sit next to.
            $top = $homes.Keys | Where-Object { Get-Below $f.Rel $_ } | Sort-Object Length -Descending | Select-Object -First 1
            if ($null -ne $top) { & $put $f "$($homes[$top])/$(Get-Below $f.Rel $top)".TrimStart('/') }
        }
    }
    $plan.Skipped = @(@($run) + @($files | Where-Object { -not $done[$_.Rel] -and $_.Rel -match '\.(rpf|asi|dll)$' }) | ForEach-Object { ($_.Rel -split '/')[-1] } | Where-Object { $_ -notmatch '^(un)?install|setup|^update|^build' } | Select-Object -Unique)
    $main = @($plan.Files | Where-Object { $_.To -match '\.(asi|dll|luau|lua|dgtex|meta|xml|ymt|rpf)$' -or $_.To -match '^(packages|mods/stream)/' })
    if (-not $main.Count) {
        if (@($files | Where-Object { $_.Rel -match '\.(so|elf)$' }).Count) { throw 'This download is for Linux or a console. Get the Windows one.' }
        if ($run.Count) { throw "It only has an installer or an app ($(($run[0].Rel -split '/')[-1])), and this launcher never runs those. Follow the mod's own guide and pick your build folder." }
        if (@($files | Where-Object { $_.Rel -like '*.rpf' }).Count) { throw 'It swaps the game''s own .rpf files. This launcher leaves your game files alone.' }
        throw 'There''s no mod in there that goes with VODKA or VISE.'
    }
    $twice = $plan.Files | Group-Object To | Where-Object Count -gt 1 | Select-Object -First 1
    if ($twice) { throw "There's more than one version of $(($twice.Name -split '/')[-1]) in there. Unpack it and add the one you want." }
    foreach ($f in $plan.Files) { if (-not (Test-SafePath $f.To)) { throw 'It uses a bad file name, so it was left alone.' } }
    $plan.Needs = @($plan.Needs | Select-Object -Unique | Where-Object { $_ -ne 'VISE' -or -not $has.Vise })
    if (-not $clean) { $name = [IO.Path]::GetFileNameWithoutExtension((@($plan.Files | Where-Object { $_.To -match '\.(asi|dll|luau)$' -and $_.To -notlike '*/lib/*' }) + $main)[0].To) }
    # The same name with none of the same files is a different mod.
    $packs = (Get-ModStore $dir).packs; $plan.Name = $name; $i = 1
    while (@($packs | Where-Object { $_.name -eq $plan.Name -and -not @($_.files | Where-Object { @($plan.Files | ForEach-Object To) -contains $_ }).Count }).Count) { $i++; $plan.Name = "$name $i" }
    $plan
}
# VISE's own zip. Its guide says to check every file against SHA256SUMS.txt and to keep the player's settings.
function Get-VisePlan([string]$dir, $files) {
    $by = @{}; foreach ($f in $files) { $by[$f.Rel] = $f.From }
    $j = [IO.File]::ReadAllText($by['vise-bundle.json']) | ConvertFrom-Json
    if ($j.schema -ne 'vise.bundle_manifest.v1' -or $j.platform -ne 'windows-x64') { throw 'This VISE download isn''t for Windows. Get the one that starts with VISE-Runner-Bundle and ends in windows-x64.' }
    foreach ($n in 'SHA256SUMS.txt', 'xinput1_4.dll', 'vise_core.dll') { if (-not $by[$n]) { throw "VISE's $n is missing. Download it again." } }
    $plan = [pscustomobject]@{ Name = "VISE $($j.version)"; Vise = $true; Files = New-Object Collections.ArrayList; Needs = @(); Skipped = @() }
    foreach ($line in [IO.File]::ReadAllLines($by['SHA256SUMS.txt'])) {
        if ($line -notmatch '^([0-9a-fA-F]{64}) [ *](.+)$') { continue }
        $sum, $rel = $matches[1], $matches[2]
        if (-not (Test-SafePath $rel) -or -not $by[$rel] -or (Get-FileHash -LiteralPath $by[$rel] -Algorithm SHA256).Hash -ne $sum) { throw 'VISE''s files don''t match its own checklist. Download it again.' }
        if ($rel -match '^(xinput1_4\.dll|vise_core\.dll|vise-bundle\.json|vise\.ini|(profiles|plugins|scripts|tools|mods)/.+)$') { [void]$plan.Files.Add([pscustomobject]@{ From = $by[$rel]; To = $rel }) }
    }
    if (-not @($plan.Files | Where-Object To -eq 'xinput1_4.dll').Count) { throw 'VISE''s files don''t match its own checklist. Download it again.' }
    $now = Join-Mod $dir 'xinput1_4.dll'
    if ([IO.File]::Exists($now) -and -not (Get-ModCode $now).Core) { throw 'Another mod loader is already using xinput1_4.dll. Turn it off or take it out first.' }
    $plan
}
function Get-DllVersion([string]$path) { $i = [Diagnostics.FileVersionInfo]::GetVersionInfo($path); New-Object Version $i.FileMajorPart, $i.FileMinorPart, $i.FileBuildPart, $i.FilePrivatePart }
# Turns a plan into copies. Your own settings and saves stay, and a ViceHook.dll or its vicerpf.exe is only replaced by a newer one.
function Get-ModJobs([string]$dir, $plan) {
    $known = @((Get-ModStore $dir).packs | ForEach-Object files)
    foreach ($f in $plan.Files) {
        $land = Get-Landing $dir $f.To; $to = Join-Mod $dir $land; Assert-NoLink $dir $land
        if ([IO.Directory]::Exists($to)) { throw "There's a folder called $([IO.Path]::GetFileName($to)) in the way." }
        $there = [IO.File]::Exists($to)
        if ($there -and ($f.To -eq 'vise.ini' -or $f.To -like 'scripts/.data/*' -or $f.To -match '^(mods|plugins)/(?!scripts/).*\.(ini|cfg|toml|json)$')) { continue }
        if ($there -and $f.To -eq 'mods/ViceHook.dll') { $new, $now = (Get-DllVersion $f.From), (Get-DllVersion $to); if ($new -lt $now -or ($new -eq $now -and $plan.Name -notlike 'ViceHook*')) { continue } }
        if ($there -and $f.To -eq 'mods/vicerpf/vicerpf.exe' -and (Get-DllVersion $f.From) -le (Get-DllVersion $to)) { continue }
        if ($there -and $ModRoots -notcontains ($f.To -split '/')[0] -and -not $plan.Vise) {
            if ($known -notcontains $f.To) { throw "There's already a $($f.To) in the build folder, so nothing was changed." }
            if ($f.To -match '\.(ini|cfg|toml|json)$') { continue }
        }
        [pscustomobject]@{ From = $f.From; To = $to; There = $there }
    }
}
# Copies everything, or puts it all back if one file fails. Replaced files go to the Recycle Bin.
function Install-Mod([string]$dir, $plan) {
    $s = Get-ModStore $dir; $made = New-Object Collections.ArrayList; $old = New-Object Collections.ArrayList; $jobs = @(Get-ModJobs $dir $plan)
    try {
        foreach ($f in $jobs) {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f.To))
            if ($f.There) { $aside = "$($f.To).old"; if (Test-There $aside) { $aside = "$($f.To).$([Guid]::NewGuid().ToString('N').Substring(0, 6)).old" }; [IO.File]::Move($f.To, $aside); [void]$old.Add(@($aside, $f.To)) }
            if (Test-There $f.To) { throw "$([IO.Path]::GetFileName($f.To)) is in the way." }
            [void]$made.Add($f.To); [IO.File]::Copy($f.From, $f.To, $false)
        }
    } catch {
        $why = $_.Exception.Message
        foreach ($p in $made) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
        foreach ($p in $old) { [IO.File]::Move($p[0], $p[1]) }
        throw "It couldn't copy everything, so it was put back how it was. $why"
    }
    foreach ($p in $old) { & $script:Bin $p[0] }
    # A vicerpf.exe that was there already isn't this mod's, so taking the mod out leaves it.
    $mine = @($plan.Files | ForEach-Object To | Where-Object { $_ -ne 'mods/vicerpf/vicerpf.exe' -or @($jobs | Where-Object To -eq (Join-Mod $dir $_)).Count }); $key = if ($plan.Vise) { 'VISE' } else { $plan.Name }
    $was = @($s.packs | Where-Object name -eq $key | ForEach-Object files)
    $s.packs = @($s.packs | Where-Object name -ne $key) + [pscustomobject]@{ name = $key; files = @(@($was) + $mine | Where-Object { $_ } | Select-Object -Unique) }
    Save-ModStore $dir $s
}
