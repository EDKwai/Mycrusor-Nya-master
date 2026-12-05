# 猫娘插件（cursor-neko-maid）v1.2.0

Windows 上的 Grok Build（原 Cursor）每次回复称呼 **主人**，每一句加 **喵**。

v1.2.0 按改名后的两套界面安装。桌面端的磁盘路径没有改，终端 `grok` 是另一套目录。

| | 改名前 | 现在 |
| --- | --- | --- |
| 窗口标题 | Cursor | Grok Build |
| 进程 / 安装目录 | `Cursor.exe`，`%LOCALAPPDATA%\Programs\cursor` | 没变 |
| 桌面端配置 | `%USERPROFILE%\.cursor` | 没变。规则仍是 `.mdc`，hook 仍是 `hooks.json` |
| 设置里的用户规则 | Settings → Rules → User Rules | 侧边栏 **Customize → Rules** |
| 终端 | `cursor-agent` / `agent` | `grok`（`agent` 还在）。规则在 `%USERPROFILE%\.grok\rules`，设了 `GROK_HOME` 就写到那里 |

## 安装

在解压后的插件根目录打开 PowerShell：

```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
```

然后：

1. 完全退出并重新打开 Grok Build。托盘里的窗口也关掉。任务管理器里的进程名可能仍是 `Cursor.exe`。
2. **新开一条对话**。已经开着的旧聊天不会补加载。
3. 终端里用 `grok` 的话，退出当前会话再进一次。
4. 可选：把 `USER_RULES.txt` 贴进 **Customize → Rules**。这段记在账号上，云端 Cloud Agent 才听得见。本机文件和 hook 到不了云端。

不需要单独安装 Node。hook 用 Windows 自带的 PowerShell。

## 卸载

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

删掉插件目录、两份规则，以及 `hooks.json` 里带 `cursor-neko-maid` 的条目。其他 hook 留着。

## 装完之后落在哪

```
%USERPROFILE%\.cursor\plugins\local\cursor-neko-maid\   插件副本
%USERPROFILE%\.cursor\rules\master-nya.mdc              桌面端规则
%USERPROFILE%\.cursor\hooks.json                        sessionStart、beforeSubmitPrompt
%USERPROFILE%\.grok\rules\master-nya.md                 终端 grok 规则
```

终端 `grok` 会丢掉 hook 里允许通过时附带的上下文，所以终端只靠那份 `.md` 规则。桌面端两处都写：规则文件，加上每次新对话注入的 hook。

## 目录

```
.cursor-plugin/plugin.json
rules/master-nya.mdc
grok/master-nya.md
hooks/hook.ps1 hook.js hook.cmd hooks.json prompt.txt
hookjson.ps1
install.ps1 uninstall.ps1
USER_RULES.txt
```

## v1.2.0 相对 v1.1.0

- 补上 `.cursor-plugin/plugin.json`。v1.1.0 的安装脚本发现没有这个文件会直接退出。
- 文案从 Cursor 改成 Grok Build，规则入口改成 Customize → Rules。
- 给终端 `grok` 写 `%USERPROFILE%\.grok\rules\master-nya.md`。
- hook 不再依赖本机的 `node.exe`。
- 重写 `hooks.json` 时，单条 hook 保持数组。Windows PowerShell 5.1 的 `ConvertTo-Json` 会把只有一个元素的数组拆成对象，Grok Build 读不了。
