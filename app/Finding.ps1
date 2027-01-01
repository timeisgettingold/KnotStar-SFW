# Finds the game and the builds on this PC, and makes the shortcut. No window code in here.
# Looking only reads the names of folders and files. Nothing gets opened, changed or sent anywhere.
$GameExe = 'game_scarlett_master.exe'

# Where to look: around the launcher and in the usual places first, then on every drive that's plugged in.
function Get-FindRoots([string]$home0) {
    $all = @($home0, [IO.Path]::GetDirectoryName($home0)) + @('Desktop', 'MyDocuments' | ForEach-Object { [Environment]::GetFolderPath($_) }) + @([IO.Path]::Combine($env:USERPROFILE, 'Downloads'))
    $all += @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -in 'Fixed', 'Removable' -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
    @($all | Where-Object { $_ -and [IO.Directory]::Exists($_) } | Select-Object -Unique)
}
# Runs off to the side, so the window never freezes. Look at .Done, .Games and .Hits, and set .On to $false to stop it.
# It goes through all places level by level, so what isn't buried deep turns up first.
function Start-Finding([string[]]$roots, [int]$secs = 40, [int]$deep = 5) {
    $names = @($Builds | ForEach-Object { @($_.exe) + $_.look } | Where-Object { $_ } | ForEach-Object { [IO.Path]::GetFileName($_).ToLower() } | Select-Object -Unique)
    $f = [hashtable]::Synchronized(@{ On = $true; Done = $false; Late = $false; Seen = 0; Games = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList)); Hits = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList)) })
    $run = [PowerShell]::Create().AddScript({ param($f, $roots, $names, $game, $secs, $deep)
            $skip = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase); foreach ($x in 'Windows', 'Windows.old', 'ProgramData', '$Recycle.Bin', 'System Volume Information', 'Recovery', 'PerfLogs', 'MSOCache', 'WindowsApps', 'AppData', 'node_modules', '.git') { [void]$skip.Add($x) }
            $want = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase); foreach ($x in $names) { [void]$want.Add($x) }
            $been = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase); $todo = New-Object Collections.Queue; $clock = [Diagnostics.Stopwatch]::StartNew()
            foreach ($r in $roots) { $todo.Enqueue(@($r, 0)) }
            try {
                while ($todo.Count -and $f.On) {
                    if ($clock.Elapsed.TotalSeconds -gt $secs) { $f.Late = $true; break }
                    $dir, $level = $todo.Dequeue(); if (-not $been.Add($dir.TrimEnd('\'))) { continue }; $f.Seen++
                    try {
                        $isGame = $false
                        foreach ($file in [IO.Directory]::EnumerateFiles($dir)) {
                            $name = [IO.Path]::GetFileName($file)
                            if ($name -eq $game) { [void]$f.Games.Add($dir); $isGame = $true } elseif ($want.Contains($name)) { if (-not $f.Hits.Contains($dir)) { [void]$f.Hits.Add($dir) } }
                        }
                        if ($isGame -or $level -ge $deep) { continue }   # the game's own folder is huge, and there's nothing else in it
                        foreach ($d in (New-Object IO.DirectoryInfo $dir).EnumerateDirectories()) { if (-not $skip.Contains($d.Name) -and -not ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $todo.Enqueue(@($d.FullName, ($level + 1))) } }
                    } catch { }   # a folder this account may not look into
                }
            } finally { $f.Done = $true }
        })
    foreach ($a in $f, $roots, $names, $GameExe, $secs, $deep) { [void]$run.AddArgument($a) }
    [void]$run.BeginInvoke(); $f
}
# The builds behind the hits. A program in bin or deeper belongs to a folder further up.
function Get-FoundBuilds($f) {
    $seen = @{}
    foreach ($hit in @($f.Hits.ToArray())) {
        $at = $hit; for ($i = 0; $i -lt 3 -and $at; $i++) { $b = Get-Build $at; if ($b) { if (-not $seen[$b.Home]) { $seen[$b.Home] = $true; $b }; break }; $at = [IO.Path]::GetDirectoryName($at) }
    }
}

# ---------- shortcut ----------
# What starts this launcher and goes straight into the game. The .cmd file isn't used, because it closes right away and Steam would think the game did too.
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
function Get-StartLine([string]$script, [bool]$play) { "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`"$(if ($play) { ' -Play -CloseAfter' })" }
# Windows takes a PNG inside an .ico file, so the logo only needs a small header.
function Write-Icon([string]$to, [byte[]]$png, [int]$size) {
    $m = New-Object IO.MemoryStream; $w = New-Object IO.BinaryWriter $m; $s = [byte]$(if ($size -ge 256) { 0 } else { $size })
    foreach ($x in [int16]0, [int16]1, [int16]1) { $w.Write($x) }; $w.Write($s); $w.Write($s); $w.Write([int16]0); $w.Write([int16]1); $w.Write([int16]32); $w.Write([int]$png.Length); $w.Write([int]22); $w.Write($png); $w.Flush()
    [IO.File]::WriteAllBytes($to, $m.ToArray())
}
function New-StartShortcut([string]$to, [string]$script, [string]$icon, [string]$about) {
    $shell = New-Object -ComObject WScript.Shell
    try { $l = $shell.CreateShortcut($to); $l.TargetPath = $PowerShellExe; $l.Arguments = Get-StartLine $script $true; $l.WorkingDirectory = [IO.Path]::GetDirectoryName($script); $l.WindowStyle = 7; $l.Description = $about; if ($icon) { $l.IconLocation = "$icon,0" }; $l.Save() }
    finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($shell) }
}
