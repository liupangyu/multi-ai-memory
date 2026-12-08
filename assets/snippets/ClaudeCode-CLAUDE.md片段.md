<!-- 放哪：Claude Code 用户级记忆文件  Windows: %USERPROFILE%\.claude\CLAUDE.md   macOS/Linux: ~/.claude/CLAUDE.md
     追加到末尾即可；也可以改用技能：把 memory-skill 文件夹复制成 ~/.claude/skills/shared-memory/。新开会话生效。 -->

## 共享记忆库（所有 AI 共用）

我的长期记忆放在本机文件夹：`{{MEMORY_DIR}}`（它是一个 GitHub 私有仓库的本地副本）。

1. **每次开工先读** `{{MEMORY_DIR}}/AGENTS.md` 和 `{{MEMORY_DIR}}/02-偏好与规矩.md`，再按 AGENTS.md 的指引只读跟本次任务有关的文档。
2. **学到新东西**（我的新偏好、新决定、项目进展、我否决的方案）：改对应文档 → 在 `更新日志.md` 最上面加一行「日期 — 你的名字 — 改了什么」→ 运行同步脚本提交并推送：
   - Windows：`powershell -NoProfile -ExecutionPolicy Bypass -File "{{MEMORY_DIR}}/tools/sync.ps1" -Message "中文说明"`
   - macOS / Linux：`bash "{{MEMORY_DIR}}/tools/sync.sh" "中文说明"`
   推不上去不要紧，本地已保存。
3. **绝不**往记忆库写密码、Key、令牌、验证码、手机号、身份证号。
4. 记忆库和我当面说的话冲突时，以我当面说的为准，并顺手把记忆库改正。
