---
name: multi-ai-memory
description: 多 AI 共享记忆库。用户想让电脑上好几个 AI（DSH、Antigravity、WorkBuddy、豆包、Claude Code、Cursor、Codex、Cline、Trae 等）共用一份长期记忆、换 AI 不用重新介绍自己、用 GitHub 私有仓库保存和同步 AI 记忆时使用；也用于给新 AI 接入已有记忆库、记忆库同步报错或冲突、回退改坏的记忆、检查记忆库里有没有敏感信息。
license: MIT
metadata:
  version: 1.0.0
  author: liupangyu
  requires: git ≥ 2.28；Windows 用自带 PowerShell 5.1 或 PowerShell 7；macOS/Linux 用 bash
---

# multi-ai-memory · 多 AI 共享记忆库

`{baseDir}` = 本文件所在目录。脚本在 `{baseDir}/scripts/`，模板在 `{baseDir}/assets/`，细则在 `{baseDir}/references/`。

## 这是什么

在 GitHub 建一个**私有**仓库当记忆本，克隆到本机一个固定文件夹，里面按主题放几份 Markdown 文档和一份总规矩 `AGENTS.md`。每个 AI 的常驻指令里写一句「开工先读记忆库」，学到新东西就改对应文档、在更新日志顶上记一行、提交并推送。于是：

- 换哪个 AI 都认识主人
- 一个 AI 学到的，别的 AI 下次开工就知道
- 每次修改有 git 记录，改坏能回退；多台电脑自动同步
- 同步前自动扫描，密码、Key、令牌、手机号、身份证号写进去会被拦下

## 什么时候用

| 用户说的 | 走哪一节 |
|---|---|
| 「帮我建一个几个 AI 共用的记忆库」「让 AI 们共享记忆」 | 流程 A：从零建库 |
| 「我已经有记忆库了，把 XX AI 也接上」 | 流程 B：接入新 AI |
| 「第二台电脑也要用」 | 流程 C：多台电脑 |
| 「同步报错了」「冲突了」「推不上去」 | 流程 D：排错 |
| 「记忆被改坏了，退回去」 | 流程 E：回退 |
| 「检查一下有没有把密码写进去」 | 流程 F：敏感信息检查 |

只读这次用到的那一节和它点名的 reference，不要把 references 全读一遍。

## 硬规矩（每个流程都适用）

1. **仓库必须是私有的**。建库前、推送前都确认；发现是公开的，先停下让用户改私有（`references/02-建私有仓库.md` 最后一节）。
2. **不写敏感值**：密码、API Key、令牌、验证码、私钥、身份证号、手机号、银行卡号、详细住址，一律不写进记忆库，也不写进命令、日志、聊天回复。用户把这些发给你，回复「这个不进记忆库，建议存密码管理器」。
3. **不 `--force` 推送、不 `reset --hard` 已推送的提交**，除非用户看完后果明确同意。
4. **登录 GitHub 由用户自己完成**（浏览器弹窗或 `gh auth login`），不要向用户索要密码或令牌，不要把令牌写进仓库地址。
5. 一步一步来，每步告诉用户结果；命令放进代码块；涉及「点哪里」时写清按钮名称。
6. 说「已完成」之前，要有命令输出或文件证据。

---

## 流程 A：从零建库

**第 1 步：确认环境**

```
git --version
```
- 没装：Windows 让用户装 Git for Windows `https://git-scm.com/download/win`，装完**重开**命令行；macOS 运行上面命令会提示安装；Linux 用包管理器。
- `git config --global user.name` 和 `user.email` 为空时，让用户设（用他自己的名字和 GitHub 邮箱）：
  ```
  git config --global user.name "名字"
  git config --global user.email "GitHub邮箱"
  ```

**第 2 步：建 GitHub 私有仓库**（细节见 `references/02-建私有仓库.md`）

让用户打开 `https://github.com/new`：起名（如 `my-ai-memory`）、**选 Private**、**不要**勾 README/.gitignore/license，创建后把 HTTPS 地址发给你。装了 GitHub CLI 且已登录时可用 `gh repo create my-ai-memory --private`。
用户不想上云：跳过这步，后面不填地址即可（只本地保存）。

**第 3 步：选文件夹**（见 `references/03-克隆与目录.md`）

问用户放哪。建议非系统盘、短路径、不在同步盘里，例如 Windows `D:\AI记忆库`、macOS/Linux `~/ai-memory`。之后所有 AI 都写死这个路径。

**第 4 步：运行 init**

- Windows：
  ```
  powershell -NoProfile -ExecutionPolicy Bypass -File "{baseDir}\scripts\init.ps1" -Target "D:\AI记忆库" -Remote "https://github.com/用户名/my-ai-memory.git"
  ```
  （用户自己操作时，让他双击 `{baseDir}\scripts\init.cmd`，按提示填。）
- macOS / Linux：
  ```
  bash "{baseDir}/scripts/init.sh" ~/ai-memory https://github.com/用户名/my-ai-memory.git
  ```

init 做的事：建文件夹并 `git init`（已是仓库就直接用）→ 拷模板（**已有同名文件不覆盖**）→ 拷 `tools/`（同步脚本、扫描脚本、pre-commit 钩子）→ 在 `tools/接入指令/` 生成各 AI 的指令片段并**填好路径** → `git config core.hooksPath tools/hooks` → 设 origin → 第一次本地提交。它**不推送**。

检查：输出里有「已做第一次本地提交」，文件夹里有 `AGENTS.md` 和 `tools/接入指令/shared-memory/SKILL.md`。

**第 5 步：填内容**（见 `references/04-文档分类模板.md`、`05-AGENTS总规矩.md`）

先填最关键的 `02-偏好与规矩.md`：问用户 3–5 个问题（用什么语言、回复长短、哪些事要先问、有什么绝对不要做的），把回答写成短条目。其余文档可以以后边用边补。不要替用户编造内容，空着的项保持空着。
每次改完在 `更新日志.md` 最上面加一行：`日期 — 你的名字 — 改了什么`。

**第 6 步：首次同步**

- Windows：`powershell -NoProfile -ExecutionPolicy Bypass -File "<记忆库>\tools\sync.ps1" -Message "建立记忆库"`（或让用户双击 `<记忆库>\tools\sync.cmd`）
- macOS / Linux：`bash "<记忆库>/tools/sync.sh" "建立记忆库"`

第一次推送会弹浏览器让用户登录 GitHub，等用户登完。看到「同步完成」再进下一步；退出码 3 = 网络/登录问题，本地已保存，按 `references/12-常见报错.md` 处理。
推送后让用户在 GitHub 仓库页确认名字旁有 **Private**。

**第 7 步：给每个 AI 接上**（见 流程 B）

**第 8 步：验收**（见 `references/14-验收清单.md`），逐项打勾后再告诉用户「建好了」。

---

## 流程 B：接入一个 AI

详见 `references/07-各AI接入.md`。原则：

- **技能型**（DSH、WorkBuddy、豆包、Claude Code、Cline、Trae 等支持 SKILL.md 的）：把 `<记忆库>/tools/接入指令/shared-memory/` 整个文件夹复制进该 AI 的技能目录。
- **规则型**（每次必读，更稳）：把对应片段追加进它的全局规则文件，例如 Antigravity `~/.gemini/GEMINI.md`、Claude Code `~/.claude/CLAUDE.md`、Codex `~/.codex/AGENTS.md`、Cline `~/Documents/Cline/Rules/`、Cursor 设置里的 User Rules、Trae 个人规则 `user_rules.md`。
- 两种可以都装。追加前**先备份**原文件（复制一份 `.bak`），只追加、不改原有内容。
- 位置拿不准时去看该 AI 的官方文档，不要猜；07 里标了「以官方为准」的尤其要核对。
- 接好后**新开会话**，用 07 末尾的三问自测。

## 流程 C：多台电脑

见 `references/11-多台电脑.md`：新电脑 `git clone` → 在克隆好的文件夹上跑一次 init（启用钩子、按本机路径生成接入指令，不覆盖文档）→ 按流程 B 接 AI。

## 流程 D：同步报错 / 冲突

1. 先看同步脚本的退出码和中文提示：`1` 被拦或环境问题，`2` 冲突，`3` 网络/登录/权限（本地已保存）。
2. 冲突（`2`）：脚本已自动退回到拉取前，修改在本地提交里没丢。按 `references/08-同步与冲突处理.md`「冲突了怎么办」：`git pull --rebase` → 打开冲突文件把两边内容合并成正确的一份、删掉冲突标记 → `git add -A` → `git rebase --continue` → 再跑同步。两边都有用就都留。**不要 `--force`**。
3. 其它报错：对照 `references/12-常见报错.md`。
4. 给用户看报错时，先删掉里面的令牌、带凭据的地址。

## 流程 E：回退

见 `references/10-回退与历史.md`。默认用 `git revert 提交号`（留历史、不影响别人），回退单个文件用 `git checkout 提交号 -- 文件`；`reset --hard` 只在用户明确同意且清楚后果时用。回退后跑同步。

## 流程 F：敏感信息检查

```
bash "<记忆库>/tools/scan-secrets.sh" --all
powershell -NoProfile -ExecutionPolicy Bypass -File "<记忆库>\tools\scan-secrets.ps1" -All
```
命中时只告诉用户「哪个文件第几行、什么类型」，**不要复述值**。处理：删掉值 → 同步。如果已经推上 GitHub：让用户**先去对应平台作废/重置**这个值，再删除（见 `references/09-敏感信息红线.md`）。只有确认是假例子时才能在行末加 `scan:allow`。

---

## 脚本一览

| 脚本 | 用途 |
|---|---|
| `scripts/init.ps1` / `init.cmd` / `init.sh` | 建库或给已克隆的仓库补齐模板、工具、钩子、接入指令 |
| `scripts/tools/sync.ps1` / `sync.cmd` / `sync.sh` | 同步：加入改动 → 扫描 → 本地提交 → 拉取（变基）→ 推送；被拒自动重试一次 |
| `scripts/tools/scan-secrets.ps1` / `.sh` | 扫描敏感信息：`--staged`/`-Staged` 只扫新增行，`--all`/`-All` 扫全部，也可指定文件 |
| `scripts/tools/hooks/pre-commit` | 直接 `git commit` 时也先扫描 |
| `scripts/selftest.sh` / `selftest.ps1` | 在临时目录用本地裸仓库真跑全流程，验证脚本可用 |

`scripts/tools/` 里的文件会被 init 拷进记忆库的 `tools/`，之后 AI 和用户用的是记忆库里那一份。

## 出错时的通用处理

- 命令失败先读完整输出再判断，不要换个命令硬试同一件事。
- 没把握的操作（改历史、删分支、强推）先停下，说清后果，等用户决定。
- 用户的电脑环境（代理、杀毒软件、同步盘）导致的问题，如实说明原因和用户能做什么，不要绕过安全软件。

## references 目录

| 文件 | 内容 |
|---|---|
| 01-为什么要记忆库 | 痛点、能做到和做不到的 |
| 02-建私有仓库 | 网页/CLI 建私有仓库、建成公开了怎么办 |
| 03-克隆与目录 | 选文件夹、init、登录 GitHub、目录结构 |
| 04-文档分类模板 | 六份文档放什么、写法要点 |
| 05-AGENTS总规矩 | 总规矩每一节为什么这么写 |
| 06-更新日志写法 | 日志格式、提交说明 |
| 07-各AI接入 | DSH、WorkBuddy、豆包、Antigravity、Claude Code、Codex、Cursor、Cline、Trae 等 |
| 08-同步与冲突处理 | 同步顺序、减少冲突、冲突三种处理办法 |
| 09-敏感信息红线 | 不写什么、扫描规则、误拦、已泄露怎么办 |
| 10-回退与历史 | log/show/blame/revert/checkout |
| 11-多台电脑 | 第二台电脑、服务器、多人 |
| 12-常见报错 | 报错对照表 |
| 13-FAQ | 常见问题 |
| 14-验收清单 | 建好后逐项检查 |
