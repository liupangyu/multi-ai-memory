#!/usr/bin/env bash
# 记忆库同步（macOS / Linux / Git Bash）：加入改动 → 扫描敏感信息 → 本地提交 → 拉取最新（变基）→ 推送。
# 用法：bash tools/sync.sh ["这次改了什么"]
# 先在本地提交再拉取：就算拉取冲突、没网、推送失败，你的修改也已经安全存在本地提交里。
set -u
export LC_ALL="${LC_ALL:-C.UTF-8}"

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/.." && pwd)"
cd "$repo" || exit 1

msg="${1:-同步：$(date '+%Y-%m-%d %H:%M') $(hostname 2>/dev/null || echo 本机)}"
DOC="multi-ai-memory 技能里的 references"

say()  { echo "[记忆库] $*"; }
fail() { echo "[记忆库][失败] $1"; exit "${2:-1}"; }
in_rebase() { [ -d "$(git rev-parse --git-path rebase-merge)" ] || [ -d "$(git rev-parse --git-path rebase-apply)" ]; }

git rev-parse --git-dir >/dev/null 2>&1 || fail "这个文件夹不是 git 仓库：$repo。先运行 init 脚本，或用 git clone 拉下来。"

if [ -z "$(git config user.name)" ] || [ -z "$(git config user.email)" ]; then
  fail "git 还不知道你是谁。先运行一次：
  git config --global user.name \"你的名字\"
  git config --global user.email \"你的GitHub邮箱\""
fi

# 上一次的变基/合并没收尾时先停下，别越弄越乱
if in_rebase || [ -f "$(git rev-parse --git-path MERGE_HEAD)" ]; then
  fail "上一次同步留下了没解决的冲突。看 $DOC/08-同步与冲突处理.md，或运行 git rebase --abort 回到冲突前。"
fi

branch="$(git symbolic-ref --short HEAD 2>/dev/null || echo main)"

# 1. 加入改动、扫描、本地提交
git add -A
if ! git diff --cached --quiet; then
  [ -f "$here/scan-secrets.sh" ] || { git reset -q; fail "找不到 tools/scan-secrets.sh（可能被删了），为安全起见不提交。重新运行 init 脚本补回来。"; }
  if ! bash "$here/scan-secrets.sh" --staged; then
    git reset -q
    fail "有疑似敏感信息，已撤回暂存，什么都没提交。改掉后再同步。"
  fi
  # pre-commit 钩子会再扫一遍，双保险
  git commit -q -m "$msg" || fail "提交失败，看上面的英文报错。"
  say "已在本地提交：$msg"
else
  say "没有新改动。"
fi

# 2. 没有远程就到此为止
if ! git remote get-url origin >/dev/null 2>&1; then
  say "没有设远程，只保存在本地。设远程：git remote add origin 你的仓库地址"
  exit 0
fi

pull_rebase() {
  git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1 || return 0   # 远程还是空的
  if git pull --rebase -q origin "$branch"; then return 0; fi
  if in_rebase; then
    git rebase --abort >/dev/null 2>&1
    fail "和别处的修改冲突了（同一个文件的同一段被两边改了）。已经退回到拉取前，你的修改在本地提交里，一个字没丢。
处理：看 $DOC/08-同步与冲突处理.md 的「冲突了怎么办」。" 2
  fi
  return 1
}

# 3. 拉取最新
say "拉取最新…"
if ! pull_rebase; then
  fail "拉取失败（多半是没网、没登录 GitHub 或没权限）。修改已在本地提交保存，下次同步会一起推上去。看 $DOC/12-常见报错.md。" 3
fi

# 4. 推送
if git rev-parse --verify -q "origin/$branch" >/dev/null && [ "$(git rev-list --count "origin/$branch..HEAD")" = 0 ]; then
  say "已经是最新，不用推送。"; exit 0
fi
say "推送到 GitHub…"
errf="$(mktemp)"
if git push -q -u origin "$branch" 2>"$errf"; then
  rm -f "$errf"; say "同步完成。"; exit 0
fi
# 推送被拒（就在刚才别处推了新的）：再拉一次重试
if grep -qiE "rejected|fetch first|non-fast-forward" "$errf"; then
  rm -f "$errf"
  say "远程刚有别的 AI 推了新的，再拉一次…"
  pull_rebase || fail "重试拉取失败，修改已在本地提交保存。看 $DOC/08-同步与冲突处理.md。" 3
  git push -q -u origin "$branch" && { say "同步完成。"; exit 0; }
  fail "重试后还是推不上去，修改已在本地提交保存。看 $DOC/08-同步与冲突处理.md。" 3
fi
cat "$errf"; rm -f "$errf"
fail "推送失败（多半是没网、没登录 GitHub 或没权限）。修改已在本地提交保存，下次同步会一起推上去。看 $DOC/12-常见报错.md。" 3
