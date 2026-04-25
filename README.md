# Claude Code Notify

Claude Code 桌面通知插件 — 跨平台支持 Windows / macOS / Linux。

## 架构

```
~/.claude/
├── notify-icon.png              # 通知头像（自动生成或自定义替换）
├── settings.json                # Claude Code 配置（hooks 注册在这里）
└── hooks/
    ├── notify.ps1               # Windows 通知脚本（BurntToast）
    ├── notify.sh                # macOS/Linux 通知脚本
    ├── install.ps1              # Windows 安装器
    └── install.sh               # macOS/Linux 安装器
```

## 触发机制

三个钩子分别对应不同场景：

| 钩子 | 场景 | 通知类型 |
|---|---|---|
| `Stop` | Claude 完成任务/空闲 | info |
| `Notification` + `permission_prompt` | Claude 需要审批 | warning |
| `StopFailure` | Claude 执行出错 | error |

## 安装

### Windows

```powershell
pwsh -ExecutionPolicy Bypass -File ~/.claude/hooks/install.ps1
```

依赖：
- PowerShell 7 (`pwsh`)
- BurntToast 模块（安装器自动安装）

### macOS / Linux

```bash
bash ~/.claude/hooks/install.sh
```

依赖：
- **macOS**: `osascript`（系统自带），可选 `terminal-notifier`（支持自定义图标）
- **Linux**: `notify-send`（`sudo apt install libnotify-bin`）

## 自定义头像

将你的 PNG 图片（建议 256x256）放到：

```
~/.claude/notify-icon.png
```

安装器会自动生成一个默认的 "C" 字母图标，直接替换即可。

## 卸载

```powershell
# Windows
pwsh -File ~/.claude/hooks/install.ps1 -Uninstall

# macOS / Linux
bash ~/.claude/hooks/install.sh --uninstall
```

卸载只移除 hooks 配置，保留图标文件。

## 通知效果

- **Windows**: Toast 通知，带自定义头像和声音
- **macOS**: 原生通知中心弹窗（`terminal-notifier` 支持头像）
- **Linux**: `notify-send` 桌面通知（支持头像和 urgency 级别）

每条通知包含：
- 项目名 + git 分支
- 终端类型（Windows Terminal / VS Code / iTerm2 等）
- Claude 的消息摘要
