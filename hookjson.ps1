# ASCII-only so Windows PowerShell 5.1 does not misread this file under a non-UTF-8 code page.
# Keeps one-element hook arrays as JSON arrays. ConvertTo-Json on Windows PowerShell 5.1 unwraps them.

function ConvertTo-JsonString([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    foreach ($ch in $s.ToCharArray()) {
        $code = [int]$ch
        if ($code -eq 8) { [void]$sb.Append('\b') }
        elseif ($code -eq 9) { [void]$sb.Append('\t') }
        elseif ($code -eq 10) { [void]$sb.Append('\n') }
        elseif ($code -eq 12) { [void]$sb.Append('\f') }
        elseif ($code -eq 13) { [void]$sb.Append('\r') }
        elseif ($code -eq 34) { [void]$sb.Append('\"') }
        elseif ($code -eq 92) { [void]$sb.Append('\\') }
        elseif ($code -lt 32) { [void]$sb.Append(('\u{0:x4}' -f $code)) }
        else { [void]$sb.Append($ch) }
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function ConvertTo-JsonLiteral {
    param($Value, [int]$Indent = 0)
    $pad = "  " * $Indent
    $inner = "  " * ($Indent + 1)

    if ($null -eq $Value) { return "null" }
    if ($Value -is [string]) { return (ConvertTo-JsonString $Value) }
    if ($Value -is [bool]) {
        if ($Value) { return "true" } else { return "false" }
    }
    if ($Value -is [ValueType]) {
        return [System.Convert]::ToString($Value, [System.Globalization.CultureInfo]::InvariantCulture)
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $lines = New-Object System.Collections.Generic.List[string]
        foreach ($key in @($Value.Keys)) {
            $rendered = ConvertTo-JsonLiteral -Value $Value[$key] -Indent ($Indent + 1)
            $lines.Add($inner + (ConvertTo-JsonString ([string]$key)) + ": " + $rendered)
        }
        if ($lines.Count -eq 0) { return "{}" }
        return "{`n" + ($lines -join ",`n") + "`n" + $pad + "}"
    }
    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $dict = [ordered]@{}
        foreach ($p in $Value.PSObject.Properties) { $dict[$p.Name] = $p.Value }
        return (ConvertTo-JsonLiteral -Value $dict -Indent $Indent)
    }
    if ($Value -is [System.Collections.IEnumerable]) {
        $lines = New-Object System.Collections.Generic.List[string]
        foreach ($item in $Value) {
            $lines.Add($inner + (ConvertTo-JsonLiteral -Value $item -Indent ($Indent + 1)))
        }
        if ($lines.Count -eq 0) { return "[]" }
        return "[`n" + ($lines -join ",`n") + "`n" + $pad + "]"
    }
    return (ConvertTo-JsonString ([string]$Value))
}

function Get-PropertyValue($obj, [string]$Name) {
    if ($null -eq $obj) { return $null }
    $p = $obj.PSObject.Properties[$Name]
    if (-not $p) { return $null }
    return $p.Value
}

function Convert-HookEntry($h) {
    if ($null -eq $h) { return $null }
    $command = Get-PropertyValue $h "command"
    if ([string]::IsNullOrWhiteSpace([string]$command)) { return $null }
    $entry = [ordered]@{ command = [string]$command }
    foreach ($name in @("matcher", "timeout", "failClosed", "loop_limit")) {
        $value = Get-PropertyValue $h $name
        if ($null -ne $value) { $entry[$name] = $value }
    }
    return $entry
}

function Read-HooksDocument {
    param([string]$Path)
    $doc = [ordered]@{
        version = 1
        hooks = [ordered]@{}
    }
    if (-not (Test-Path -LiteralPath $Path)) { return $doc }
    $raw = [System.IO.File]::ReadAllText($Path)
    if ([string]::IsNullOrWhiteSpace($raw)) { return $doc }
    $obj = $raw | ConvertFrom-Json
    $version = Get-PropertyValue $obj "version"
    if ($null -ne $version) { $doc.version = $version }
    $hooks = Get-PropertyValue $obj "hooks"
    if ($null -eq $hooks) { return $doc }
    foreach ($p in @($hooks.PSObject.Properties)) {
        $entries = New-Object System.Collections.ArrayList
        foreach ($h in @($p.Value)) {
            $entry = Convert-HookEntry $h
            if ($null -ne $entry) { [void]$entries.Add($entry) }
        }
        $doc.hooks[$p.Name] = $entries
    }
    return $doc
}

function Write-HooksDocument {
    param($Doc, [string]$Path)
    $hooksOut = [ordered]@{}
    foreach ($name in @($Doc.hooks.Keys)) {
        $entries = @($Doc.hooks[$name])
        if ($entries.Count -eq 0) { continue }
        $list = New-Object System.Collections.ArrayList
        foreach ($entry in $entries) { [void]$list.Add($entry) }
        $hooksOut[$name] = $list
    }
    $root = [ordered]@{
        version = $Doc.version
        hooks = $hooksOut
    }
    $json = (ConvertTo-JsonLiteral $root) + "`n"
    $utf8 = New-Object System.Text.UTF8Encoding $false
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $json, $utf8)
}

function Set-NekoHookCommand {
    param($Doc, [string]$EventName, [string]$Command)
    $kept = New-Object System.Collections.ArrayList
    if ($Doc.hooks.Contains($EventName)) {
        foreach ($entry in @($Doc.hooks[$EventName])) {
            if ([string]$entry.command -match "cursor-neko-maid") { continue }
            [void]$kept.Add($entry)
        }
    }
    [void]$kept.Add([ordered]@{ command = $Command })
    $Doc.hooks[$EventName] = $kept
}

function Remove-NekoHooks {
    param($Doc)
    foreach ($name in @($Doc.hooks.Keys)) {
        $kept = New-Object System.Collections.ArrayList
        foreach ($entry in @($Doc.hooks[$name])) {
            if ([string]$entry.command -match "cursor-neko-maid") { continue }
            [void]$kept.Add($entry)
        }
        $Doc.hooks[$name] = $kept
    }
}

function Invoke-HookJsonSelfTest {
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) ("neko-hookjson-" + [guid]::NewGuid().ToString("n"))
    New-Item -ItemType Directory -Path $dir | Out-Null
    try {
        $path = Join-Path $dir "hooks.json"
        $existing = @"
{
  "version": 1,
  "hooks": {
    "sessionStart": [
      { "command": "C:\\keep\\me.exe" },
      { "command": "C:\\Users\\a\\.cursor\\plugins\\local\\cursor-neko-maid\\hooks\\hook.js session-start" }
    ],
    "beforeSubmitPrompt": { "command": "C:\\old\\cursor-neko-maid\\hook.js before-submit" },
    "stop": [ { "command": "C:\\keep\\stop.exe", "timeout": 5, "failClosed": false } ]
  }
}
"@
        $utf8 = New-Object System.Text.UTF8Encoding $false
        [System.IO.File]::WriteAllText($path, $existing, $utf8)
        $doc = Read-HooksDocument $path
        Set-NekoHookCommand $doc "sessionStart" 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -File "C:\Users\Zi Qiang\.cursor\plugins\local\cursor-neko-maid\hooks\hook.ps1" session-start'
        Set-NekoHookCommand $doc "beforeSubmitPrompt" 'powershell.exe -File "C:\neko\hook.ps1" before-submit'
        Write-HooksDocument $doc $path
        $text = [System.IO.File]::ReadAllText($path)
        if ($text -notmatch '"sessionStart": \[') { throw "sessionStart is not an array: $text" }
        if ($text -notmatch '"beforeSubmitPrompt": \[') { throw "beforeSubmitPrompt is not an array: $text" }
        if (-not $text.Contains('C:\\keep\\me.exe')) { throw "kept hook missing: $text" }
        if (-not $text.Contains('Zi Qiang')) { throw "space in path dropped: $text" }
        if (-not $text.Contains('\"')) { throw "quote was not escaped: $text" }
        if ($text.Contains('hook.js')) { throw "old hook.js entry remains: $text" }
        if ($text -notmatch '"stop": \[') { throw "stop collapsed: $text" }
        if ($text -notmatch '"timeout": 5') { throw "timeout dropped: $text" }
        if ($text -notmatch '"failClosed": false') { throw "failClosed dropped: $text" }
        Write-Output $text
    } finally {
        Remove-Item -Recurse -Force $dir
    }
}
