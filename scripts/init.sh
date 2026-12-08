#!/usr/bin/env bash
# 一键建好记忆库（macOS / Linux / Git Bash）
# 用法：bash scripts/init.sh <记忆库文件夹> [GitHub 私有仓库地址]
#   例：bash scripts/init.sh ~/ai-memory https://github.com/你的用户名/my-ai-memory.git
# 做的事：
#   1. 文件夹不存在就新建；不是 git 仓库就 git init（已经 git clone 下来的直接用）
#   2. 把模板文档拷进去（已有同名文件不覆盖）
#   3. 拷入 tools/：同步脚本、敏感信息扫描、pre-commit 钩子、各 AI 接入指令（自动填好记忆库路径）
#   4. 启用 pre-commit 钩子；给了仓库地址就设成 origin
#   5. 做第一次本地提交（不推送；推送请运行 tools/sync.sh）
set -u
export LC_ALL="${LC_ALL:-C.UTF-8}"

if [ $# -lt 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  sed -n '2,11p' "$0"; exit 1
fi

skill="$(cd "$(dirname "$0")/.." && pwd)"
target="$1"; remote="${2:-}"
mkdir -p "$target" || { echo "[失败] 建不了文件夹：$target"; exit 1; }
target="$(cd "$target" && pwd)"

command -v git >/dev/null 2>&1 || { echo "[失败] 没找到 git，先安装 git。"; exit 1; }

cd "$target"
if [ ! -d .git ]; then
  git init -q -b main 2>/dev/null || { git init -q && git symbolic-ref HEAD refs/heads/main; }
  echo "[记忆库] 已在 $target 新建 git 仓库"
else
  echo "[记忆库] $target 已经是 git 仓库，直接使用"
fi

# 2. 模板（不覆盖已有文件）
copied=0
for f in "$skill/assets/template/".* "$skill/assets/template/"*; do
  b="$(basename "$f")"
  case "$b" in .|..) continue ;; esac
  if [ ! -e "$target/$b" ]; then cp -R "$f" "$target/$b"; copied=$((copied+1)); fi
done
echo "[记忆库] 拷入模板文件 $copied 个（已存在的没动）"

# 3. tools（脚本总是更新到最新版）
mkdir -p "$target/tools/hooks" "$target/tools/接入指令"
cp "$skill/scripts/tools/sync.sh" "$skill/scripts/tools/sync.ps1" "$skill/scripts/tools/sync.cmd" \
   "$skill/scripts/tools/scan-secrets.sh" "$skill/scripts/tools/scan-secrets.ps1" "$target/tools/"
cp "$skill/scripts/tools/hooks/pre-commit" "$target/tools/hooks/"
chmod +x "$target/tools/"*.sh "$target/tools/hooks/pre-commit" 2>/dev/null

# 路径里的反斜杠换成正斜杠，Windows 上的 AI 也认
mem_path="$target"
if command -v cygpath >/dev/null 2>&1; then mem_path="$(cygpath -m "$target")"; fi
esc="$(printf '%s' "$mem_path" | sed 's/[&|\\]/\\&/g')"
for f in "$skill/assets/snippets/"*.md; do
  sed "s|{{MEMORY_DIR}}|$esc|g" "$f" > "$target/tools/接入指令/$(basename "$f")"
done
mkdir -p "$target/tools/接入指令/shared-memory"
sed "s|{{MEMORY_DIR}}|$esc|g" "$skill/assets/snippets/memory-skill/SKILL.md" > "$target/tools/接入指令/shared-memory/SKILL.md"
echo "[记忆库] 各 AI 接入指令已生成：tools/接入指令/（路径已填成 $mem_path）"

# 首次：把记忆库路径填进 03、更新日志
today="$(date +%F)"
if grep -q '（init 脚本会填）' 03-电脑与设备.md 2>/dev/null; then
  sed -i.tmp "s|（init 脚本会填）|$esc|" 03-电脑与设备.md && rm -f 03-电脑与设备.md.tmp
fi
if grep -q '（init 脚本会在这里写第一行）' 更新日志.md 2>/dev/null; then
  sed -i.tmp "s|- （init 脚本会在这里写第一行）|- $today — init 脚本 — 建立记忆库：总规矩 AGENTS.md、01–06 六份文档、同步脚本和敏感信息扫描。|" 更新日志.md && rm -f 更新日志.md.tmp
fi

# 4. 钩子和远程
git config core.hooksPath tools/hooks
git config core.quotepath off
if [ -n "$remote" ]; then
  if git remote get-url origin >/dev/null 2>&1; then
    echo "[记忆库] 已有 origin：$(git remote get-url origin)，没改。"
  else
    git remote add origin "$remote" && echo "[记忆库] 远程已设为：$remote"
  fi
fi

# 5. 第一次提交
if [ -z "$(git config user.name)" ] || [ -z "$(git config user.email)" ]; then
  echo "[记忆库] git 还不知道你是谁，先运行："
  echo "  git config --global user.name \"你的名字\""
  echo "  git config --global user.email \"你的GitHub邮箱\""
  echo "然后再运行：bash \"$target/tools/sync.sh\" \"建立记忆库\""
  exit 0
fi
git add -A
if git diff --cached --quiet; then
  echo "[记忆库] 没有需要提交的新文件。"
else
  if git commit -q -m "建立记忆库（multi-ai-memory 模板）"; then
    echo "[记忆库] 已做第一次本地提交。"
  else
    echo "[失败] 第一次提交没成功，看上面的提示。"; exit 1
  fi
fi
echo ""
echo "下一步："
echo "  1. 把 01–06 文档按自己的情况填一填（也可以让 AI 边聊边帮你填）"
echo "  2. 推到 GitHub：bash \"$target/tools/sync.sh\""
echo "  3. 按 tools/接入指令/ 里的说明，给每个 AI 加上「开工先读记忆库」"
exit 0
