# F-16 MFD Colours - tiny local server.
# Serves index.html and reads/writes ONLY the COLR block of F-16C .dtc files.
param(
    [int]$Port = 47816,
    [string]$DtcDir = '',      # test override: look for .dtc files here instead of Saved Games
    [switch]$NoBrowser
)
$ErrorActionPreference = 'Stop'
$appDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$homeDir = Split-Path -Parent $appDir
$backupDir = Join-Path $homeDir 'backups'
$url = "http://localhost:$Port/"
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Open-Ui {
    if ($NoBrowser) { return }
    $browsers = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
    )
    foreach ($b in $browsers) {
        if (Test-Path $b) { Start-Process $b -ArgumentList "--app=$url", '--window-size=1500,980'; return }
    }
    Start-Process $url
}

function Get-DtcFolders {
    if ($DtcDir) { return @($DtcDir) }
    $saved = $null
    try { $saved = (New-Object -ComObject Shell.Application).NameSpace('shell:SavedGames').Self.Path } catch {}
    if (-not $saved) { $saved = Join-Path $env:USERPROFILE 'Saved Games' }
    $out = @()
    Get-ChildItem $saved -Directory -Filter 'DCS*' -ErrorAction SilentlyContinue | ForEach-Object {
        $d = Join-Path $_.FullName 'DTC'
        if (Test-Path $d) { $out += $d }
    }
    return $out
}

# Returns @{Start; Length} of the text between the braces of "COLR": { ... }, or $null.
function Get-ColrSpan([string]$text) {
    $i = $text.IndexOf('"COLR"')
    if ($i -lt 0) { return $null }
    $s = $text.IndexOf('{', $i)
    if ($s -lt 0) { return $null }
    $e = $text.IndexOf('}', $s)
    if ($e -lt 0) { return $null }
    return @{ Start = $s + 1; Length = $e - $s - 1 }
}

function Get-DtcFiles {
    $list = @()
    foreach ($folder in (Get-DtcFolders)) {
        Get-ChildItem $folder -Filter '*.dtc' -File -ErrorAction SilentlyContinue | ForEach-Object {
            $t = [IO.File]::ReadAllText($_.FullName, $utf8)
            if ($t -match '"type"\s*:\s*"F-16C_50"' -and (Get-ColrSpan $t)) {
                $list += [pscustomobject]@{
                    id = $_.FullName; name = $_.Name; folder = $folder
                    modified = $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
                }
            }
        }
    }
    return $list
}

function Resolve-DtcId([string]$id) {
    foreach ($f in (Get-DtcFiles)) { if ($f.id -eq $id) { return $f.id } }
    throw "That cartridge file is not in the DTC folder any more."
}

function Read-Colr([string]$path) {
    $t = [IO.File]::ReadAllText($path, $utf8)
    $span = Get-ColrSpan $t
    $block = $t.Substring($span.Start, $span.Length)
    $colr = [ordered]@{}
    foreach ($m in [regex]::Matches($block, '"(\w+)"\s*:\s*(\d+)')) {
        $colr[$m.Groups[1].Value] = [int]$m.Groups[2].Value
    }
    return $colr
}

function Save-Colr([string]$path, $newValues) {
    $t = [IO.File]::ReadAllText($path, $utf8)
    $span = Get-ColrSpan $t
    $block = $t.Substring($span.Start, $span.Length)
    $changed = 0
    foreach ($p in $newValues.PSObject.Properties) {
        $key = $p.Name
        if ($key -notmatch '^\w+$') { continue }
        $val = [int]$p.Value
        if ($val -lt 1 -or $val -gt 8) { throw "Colour number out of range for $key." }
        $rx = New-Object regex ('("' + $key + '"\s*:\s*)(\d+)')
        $m = $rx.Match($block)
        if (-not $m.Success) { continue }          # key not in this cartridge: leave the file alone
        if ([int]$m.Groups[2].Value -ne $val) {
            $block = $block.Substring(0, $m.Groups[2].Index) + $val + $block.Substring($m.Groups[2].Index + $m.Groups[2].Length)
            $changed++
        }
    }
    if ($changed -eq 0) { return @{ changed = 0; backup = '' } }

    if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }
    $base = [IO.Path]::GetFileNameWithoutExtension($path)
    $backup = Join-Path $backupDir ("{0}.{1}.dtc" -f $base, (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Copy-Item -LiteralPath $path -Destination $backup
    Get-ChildItem $backupDir -Filter "$base.*.dtc" | Sort-Object LastWriteTime -Descending |
        Select-Object -Skip 20 | Remove-Item -Confirm:$false

    $out = $t.Substring(0, $span.Start) + $block + $t.Substring($span.Start + $span.Length)
    [IO.File]::WriteAllText($path, $out, $utf8)
    return @{ changed = $changed; backup = $backup }
}

# Copies the cartridge to a new file in the same folder and puts the colours in the copy.
function Save-ColrAs([string]$path, [string]$newName, $newValues) {
    $name = ("$newName").Trim() -replace '(?i)\.dtc$', ''
    if (-not $name) { throw 'Give the new file a name.' }
    if ($name.Length -gt 80 -or $name -match '[\\/:*?"<>|]' -or $name -match '^\.+$') { throw 'That name has characters Windows does not allow in a file name.' }
    $dest = Join-Path (Split-Path -Parent $path) ($name + '.dtc')
    if (Test-Path -LiteralPath $dest) { throw "A cartridge called $name.dtc already exists. Pick another name." }

    $t = [IO.File]::ReadAllText($path, $utf8)
    $span = Get-ColrSpan $t
    $block = $t.Substring($span.Start, $span.Length)
    foreach ($p in $newValues.PSObject.Properties) {
        if ($p.Name -notmatch '^\w+$') { continue }
        $val = [int]$p.Value
        if ($val -lt 1 -or $val -gt 8) { throw "Colour number out of range for $($p.Name)." }
        $m = (New-Object regex ('("' + $p.Name + '"\s*:\s*)(\d+)')).Match($block)
        if ($m.Success) {
            $block = $block.Substring(0, $m.Groups[2].Index) + $val + $block.Substring($m.Groups[2].Index + $m.Groups[2].Length)
        }
    }
    [IO.File]::WriteAllText($dest, ($t.Substring(0, $span.Start) + $block + $t.Substring($span.Start + $span.Length)), $utf8)
    return $dest
}

function Send-Response($ctx, [int]$code, [string]$type, [string]$body) {
    $bytes = $utf8.GetBytes($body)
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = $type
    $ctx.Response.Headers['Cache-Control'] = 'no-store'
    $ctx.Response.ContentLength64 = $bytes.Length
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $ctx.Response.Close()
}
function Send-Json($ctx, $obj, [int]$code = 200) {
    Send-Response $ctx $code 'application/json; charset=utf-8' ($obj | ConvertTo-Json -Depth 5 -Compress)
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($url)
try { $listener.Start() } catch { Open-Ui; exit 0 }   # already running: just show the window
Open-Ui

$lastSeen = Get-Date
$idleLimit = 180   # seconds without any request from the page -> window was closed -> stop
try {
    while ($true) {
        $ar = $listener.BeginGetContext($null, $null)
        while (-not $ar.AsyncWaitHandle.WaitOne(1000)) {
            if (((Get-Date) - $lastSeen).TotalSeconds -gt $idleLimit) { throw 'idle' }
        }
        $ctx = $listener.EndGetContext($ar)
        $lastSeen = Get-Date
        $req = $ctx.Request
        try {
            $path = $req.Url.AbsolutePath
            $origin = $req.Headers['Origin']
            if ($origin -and $origin -ne "http://localhost:$Port") { Send-Json $ctx @{ error = 'forbidden' } 403; continue }

            if ($req.HttpMethod -eq 'GET' -and ($path -eq '/' -or $path -eq '/index.html')) {
                Send-Response $ctx 200 'text/html; charset=utf-8' ([IO.File]::ReadAllText((Join-Path $appDir 'index.html'), $utf8))
            }
            elseif ($req.HttpMethod -eq 'GET' -and $path -eq '/api/ping') {
                Send-Json $ctx @{ ok = $true }
            }
            elseif ($req.HttpMethod -eq 'GET' -and $path -eq '/api/files') {
                Send-Json $ctx @{ files = @(Get-DtcFiles); folders = @(Get-DtcFolders) }
            }
            elseif ($req.HttpMethod -eq 'GET' -and $path -eq '/api/load') {
                $id = Resolve-DtcId $req.QueryString['id']
                Send-Json $ctx @{ colr = (Read-Colr $id) }
            }
            elseif ($req.HttpMethod -eq 'POST' -and $path -eq '/api/save') {
                if ($req.Headers['X-MFD-Colours'] -ne '1') { Send-Json $ctx @{ error = 'forbidden' } 403; continue }
                $body = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd() | ConvertFrom-Json
                $id = Resolve-DtcId $body.id
                $r = Save-Colr $id $body.colr
                Send-Json $ctx @{ ok = $true; changed = $r.changed; backup = $r.backup; colr = (Read-Colr $id) }
            }
            elseif ($req.HttpMethod -eq 'POST' -and $path -eq '/api/saveas') {
                if ($req.Headers['X-MFD-Colours'] -ne '1') { Send-Json $ctx @{ error = 'forbidden' } 403; continue }
                $body = (New-Object IO.StreamReader($req.InputStream, $utf8)).ReadToEnd() | ConvertFrom-Json
                $id = Resolve-DtcId $body.id
                $dest = Save-ColrAs $id $body.name $body.colr
                Send-Json $ctx @{ ok = $true; id = $dest; name = (Split-Path -Leaf $dest); files = @(Get-DtcFiles) }
            }
            else { Send-Json $ctx @{ error = 'not found' } 404 }
        }
        catch {
            try { Send-Json $ctx @{ error = $_.Exception.Message } 500 } catch {}
        }
    }
}
catch { }
finally { $listener.Stop(); $listener.Close() }
