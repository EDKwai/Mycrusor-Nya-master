$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hookjson.ps1")

$CursorHome = Join-Path $env:USERPROFILE ".cursor"
$Dest = Join-Path $CursorHome "plugins\local\cursor-neko-maid"
$Rule = Join-Path $CursorHome "rules\master-nya.mdc"
$HooksPath = Join-Path $CursorHome "hooks.json"
if ($env:GROK_HOME) {
    $GrokHome = $env:GROK_HOME
} else {
    $GrokHome = Join-Path $env:USERPROFILE ".grok"
}
$GrokRule = Join-Path $GrokHome "rules\master-nya.md"

if (Test-Path -LiteralPath $Dest) {
    Remove-Item -LiteralPath $Dest -Recurse -Force
    Write-Host "已删除 $Dest"
} else {
    Write-Host "未找到插件目录: $Dest"
}

if (Test-Path -LiteralPath $Rule) {
    Remove-Item -LiteralPath $Rule -Force
    Write-Host "已删除 $Rule"
}

if (Test-Path -LiteralPath $GrokRule) {
    Remove-Item -LiteralPath $GrokRule -Force
    Write-Host "已删除 $GrokRule"
}

if (Test-Path -LiteralPath $HooksPath) {
    try {
        $doc = Read-HooksDocument $HooksPath
        Remove-NekoHooks $doc
        Write-HooksDocument $doc $HooksPath
        Write-Host "已从 hooks.json 移除猫娘条目"
    } catch {
        Write-Host "hooks.json 无法解析，未改动。请手动删掉含 cursor-neko-maid 的条目" -ForegroundColor Yellow
    }
}

Write-Host "请重新打开 Grok Build。终端 grok 退出当前会话再进一次"
