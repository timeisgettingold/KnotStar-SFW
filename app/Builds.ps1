# Which GTA VI PC builds this launcher knows, how each one starts, and what it can load. No window code in here.
# A new build is one more line. What's in a line comes from that build's own README, settings list or source code (BUILD_SUPPORT.md says which), never from a guess.
#   exe      the program that gets started, inside the picked folder. More than one: the first that's there
#   look     another file that shows it's this build, for programs with a name anything could have
#   own      it has its own launcher. That gets opened, and the settings are left to it
#   prefix   what its settings start with, like LARP_ in LARP_RESOLUTION
#   same     VODKA switches it has as well, under its own prefix. All others are left out
#   rates    the only frame caps it takes. None listed: any
#   prepare  its shader commands, one after another. None listed: no Shaders page
#   loads    what the Mods page can offer: native (mods\*.dll and *.asi), dll (only the .dll ones), hook (ViceHook's Lua mods), vise (VISE and the mods made for it)
#   beside   the .dll files it loads from next to its program. * is all that mods use. Not offered when the program sits in bin, since mods go in the folder above
#   title    its title bar says "N fps X ms/frame N draws/frame", so the loading bar can follow it
#   count    the Shaders page can count its shader files against a full set
#   cache    its own folder inside the shader cache folder, so two builds never mix their files
#   data     the folder in %LOCALAPPDATA% where it keeps saves when there's no data folder next to it
#   saves    for builds with their own launcher: where the saves are in their folder, if they say so
$vodkaShaders = , @('prepare-shaders', '{game}', '--console', '{console}', '--prepare-mode', 'full')
$Builds = @(
    @{ id = 'vodka-continued'; name = 'Vodka Continued'; exe = 'vodka-continued.exe'; prefix = 'LARP'; prepare = $vodkaShaders; loads = 'native', 'hook', 'vise'; beside = '*'; title = $true; data = 'larp' }
    @{ id = 'limberdev'; name = 'LimberDev'; exe = 'LimberDev.exe'; prefix = 'LARP'; prepare = $vodkaShaders; loads = 'native', 'hook', 'vise'; beside = '*'; title = $true; cache = 'limberdev'; data = 'larp' }
    @{ id = 'mandy'; name = 'Mandy'; exe = 'bin\leonida.exe', 'leonida.exe'; prefix = 'LEONIDA'; same = 'HOST_RAM_FLOOR_MB', 'NO_MODS'; prepare = , @('first-start', '{exe}'); loads = 'native', 'hook'; beside = 'winmm.dll'; title = $true; cache = 'mandy'; data = 'leonida'
        shaderNote = 'Mandy says this took 22 to 92 minutes on its own test PCs. If you skip it, Mandy does it by itself before the game starts.' }
    @{ id = 'clancy'; name = 'Clancy'; exe = 'bin\clancy.exe'; prefix = 'CLANCY'; same = 'HOST_RAM_FLOOR_MB', 'NO_MODS'; loads = 'native'; title = $true; cache = 'clancy'; data = 'clancy'
        note = 'This starts Clancy''s Normal engine. Its Native engine only starts from Clancy''s own launcher.' }
    @{ id = 'palmline'; name = 'Palmline'; exe = 'bin\palmline.exe', 'palmline.exe'; prefix = 'PALMLINE'; same = 'NO_MODS'; rates = 30, 60, 120; prepare = @('shaders', '{game}'), @('warm'); loads = 'native', 'hook'; beside = 'winmm.dll'; cache = 'palmline'; data = 'palmline'
        shaderNote = 'Palmline does this in two steps, a few minutes each.' }
    @{ id = 'darner'; name = 'Darner'; exe = 'bin\darner.exe', 'darner.exe'; prefix = 'DARNER'; same = 'HOST_RAM_FLOOR_MB', 'NO_MODS'; loads = 'native', 'hook'; beside = 'winmm.dll'; title = $true; cache = 'darner'; data = 'darner' }

    @{ id = 'wingvin'; name = 'WingVIn'; exe = 'WingVIn.exe'; own = $true; loads = 'dll'; saves = 'saves'; note = 'It needs an AMD card, RX 6000 or newer.' }
    @{ id = 'coroq'; name = 'Coroq'; exe = 'Coroq.exe'; own = $true }
    @{ id = 'victory-bogdy'; name = 'Victory Bogdy'; exe = 'VIctory-Bogdy-Launcher.exe'; own = $true }
    @{ id = 'leila'; name = 'Leila'; exe = 'leila.exe'; own = $true }
    @{ id = 'suspect'; name = 'Suspect'; exe = 'Suspect-Launcher.exe'; own = $true }
    @{ id = 'yotikz'; name = 'Yotikz'; exe = 'Yotikz.exe'; own = $true }
    @{ id = 'polka'; name = 'Polka'; exe = 'Polka.exe'; own = $true }
    @{ id = 'vdl-fsr'; name = 'VDL-FSR'; exe = 'vdl-fsr-launcher.exe'; own = $true }
    @{ id = 'larp-more-better'; name = 'Larp More Better'; exe = 'larp-launcher.exe'; own = $true }
    @{ id = 'kestrel-next'; name = 'Kestrel Next'; exe = 'start-kestrel-next.cmd'; own = $true }
    @{ id = 'vividia'; name = 'VIvidia'; exe = 'VIvidia-Launcher.exe', 'VIvidia-Launcher.cmd'; own = $true }
    @{ id = 'revive'; name = 'ReVIve'; exe = 'revive.exe'; own = $true }
    @{ id = 'vilocity'; name = 'Vilocity'; exe = 'Vilocity Launcher.exe'; own = $true }
    @{ id = 'merlin'; name = 'Merlin'; exe = 'launch.exe'; look = 'runner\bin\merlin.exe'; own = $true; note = 'Run its GameSetup.exe once first.' }
    @{ id = 'vcrr'; name = 'VCRR'; exe = 'series-s.cmd'; look = 'bin\vcrr.exe'; own = $true; note = 'This opens its series-s.cmd. For Series X, start its series-x.cmd yourself.' }

    # Last, because the others are often unpacked over an old VODKA folder. vodka-biscuit uses the same name and the same commands.
    @{ id = 'vodka'; name = 'VODKA'; exe = 'vodka.exe'; prefix = 'LARP'; prepare = $vodkaShaders; loads = 'native', 'hook', 'vise'; beside = '*'; title = $true; count = $true }
) | ForEach-Object {
    $b = @{ look = ''; own = $false; prefix = ''; same = @(); rates = @(); prepare = @(); loads = @(); beside = @(); title = $false; count = $false; cache = ''; data = ''; saves = ''; note = ''; shaderNote = '' }
    foreach ($k in $_.Keys) { $b[$k] = $_[$k] }; [pscustomobject]$b
}
$NoBuild = 'There''s no vodka.exe in the Build folder, or any other build this launcher knows. Pick the right folder in Settings.'
# The programs that make a folder a build, so one of those never gets taken for a mod.
$BuildExes = @($Builds | ForEach-Object { if ($_.look) { $_.look } else { $_.exe } } | ForEach-Object { [IO.Path]::GetFileName($_) })

# The build in a folder, with Home (its folder) and Path (its program). Nothing when it isn't one we know.
function Get-Build([string]$dir) {
    try { $homes = @([IO.Path]::GetFullPath($dir.Trim()).TrimEnd('\')) } catch { return }   # an empty box, or a name Windows can't have
    if ([IO.Path]::GetFileName($homes[0]) -eq 'bin') { $homes = @([IO.Path]::GetDirectoryName($homes[0])) + $homes }   # some keep their program in bin, and everything else in the folder above
    foreach ($at in $homes) {
        foreach ($b in $Builds) {
            if ($b.look -and -not [IO.File]::Exists("$at\$($b.look)")) { continue }
            foreach ($x in $b.exe) { if ([IO.File]::Exists("$at\$x")) { $b = $b.PSObject.Copy(); $b | Add-Member Home $at; $b | Add-Member Path "$at\$x"; if ($x -like 'bin\*') { $b.beside = @() }; return $b } }
        }
    }
}
# VODKA always uses the data folder next to it, like before. The others keep the one they already have, so nobody's saves seem gone.
function Get-BuildData($b) {
    $here = "$($b.Home)\data"; if (-not $b.data -or [IO.Directory]::Exists($here)) { return $here }
    $theirs = [IO.Path]::Combine($env:LOCALAPPDATA, $b.data, 'data'); if ([IO.Directory]::Exists($theirs)) { $theirs } else { $here }
}
function Get-BuildCache($b, [string]$cache) { $c = $cache.Trim(); if ($c -and $b.cache) { [IO.Path]::Combine($c, $b.cache) } else { $c } }

# What the Switches line means for this build. A VODKA switch only goes along if the build has the same one.
function Get-BuildSwitches($b, [string]$text) {
    $r = [pscustomobject]@{ Set = [ordered]@{}; Skipped = @() }
    foreach ($pair in ($text -split ';' | Where-Object { $_.Trim() -ne '' })) {
        $i = $pair.IndexOf('=')
        # A blank name (like " =X") is skipped instead of stopping the launch.
        $k = if ($i -gt 0) { $pair.Substring(0, $i).Trim() } else { '' }; if (-not $k) { continue }
        if ($k -like 'LARP_*' -and $b.prefix -ne 'LARP') { if ($k.Substring(5) -in $b.same) { $k = "$($b.prefix)_$($k.Substring(5))" } else { $r.Skipped += $k; continue } }
        $r.Set[$k] = $pair.Substring($i + 1).Trim()
    }
    $r
}
# What the Settings page says about the build, and which settings it doesn't use.
function Get-BuildNote($b, [string]$switches, [string]$rate) {
    if (-not $b) { return $NoBuild }
    $t = @("This is $($b.name).")
    if ($b.own) { $t += "It has its own launcher, so Play opens that one, and you set it up and start the game in there. These settings don't apply to it: game folder, console, resolution, frame cap, switches and shader cache folder." }
    else {
        if ($b.rates.Count -and $rate -and $rate -notin $b.rates) { $t += "It has no frame cap of $rate, so it uses its own. It takes $(@($b.rates | Select-Object -SkipLast 1) -join ', ') or $($b.rates[-1])." }
        $gone = @((Get-BuildSwitches $b $switches).Skipped); if ($gone.Count) { $t += "It doesn't get $($gone -join ', '), because $(if ($gone.Count -eq 1) { 'that''s a VODKA switch' } else { 'those are VODKA switches' })." }
    }
    (@($t) + $b.note | Where-Object { $_ }) -join ' '
}
# Turns a line of the table into a command line. Paths get quotes, and a backslash at the end can't swallow the last one.
function Format-BuildArgs([string[]]$with, [string]$game, [string]$console) {
    $quote = { param($p) '"' + ($p -replace '(\\+)$', '$1$1') + '"' }; $game = $game.Trim()
    @(foreach ($a in $with) { switch ($a) { '{game}' { & $quote $game } '{exe}' { & $quote ([IO.Path]::Combine($game, 'game_scarlett_master.exe')) } '{console}' { $console } default { $a } } }) -join ' '
}

# ---------- what can go on the Mods page ----------
function Test-Loads($b, [string]$kind, [string]$rel) {
    if (-not $b) { return $true }
    switch ($kind) {
        'native' { return 'native' -in $b.loads -or ('dll' -in $b.loads -and $rel -like '*.dll') }
        'lua' { return 'hook' -in $b.loads }
        'proxy' { return '*' -in $b.beside -or $rel -in $b.beside }
        default { return 'vise' -in $b.loads }
    }
}

# ---------- starting and stopping ----------
# Some builds start themselves again, or start the game as a second program. A Windows job holds on to all of them, so
# the launcher knows when the last one has closed, and stopping never touches a program somebody else started.
$script:job = [IntPtr]::Zero; $script:proc = $null; $script:canJob = $null
function Test-Job {
    if ($null -eq $script:canJob) {
        try {
            if (-not ('BuildRuns' -as [type])) { Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.ComponentModel; using System.Diagnostics; using System.IO; using System.Runtime.InteropServices; using System.Text; using Microsoft.Win32.SafeHandles;
public static class BuildRuns {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Info { public int cb; public string r1, desk, title; public int x, y, w, h, cw, ch, fill, flags; public short show, r2; public IntPtr r3, i, o, e; }
    [StructLayout(LayoutKind.Sequential)] struct Made { public IntPtr proc, thread; public int pid, tid; }
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcessW(string app, StringBuilder line, IntPtr a, IntPtr b, bool inherit, uint flags, IntPtr env, string dir, ref Info i, out Made m);
    [DllImport("kernel32", SetLastError = true)] static extern IntPtr CreateJobObjectW(IntPtr a, IntPtr name);
    [DllImport("kernel32", SetLastError = true)] static extern bool SetInformationJobObject(IntPtr job, int kind, byte[] info, int size);
    [DllImport("kernel32", SetLastError = true)] static extern bool QueryInformationJobObject(IntPtr job, int kind, IntPtr info, int size, IntPtr got);
    [DllImport("kernel32", SetLastError = true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr proc);
    [DllImport("kernel32")] static extern bool TerminateJobObject(IntPtr job, uint code);
    [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr proc, uint code);
    [DllImport("kernel32")] static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32")] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr proc, uint flags, StringBuilder name, ref int size);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern int GetFinalPathNameByHandleW(SafeFileHandle file, StringBuilder name, int size, uint flags);
    public static IntPtr NewJob() {
        IntPtr job = CreateJobObjectW(IntPtr.Zero, IntPtr.Zero); if (job == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
        byte[] limits = new byte[IntPtr.Size == 8 ? 64 : 48]; limits[17] = 8; SetInformationJobObject(job, 2, limits, limits.Length);   // a program that wants out, like an updater, may leave
        return job;
    }
    // It starts frozen, goes into the job, and only then runs. That way nothing it starts can slip past.
    // With a log, everything it prints goes into that file instead of its text window. A file never makes the game wait.
    public static Process Start(IntPtr job, string file, string line, string dir, bool small, string log, string head) {
        Info i = new Info(); i.cb = Marshal.SizeOf(typeof(Info)); i.flags = 1; i.show = (short)(small ? 2 : 1); Made m; FileStream f = null;
        if (!string.IsNullOrEmpty(log)) try { f = new FileStream(log, FileMode.Create, FileAccess.Write, FileShare.ReadWrite | FileShare.Delete | FileShare.Inheritable); byte[] top = Encoding.UTF8.GetBytes(head); f.Write(top, 0, top.Length); f.Flush(); i.flags |= 0x100; i.o = i.e = f.SafeFileHandle.DangerousGetHandle(); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        try { if (!CreateProcessW(file, new StringBuilder(line), IntPtr.Zero, IntPtr.Zero, f != null, 0x14, IntPtr.Zero, dir, ref i, out m)) throw new Win32Exception(Marshal.GetLastWin32Error()); }
        finally { if (f != null) f.Dispose(); }
        try {
            if (!AssignProcessToJobObject(job, m.proc)) { int why = Marshal.GetLastWin32Error(); TerminateProcess(m.proc, 1); throw new Win32Exception(why); }
            Process p = Process.GetProcessById(m.pid); IntPtr keep = p.Handle; ResumeThread(m.thread); return p;   // the open handle keeps the exit code readable after it closes
        } finally { CloseHandle(m.thread); CloseHandle(m.proc); }
    }
    public static int[] Alive(IntPtr job) {
        int most = 1024, size = 8 + most * IntPtr.Size; IntPtr b = Marshal.AllocHGlobal(size);
        try {
            if (!QueryInformationJobObject(job, 3, b, size, IntPtr.Zero)) return new int[0];
            int[] ids = new int[Marshal.ReadInt32(b, 4)]; for (int n = 0; n < ids.Length; n++) ids[n] = (int)Marshal.ReadIntPtr(b, 8 + n * IntPtr.Size); return ids;
        } finally { Marshal.FreeHGlobal(b); }
    }
    public static void Stop(IntPtr job) { TerminateJobObject(job, 1); }
    public static void Close(IntPtr job) { CloseHandle(job); }
    static string Real(string file) {
        try { using (FileStream f = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) { StringBuilder s = new StringBuilder(2048); if (GetFinalPathNameByHandleW(f.SafeFileHandle, s, 2048, 0) > 0) return s.ToString().Replace(@"\\?\UNC\", @"\\").Replace(@"\\?\", ""); } } catch (IOException) { } catch (UnauthorizedAccessException) { }
        return file;
    }
    // Programs that are open right now: this one, or everything in the folder "home" when that's given.
    public static int[] Open(string file, string home) {
        List<int> ids = new List<int>(); string real = Real(file); string below = home == null ? null : home + "\\";
        string realBelow = home != null && real.EndsWith(file.Substring(home.Length), StringComparison.OrdinalIgnoreCase) ? real.Substring(0, real.Length - (file.Length - home.Length)) + "\\" : below;
        foreach (Process p in Process.GetProcesses()) {
            using (p) {
                IntPtr h = OpenProcess(0x1000, false, p.Id); if (h == IntPtr.Zero) continue;
                try {
                    StringBuilder s = new StringBuilder(2048); int size = 2048; if (!QueryFullProcessImageNameW(h, 0, s, ref size)) continue; string at = s.ToString();
                    if (home == null ? at.Equals(file, StringComparison.OrdinalIgnoreCase) || at.Equals(real, StringComparison.OrdinalIgnoreCase) : at.StartsWith(below, StringComparison.OrdinalIgnoreCase) || at.StartsWith(realBelow, StringComparison.OrdinalIgnoreCase)) ids.Add(p.Id);
                } finally { CloseHandle(h); }
            }
        }
        return ids.ToArray();
    }
}
'@ }
            $script:canJob = $true
        } catch { $script:canJob = $false }   # without it the launcher still starts games, it just can't follow a second program
    }
    $script:canJob
}
function Clear-Started { if ($script:job -ne [IntPtr]::Zero) { [BuildRuns]::Close($script:job) }; $script:job = [IntPtr]::Zero; $script:proc = $null }
function Start-Program($b, [string]$with, [bool]$small, [string]$log, [string]$head) {
    Clear-Started; $file = $b.Path; $line = "`"$file`" $with".Trim()
    if ($file -like '*.cmd') { $line = "`"$env:ComSpec`" /d /s /c `"`"$file`"`""; $file = $env:ComSpec }
    if (Test-Job) {
        $j = [BuildRuns]::NewJob()
        try { $script:proc = [BuildRuns]::Start($j, $file, $line, $b.Home, $small, $log, $head); $script:job = $j; return }
        catch {
            [BuildRuns]::Close($j); $why = $_.Exception.GetBaseException()
            if ($why.NativeErrorCode -eq 740) { throw "$($b.name) wants administrator rights, and this launcher doesn't hand those out. Open it from its own folder." }
        }
    }
    $p = @{ FilePath = $b.Path; WorkingDirectory = $b.Home; PassThru = $true; WindowStyle = $(if ($small) { 'Minimized' } else { 'Normal' }) }; if ($with) { $p.ArgumentList = $with }
    $script:proc = Start-Process @p; $script:proc.Handle | Out-Null
}
# Only what this launcher started.
function Get-Started {
    if ($script:job -ne [IntPtr]::Zero) { foreach ($id in [BuildRuns]::Alive($script:job)) { Get-Process -Id $id -ErrorAction SilentlyContinue | Where-Object ProcessName -ne 'conhost' } }
    elseif ($script:proc -and -not $script:proc.HasExited) { $script:proc.Refresh(); $script:proc }
}
function Stop-Started { if ($script:job -ne [IntPtr]::Zero) { [BuildRuns]::Stop($script:job) } elseif ($script:proc -and -not $script:proc.HasExited) { $script:proc | Stop-Process -Force -ErrorAction SilentlyContinue } }
# The same build, open from before or opened by somebody else. Told apart by its folder, so another copy somewhere else doesn't count.
function Get-Open($b) {
    if (Test-Job) { foreach ($id in [BuildRuns]::Open($b.Path, $(if ($b.own) { $b.Home } else { [NullString]::Value }))) { Get-Process -Id $id -ErrorAction SilentlyContinue } }
    else { Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($b.Path)) -ErrorAction SilentlyContinue }
}
