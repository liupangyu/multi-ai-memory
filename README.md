# multi-ai-memory · 多 AI 共享记忆库

**是什么**：用一个 GitHub 私有仓库，给电脑上的好几个 AI（DSH、Antigravity、WorkBuddy、豆包、Claude Code、Cursor、Codex、Cline、Trae……）建一份共用的长期记忆。
**怎么用**：下载本仓库 → Windows 双击 `scripts\init.cmd`（macOS/Linux 运行 `bash scripts/init.sh 文件夹 仓库地址`）→ 把生成的「接入指令」贴给每个 AI。
**效果**：换哪个 AI 都认识你；一个 AI 学到的，别的 AI 下次开工就知道；每次修改有记录、改坏能回退；密码和 Key 写进去会被自动拦下。

---

## 5 步上手

### ① GitHub 新建仓库，选私有

打开 `https://github.com/new`，起名（比如 `my-ai-memory`），**可见性选 Private**，下面的 README / .gitignore / license 都**不要勾**，点创建，复制仓库地址。

### ② 克隆到一个固定文件夹

先装 git（Windows：`https://git-scm.com/download/win`）。然后下载本仓库（页面上 Code → Download ZIP，解压），运行初始化：

- **Windows**：双击 `scripts\init.cmd`，按提示填「放在哪个文件夹」（例如 `D:\AI记忆库`）和第 ① 步的仓库地址
- **macOS / Linux**：
  ```
  bash scripts/init.sh ~/ai-memory https://github.com/你的用户名/my-ai-memory.git
  ```

### ③ 按主题分文档 + 总规矩 + 更新日志

初始化后文件夹里已经有：

| 文件 | 内容 |
|---|---|
| `AGENTS.md` | **总规矩**：开工先读 → 学到新的改对应文档 → 日志顶上记一行 → 提交推送；密码 Key 令牌一律不写 |
| `01-关于我.md` ~ `06-已否决的东西.md` | 关于我、偏好与规矩、电脑与设备、在做的项目、AI 工具与模型、已否决的东西 |
| `更新日志.md` | `日期 — 谁 — 改了什么` |
| `tools/` | 同步脚本、敏感信息扫描、各 AI 接入指令 |

先把 `02-偏好与规矩.md` 填几条（也可以直接让 AI 边聊边帮你填）。

### ④ 给每个 AI 加「开工先读记忆库」

打开记忆库里的 `tools/接入指令/`，路径已经帮你填好了：

| AI | 怎么接 |
|---|---|
| DSH | 把 `shared-memory` 文件夹复制进 DSH 数据目录的 `skills/` |
| Antigravity | 把 `Antigravity-GEMINI.md片段.md` 追加到 `用户目录\.gemini\GEMINI.md` |
| WorkBuddy | 把 `shared-memory` 文件夹复制进 `用户目录\.workbuddy\skills\` |
| 豆包 | 在技能管理里导入 `shared-memory` |
| Claude Code / Codex / Cursor / Cline / Trae | 各有对应片段，见 [references/07-各AI接入.md](references/07-各AI接入.md) |

接好后新开会话问一句「开工前你要先读什么？」，能答出记忆库路径就成了。

### ⑤ 同步

AI 改完会自己提交推送。推不上去也不要紧，本地已经存好了：

- **Windows**：双击记忆库里的 `tools\sync.cmd`
- **macOS / Linux**：`bash tools/sync.sh`

同步顺序：加入改动 → **扫描敏感信息** → 本地提交 → 拉取最新 → 推送。几个 AI 同时改不同地方会自动合并；改到同一行会停下提示，不会丢东西（见 [08](references/08-同步与冲突处理.md)）。

---

## 注意

- 仓库**一定要私有**
- **密码、Key、令牌、验证码、手机号、身份证号一律不写**。同步脚本和 pre-commit 钩子会拦，但别指望它兜底（见 [09](references/09-敏感信息红线.md)）
- 几个 AI 同时改：先拉取再提交，少冲突
- 改坏了：`git revert 提交号`（见 [10](references/10-回退与历史.md)）

## 目录

```
multi-ai-memory/
├── SKILL.md                 给 AI 看的完整流程（可直接装进支持技能的 AI）
├── README.md
├── references/              14 份细则
│   ├── 01-为什么要记忆库.md      ├── 08-同步与冲突处理.md
│   ├── 02-建私有仓库.md          ├── 09-敏感信息红线.md
│   ├── 03-克隆与目录.md          ├── 10-回退与历史.md
│   ├── 04-文档分类模板.md        ├── 11-多台电脑.md
│   ├── 05-AGENTS总规矩.md        ├── 12-常见报错.md
│   ├── 06-更新日志写法.md        ├── 13-FAQ.md
│   └── 07-各AI接入.md            └── 14-验收清单.md
├── assets/
│   ├── template/            记忆库模板（AGENTS.md、01–06、更新日志、.gitignore）
│   └── snippets/            各 AI 接入指令模板 + shared-memory 技能
└── scripts/
    ├── init.cmd / init.ps1 / init.sh       一键建库
    ├── selftest.sh / selftest.ps1          自测
    └── tools/                              会被拷进记忆库
        ├── sync.cmd / sync.ps1 / sync.sh   同步
        ├── scan-secrets.ps1 / .sh          敏感信息扫描
        └── hooks/pre-commit                提交前扫描
```

## 让 AI 带你做

把整个 `multi-ai-memory` 文件夹放进支持技能的 AI 的技能目录（比如 DSH 的 `skills/`），然后对它说：

> 帮我建一个多 AI 共享记忆库

它会按 `SKILL.md` 一步步带你做完，并按 [14-验收清单](references/14-验收清单.md) 逐项检查。

## 自测

```
bash scripts/selftest.sh            # macOS / Linux / Git Bash
bash scripts/selftest.sh --pwsh     # 另外测 PowerShell 版（需要 pwsh）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\selftest.ps1   # Windows
```

在临时目录用本地裸仓库模拟 GitHub，真跑 建库 → 推送 → 另一处克隆 → 互相同步 → 同时改不同文件 → 改同一行冲突 → 敏感信息拦截 → 无远程/坏远程，不联网、不碰你的真实仓库。

## 要求

- git 2.28 或更新
- Windows：自带的 Windows PowerShell 5.1 或 PowerShell 7（Git for Windows 自带的 sh 用来运行 pre-commit 钩子）
- macOS / Linux：bash

## 许可

MIT © 2026 liupangyu
