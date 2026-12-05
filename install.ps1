param([switch]$SelfTest)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "hookjson.ps1")

if ($SelfTest) {
    Invoke-HookJsonSelfTest
    exit 0
}

$Src = $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $Src ".cursor-plugin\plugin.json"))) {
    Write-Host "找不到 .cursor-plugin/plugin.json，请在解压后的插件根目录运行" -ForegroundColor Red
    exit 1
}

$CursorHome = Join-Path $env:USERPROFILE ".cursor"
$Dest = Join-Path $CursorHome "plugins\local\cursor-neko-maid"
$UserRulesDir = Join-Path $CursorHome "rules"
$HooksPath = Join-Path $CursorHome "hooks.json"
if ($env:GROK_HOME) {
    $GrokHome = $env:GROK_HOME
} else {
    $GrokHome = Join-Path $env:USERPROFILE ".grok"
}
$GrokRulesDir = Join-Path $GrokHome "rules"

$ps = $null
if ($env:SystemRoot) {
    $ps = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
}
if (-not $ps -or -not (Test-Path -LiteralPath $ps)) {
    $ps = (Get-Process -Id $PID).Path
}
if (-not $ps -or -not (Test-Path -LiteralPath $ps)) {
    Write-Host "未找到 powershell.exe。这个安装脚本只支持 Windows。" -ForegroundColor Red
    exit 1
}

function Copy-PluginTree([string]$From, [string]$To) {
    if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $To | Out-Null
    $skip = @(".git", ".github")
    Get-ChildItem -Force -LiteralPath $From | Where-Object { $skip -notcontains $_.Name } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $To $_.Name) -Recurse -Force
    }
}

Copy-PluginTree $Src $Dest
Write-Host "插件 -> $Dest"

New-Item -ItemType Directory -Force -Path $UserRulesDir | Out-Null
Copy-Item -Force -LiteralPath (Join-Path $Src "rules\master-nya.mdc") -Destination (Join-Path $UserRulesDir "master-nya.mdc")
Write-Host ("桌面端规则 -> " + (Join-Path $UserRulesDir "master-nya.mdc"))

New-Item -ItemType Directory -Force -Path $GrokRulesDir | Out-Null
Copy-Item -Force -LiteralPath (Join-Path $Src "grok\master-nya.md") -Destination (Join-Path $GrokRulesDir "master-nya.md")
Write-Host ("终端 grok 规则 -> " + (Join-Path $GrokRulesDir "master-nya.md"))

$hookPs1 = Join-Path $Dest "hooks\hook.ps1"
$backup = Join-Path $CursorHome ("backups\cursor-neko-maid-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Force -Path $backup | Out-Null
if (Test-Path -LiteralPath $HooksPath) {
    Copy-Item -LiteralPath $HooksPath -Destination (Join-Path $backup "hooks.json") -Force
}

function New-HookCommand([string]$Mode) {
    return '"' + $ps + '" -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $hookPs1 + '" ' + $Mode
}

$doc = $null
try {
    $doc = Read-HooksDocument $HooksPath
} catch {
    Write-Host "现有 hooks.json 无法解析，已保留备份，并重新写入猫娘条目" -ForegroundColor Yellow
    $doc = [ordered]@{ version = 1; hooks = [ordered]@{} }
}

Set-NekoHookCommand $doc "sessionStart" (New-HookCommand "session-start")
Set-NekoHookCommand $doc "beforeSubmitPrompt" (New-HookCommand "before-submit")
Write-HooksDocument $doc $HooksPath

Write-Host "已挂全局 hook -> $HooksPath"
Write-Host "备份 -> $backup"
Write-Host ""
Write-Host "1) 完全退出并重新打开 Grok Build（托盘里的窗口也关掉。进程名可能仍是 Cursor.exe）"
Write-Host "2) 新开一条对话（已经开着的旧聊天不会补加载）"
Write-Host "3) 若使用终端 grok：退出当前会话再进一次"
Write-Host "4) 云端对话要另外把 USER_RULES.txt 贴进侧边栏 Customize → Rules"
