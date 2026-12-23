# The art vault. A finished launcher keeps its art, words, quotes and start button encrypted in assets.pack.
#   - The key is made from $Seal plus the launcher's own scripts, so with a changed script the art won't decrypt.
#   - The whole file is signed with the private update key. A pack that key didn't sign is turned down.
#   - The file stays open and locked while the launcher runs, so it can't be swapped halfway, and a picture is only
#     read and decrypted when it's shown.
# This stops edits, swaps and pulling the art out by hand. It can't stop screenshots, or a programmer who writes their own
# tool: the launcher has to be able to open its art, so everything needed for that is on the player's PC.
#
# assets.pack: "KSVAULT1", index length (4 bytes), index IV (16), index, files, signature (as long as the key).
# The index and every file are AES-256-CBC. The index holds each file's name, place, length and IV.
$VaultMark = 'KSVAULT1'

# One fingerprint for all the launcher's scripts. Line endings don't count, because Git and unzip tools change them.
function Get-CodePrint([string]$mainFile, [string]$appDir) {
    $sha = New-Object Security.Cryptography.SHA256Cng; $latin = [Text.Encoding]::GetEncoding(28591)
    try {
        $names = [string[]]@([IO.Directory]::GetFiles($appDir) | ForEach-Object { [IO.Path]::GetFileName($_).ToLowerInvariant() } | Where-Object { $_.EndsWith('.ps1') })
        [Array]::Sort($names, [StringComparer]::Ordinal); $all = New-Object Text.StringBuilder
        foreach ($p in @(, @('main', $mainFile)) + @($names | ForEach-Object { , @($_, (Join-Path $appDir $_)) })) {
            $words = $latin.GetString([IO.File]::ReadAllBytes($p[1])).Replace("`r", '')
            [void]$all.Append("$($p[0]):$([Convert]::ToBase64String($sha.ComputeHash($latin.GetBytes($words))))`n")
        }
        , $sha.ComputeHash($latin.GetBytes($all.ToString()))
    } finally { $sha.Dispose() }
}
function Get-VaultKey([string]$seal, [string]$mainFile, [string]$appDir) {
    $h = New-Object Security.Cryptography.HMACSHA256 (, [Convert]::FromBase64String($seal))
    try { , $h.ComputeHash([byte[]]([Text.Encoding]::ASCII.GetBytes($VaultMark) + (Get-CodePrint $mainFile $appDir))) } finally { $h.Dispose() }
}
function ConvertFrom-Vault([byte[]]$key, [byte[]]$iv, [byte[]]$data) {
    $aes = [Security.Cryptography.Aes]::Create()
    try { $aes.Key = $key; $aes.IV = $iv; $d = $aes.CreateDecryptor(); , $d.TransformFinalBlock($data, 0, $data.Length); $d.Dispose() } finally { $aes.Dispose() }
}
# Hashes the first $length bytes of an open file.
function Get-StreamHash($stream, [long]$length) {
    $sha = New-Object Security.Cryptography.SHA256Cng; $buffer = New-Object byte[] 4194304; $stream.Position = 0
    try {
        while ($length -gt 0) {
            $n = $stream.Read($buffer, 0, [int][Math]::Min($length, $buffer.Length)); if (-not $n) { throw 'The file ended early.' }
            [void]$sha.TransformBlock($buffer, 0, $n, $null, 0); $length -= $n
        }
        [void]$sha.TransformFinalBlock($buffer, 0, 0); , $sha.Hash
    } finally { $sha.Dispose() }
}
function Open-Vault([string]$file, [string]$seal, [string]$signer, [string]$mainFile, [string]$appDir) {
    $changed = 'Its art file has been changed. Unzip the launcher again.'
    $s = New-Object IO.FileStream $file, 'Open', 'Read', 'Read'
    try {
        $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
        try {
            $rsa.PersistKeyInCsp = $false; $rsa.FromXmlString($signer); $sigSize = [int]($rsa.KeySize / 8); $body = $s.Length - $sigSize
            if ($body -lt 44) { throw $changed }
            $hash = Get-StreamHash $s $body; $r = New-Object IO.BinaryReader $s; $sig = $r.ReadBytes($sigSize)
            if (-not $rsa.VerifyHash($hash, $sig, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) { throw $changed }
        } finally { $rsa.Dispose() }
        $s.Position = 0; if ([Text.Encoding]::ASCII.GetString($r.ReadBytes(8)) -ne $VaultMark) { throw $changed }
        $size = $r.ReadInt32(); $iv = $r.ReadBytes(16); if ($size -lt 16 -or $size -gt $body - 28) { throw $changed }
        $locked = $r.ReadBytes($size); $start = $s.Position; $key = Get-VaultKey $seal $mainFile $appDir
        try { $list = [Text.Encoding]::UTF8.GetString((ConvertFrom-Vault $key $iv $locked)) | ConvertFrom-Json; if (-not @($list.files).Count) { throw 'empty' } }
        catch { throw "One of the launcher's scripts has been changed, so its art won't open. Unzip the launcher again." }
        $index = New-Object 'Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
        foreach ($f in $list.files) { $index[$f.n] = @(($start + [long]$f.o), [int]$f.l, [Convert]::FromBase64String($f.v)) }
        @{ Stream = $s; Reader = $r; Key = $key; Index = $index }
    } catch { $s.Dispose(); throw }
}
function Read-Vault($vault, [string]$name) {
    $f = $null; if (-not $vault.Index.TryGetValue($name.Replace('\', '/'), [ref]$f)) { throw "$name is missing." }
    $vault.Stream.Position = $f[0]; New-Object IO.MemoryStream (, (ConvertFrom-Vault $vault.Key $f[2] $vault.Reader.ReadBytes($f[1])))
}
