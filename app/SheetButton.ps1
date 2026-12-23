# Plays a start button from picture sheets.
# button.json: hover and press each have file, cols, rows, from, to. speed is milliseconds per frame.
# loop = true repeats the press frames while the game loads.

function Get-SheetFrames([string]$path, [int]$cols, [int]$rows, [int]$from, [int]$to) {
    $rooted = $path -and [IO.Path]::IsPathRooted($path)
    if (-not $path -or ($rooted -and -not [IO.File]::Exists($path)) -or (-not $rooted -and -not (Test-Asset $path))) { throw "Can't find the picture sheet. $path" }
    if ($cols -lt 1 -or $rows -lt 1) { throw 'Columns and rows have to be 1 or more.' }
    if ($from -lt 1 -or $to -lt $from -or $to -gt $cols * $rows) { throw "Frames have to be between 1 and $($cols * $rows), with the first one before the last one." }
    $sheet = New-Object Windows.Media.Imaging.BitmapImage
    $sheet.BeginInit(); $sheet.CacheOption = 'OnLoad'; $sheet.StreamSource = $(if ($rooted) { New-Object IO.MemoryStream (, [IO.File]::ReadAllBytes($path)) } else { Open-Asset $path }); $sheet.EndInit(); $sheet.Freeze()
    $w = [int][Math]::Floor($sheet.PixelWidth / $cols); $h = [int][Math]::Floor($sheet.PixelHeight / $rows)
    if ($w -lt 1 -or $h -lt 1) { throw 'That is more columns or rows than the picture has pixels.' }
    foreach ($n in $from..$to) {
        $c = ($n - 1) % $cols; $r = [Math]::Floor(($n - 1) / $cols)
        # The grid may not divide evenly, so each frame starts at its own rounded spot.
        $x = [Math]::Min([int][Math]::Round($c * $sheet.PixelWidth / $cols), $sheet.PixelWidth - $w)
        $y = [Math]::Min([int][Math]::Round($r * $sheet.PixelHeight / $rows), $sheet.PixelHeight - $h)
        $f = New-Object Windows.Media.Imaging.CroppedBitmap $sheet, (New-Object Windows.Int32Rect $x, $y, $w, $h)
        $f.Freeze(); $f
    }
}

function New-SheetPlayer($image, $config, [string]$folder) {
    $sets = @{}
    foreach ($k in 'hover', 'press') {
        $s = $config.$k
        $path = if ([IO.Path]::IsPathRooted($s.file)) { $s.file } else { Join-Path $folder $s.file }
        $sets[$k] = @(Get-SheetFrames $path $s.cols $s.rows $s.from $s.to)
    }
    $p = @{ Image = $image; Hover = $sets.hover; Press = $sets.press; Loop = [bool]$config.loop; Busy = $false; Mode = 'out'; At = 0
        Speed = [Math]::Max(15, [int]$config.speed) }
    $image.Source = $p.Hover[0]
    $p
}

# One frame forward. Hover plays in, and plays backwards when the pointer leaves.
function Step-SheetPlayer($p) {
    switch ($p.Mode) {
        'in'    { if ($p.At -lt $p.Hover.Count - 1) { $p.At++ } }
        'out'   { if ($p.At -gt 0) { $p.At-- } }
        'press' { if ($p.At -lt $p.Press.Count - 1) { $p.At++ } elseif ($p.Loop -and $p.Busy) { $p.At = 0 } }
    }
    $f = if ($p.Mode -eq 'press') { $p.Press[$p.At] } else { $p.Hover[$p.At] }
    if (-not [object]::ReferenceEquals($p.Image.Source, $f)) { $p.Image.Source = $f }
}

function Set-SheetMode($p, [string]$mode) {
    if ($p.Mode -eq $mode) { return }
    if ($mode -eq 'press') { $p.At = 0 }
    elseif ($p.Mode -eq 'press') { $p.At = if ($mode -eq 'out') { 0 } else { $p.Hover.Count - 1 } }
    $p.Mode = $mode
}
