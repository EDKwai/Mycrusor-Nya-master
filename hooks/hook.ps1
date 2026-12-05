param(
    [Parameter(Position = 0)]
    [string]$Mode = "before-submit"
)

# ASCII-only. The Chinese rule text lives in prompt.txt (UTF-8).
$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$utf8 = New-Object System.Text.UTF8Encoding $false

function Emit-Raw([string]$json) {
    $bytes = $utf8.GetBytes($json)
    $stdout = [Console]::OpenStandardOutput()
    $stdout.Write($bytes, 0, $bytes.Length)
    $stdout.Flush()
}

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

try {
    $stdin = [Console]::OpenStandardInput()
    $reader = New-Object System.IO.StreamReader($stdin, $utf8, $false, 1024, $true)
    $task = $reader.ReadToEndAsync()
    [void]$task.Wait(800)
} catch {
}

$text = ""
try {
    $promptPath = Join-Path $PSScriptRoot "prompt.txt"
    $bytes = [System.IO.File]::ReadAllBytes($promptPath)
    $offset = 0
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $offset = 3
    }
    $text = $utf8.GetString($bytes, $offset, $bytes.Length - $offset).Trim()
} catch {
    $text = ""
}

try {
    $encoded = ConvertTo-JsonString $text
    if ($Mode -eq "session-start") {
        Emit-Raw ('{"additional_context":' + $encoded + '}')
    } elseif ($Mode -eq "before-submit") {
        Emit-Raw ('{"continue":true,"additional_context":' + $encoded + '}')
    } else {
        Emit-Raw "{}"
    }
} catch {
    try { Emit-Raw "{}" } catch { }
}

exit 0
