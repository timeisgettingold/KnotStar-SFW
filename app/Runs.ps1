# What a run of the game leaves behind: its log, what a crash probably was, and how long you've played. No window code in here.

# ---------- the log ----------
# A fresh file for the next run. The one from before is kept too. Nothing when the folder can't be written to, and then the game just starts without a log.
function New-RunLog([string]$dir) {
    try {
        [void][IO.Directory]::CreateDirectory($dir); $now = "$dir\game.log"; $before = "$dir\game-before.log"
        if ([IO.File]::Exists($now)) { if ([IO.File]::Exists($before)) { [IO.File]::Delete($before) }; [IO.File]::Move($now, $before) }
        [IO.File]::WriteAllText($now, ''); $now
    } catch { '' }
}
# The end of a log, also while the game is still writing to it. Color codes are left out.
function Read-LogEnd([string]$file, [int]$kb = 64) {
    if (-not $file -or -not [IO.File]::Exists($file)) { return '' }
    try {
        $f = New-Object IO.FileStream $file, 'Open', 'Read', 'ReadWrite, Delete'
        try {
            $from = [Math]::Max([long]0, $f.Length - $kb * 1024); [void]$f.Seek($from, 'Begin'); $text = (New-Object IO.StreamReader $f, ([Text.Encoding]::UTF8)).ReadToEnd()
        } finally { $f.Dispose() }
        if ($from) { $cut = $text.IndexOf("`n"); if ($cut -ge 0) { $text = $text.Substring($cut + 1) } }   # the first line is only half there
        $text -replace '\x1b\[[0-9;]*[A-Za-z]', '' -replace '\x00', ''
    } catch { '' }
}
# Takes out what could tell others who you are: the name in C:\Users\<name>, and what your PC is called.
function Hide-Names([string]$text) {
    $text = $text -replace '(?i)([\\/]+(?:Users|home)[\\/]+)[^\\/\r\n"''<>|:*?]+', '$1someone'
    foreach ($n in $env:COMPUTERNAME, $env:USERNAME) { if ("$n".Length -ge 4) { $text = $text -replace "(?i)(?<![A-Za-z0-9])$([regex]::Escape($n))(?![A-Za-z0-9])", 'someone' } }
    $text
}

# ---------- what a crash probably was ----------
# The codes and lines come from VODKA's source and from the troubleshooting pages of Mandy, Palmline and Clancy. They all run the same game, so an
# address inside it means the same thing in every build. The first rule that fits wins, and when none does, it says so instead of guessing.
#   $code  what the program closed with, or nothing    $mods  the mod files that were on
function Get-CrashHelp($b, $code, [string]$log, [string]$game, [string[]]$mods = @()) {
    $n = $b.name; $hex = if ($null -ne $code) { '0x{0:X8}' -f [int]$code } else { '' }; $again = "Start it again. If it keeps happening, save a copy of the log and show it to the people who make $n."
    $driver = 'Update your graphics driver.'; $lower = 'Go down to Series S and 1920x1080 in Settings.'; $close = 'Close other programs, browsers most of all.'
    $fast = 'On a laptop with two graphics cards, pick the fast one for the game in Windows: Settings, System, Display, Graphics.'
    $at = [regex]::Matches($log, '(?i)unhandled exception (0x[0-9a-f]+) at ([^\s+]+)\+(0x[0-9a-f]+)') | Select-Object -Last 1
    $in = if ($at) { $at.Groups[2].Value } else { '' }; $spot = if ($in -like '*-image-*') { $at.Groups[3].Value.ToLower() } else { '' }
    $file = 'data\ttdb\graphics\ttdb_graphics.ttpf'; $gone = $game.Trim() -and [IO.Directory]::Exists($game.Trim()) -and -not [IO.File]::Exists([IO.Path]::Combine($game.Trim(), $file))
    $mod = $mods | Where-Object { $in -and [IO.Path]::GetFileName($_) -eq $in } | Select-Object -First 1
    $said = [regex]::Matches($log, '(?m)^\s*Error: (.+?)\s*$') | Select-Object -Last 1
    $id, $what, $try = switch ($true) {
        ($hex -eq '0x00000051' -or $log -match 'the chosen file is not the game') { 'wrong-file', "$n says the file in your game folder isn't the game.", @('Open Settings and pick the folder of your own copy, the one with game_scarlett_master.exe and MicrosoftGame.config in it.'); break }
        ($hex -eq '0x0000004E' -or $log -match 'unsupported GPU|no usable D3D12 device') { 'card', "Your graphics card or its driver can't run the game.", @("$driver An old one can hide what the card is able to do.", 'The card needs hardware ray tracing, like a GeForce RTX or a Radeon RX 6000 or newer.', $fast); break }
        ($hex -eq '0xC0000135') { 'runtime', "Windows couldn't find a file that $n needs to start.", @("Install Microsoft's Visual C++ runtime for x64. Only get it from Microsoft.", "If that doesn't help, unzip $n again, all of it."); break }
        ([bool]$mod) { 'mod', "It crashed inside one of your mods: $in.", @("Turn that one off on the Mods page and start the game again. If it runs then, tell the mod's author."); break }
        ($log -match '(?i)windows commit limit reached|LLVM ERROR: out of memory' -or $hex -in '0xC0000017', '0xC000012D') { 'memory', 'Your PC ran out of memory.', @($close, 'Let Windows manage the page file, and keep some space free on the drive it is on.'); break }
        ($log -match 'no host copy of the texture; stopping') { 'texture', 'It lost a texture it needs. That mostly happens on laptops with two graphics cards, and on cards with 8 GB or less.', @($fast, $lower); break }
        ($spot -eq '0x3e42541' -or ($hex -eq '0x80000003' -and $gone)) {
            'game-file', $(if ($gone) { "Your copy of the game is missing $file." } else { "The game stopped at a spot that mostly means $file is damaged." }), @('Copy the whole game folder over again from your own copy, and make sure every file comes along.'); break }
        ($spot -in '0x2215c35', '0x23cf683') { 'froze', 'The game got stuck for 30 seconds, so it closed itself.', @('Start it again. Shaders that were finished are kept, so the next try can get further.', $close); break }
        ($spot -eq '0x2279daa') { 'streaming', 'The game got stuck while it was loading a scene. That mostly happens on cards with 8 GB or less.', @($lower, $close); break }
        ($spot -eq '0x247af2d') { 'size', "This version of $n doesn't like the resolution you picked.", @('Pick 1920x1080 with Series S, or 3840x2160 with Series X.', "Look for a newer version of $n."); break }
        ($hex -in '0x887A0005', '0x887A0006', '0x887A0007' -or $log -match '(?i)host gpu failure:|0x887a000[567]') { 'card-gone', 'The graphics card stopped answering, so Windows reset it.', @("$driver If the card is overclocked, turn that off.", $lower); break }
        ($in -match '(?i)^(nvwgf2umx|nvlddmkm|amdxc64|amdxx64|atidxx64|igd12umd64|sl\.\w+|nvngx\w*)\.dll$') { 'driver', "It crashed inside the graphics driver ($in).", @($driver, 'Turn frame generation off, and close overlays like RivaTuner or MSI Afterburner.'); break }
        ($log -match "panicked at") { 'bug', "$n ran into a bug of its own.", @("Look for a newer version of $n.", $again); break }
        ($hex -eq '0xCFFFFFFF') { 'not-responding', 'Windows closed the game because it stopped responding.', @('Next time, wait about half a minute before you close it. It often gets going again.', $close); break }
        ([bool]$said) { 'said', "$n stopped with this message: $($said.Groups[1].Value.Substring(0, [Math]::Min(220, $said.Groups[1].Value.Length)))", @($again); break }
        ($hex -in '0x80000003', '0xC0000409') { 'unknown', "The game stopped itself because one of its own checks failed (code $hex). That alone doesn't say why.", @($again); break }
        ($hex -eq '0xC0000005') { 'unknown', "The game tried to use memory that isn't there (code $hex). That alone doesn't say why.", @($again); break }
        ($hex -eq '0xC000001D') { 'unknown', "The processor got an instruction it can't run (code $hex).", @('If the processor is overclocked, turn that off.', $again); break }
        default { 'unknown', $(if ($hex) { "It closed with code $(if ([int]$code -ge 0 -and [int]$code -lt 1000) { [int]$code } else { $hex }), and that alone doesn't say why." } else { "It didn't leave a code, so there's no telling why." }), @($again) }
    }
    # With no better idea, the mods are the first thing to rule out.
    if ($id -in 'unknown', 'bug', 'said' -and @($mods).Count) { $try = @('Turn all your mods off on the Mods page and try again. If it runs then, turn them back on one at a time.') + $try }
    [pscustomobject]@{ Id = $id; What = $what; Try = @($try); Code = $hex; Link = $(if ($id -eq 'runtime') { 'https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist' } else { '' }) }
}

# ---------- play time ----------
function Read-Times([string]$file) {
    $t = [pscustomobject]@{ seconds = 0.0; sessions = 0; longest = 0.0; last = '' }
    try { $j = [IO.File]::ReadAllText($file) | ConvertFrom-Json; foreach ($k in 'seconds', 'sessions', 'longest') { if ([double]$j.$k -gt 0) { $t.$k = [double]$j.$k } }; $t.last = "$($j.last)" } catch { }   # no file yet, or a broken one
    $t
}
# Adds to the total. $now is how long this session has been so far, $new is true the first time a session gets saved.
function Add-Time([string]$file, [double]$secs, [double]$now, [bool]$new) {
    $t = Read-Times $file; $t.seconds = [Math]::Round($t.seconds + $secs, 1); if ($new) { $t.sessions++ }; $t.longest = [Math]::Round([Math]::Max($t.longest, $now), 1); $t.last = (Get-Date).ToString('yyyy-MM-dd')
    $part = "$file.new"; [IO.File]::WriteAllText($part, (ConvertTo-Json $t)); if ([IO.File]::Exists($file)) { [IO.File]::Replace($part, $file, [NullString]::Value) } else { [IO.File]::Move($part, $file) }   # a full disk never leaves half a file
    $t
}
function Format-Long([double]$secs) {
    $m = [int][Math]::Floor($secs / 60); if ($m -lt 1) { return "$([int][Math]::Floor($secs)) sec" }
    if ($m -lt 60) { "$m min" } elseif ($m % 60) { "{0:N0} h $($m % 60) min" -f [Math]::Floor($m / 60) } else { '{0:N0} h' -f ($m / 60) }
}
function Format-Clock([double]$secs) { $s = [int][Math]::Floor($secs); '{0}:{1:00}:{2:00}' -f [Math]::Floor($s / 3600), ([Math]::Floor($s / 60) % 60), ($s % 60) }
