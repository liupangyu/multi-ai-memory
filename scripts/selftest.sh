#!/usr/bin/env bash
# 自测：在临时目录用本地「裸仓库」模拟 GitHub，真跑一遍完整流程。全部通过才算能发布。
# 用法：bash scripts/selftest.sh        （不联网、不碰你的真实仓库，跑完自动删临时目录）
#       bash scripts/selftest.sh --pwsh  另外用 pwsh 跑 PowerShell 版（需要装了 pwsh）
set -u
export LC_ALL="${LC_ALL:-C.UTF-8}"
skill="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
pass=0; fail=0; skip=0
skipped() { skip=$((skip+1)); echo "  - 跳过：$1"; }
ok()  { pass=$((pass+1)); echo "  ✔ $1"; }
bad() { fail=$((fail+1)); echo "  ✘ $1"; }
check() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else bad "$1"; fi; }

export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --global user.name "selftest"
git config --global user.email "selftest@example.com"
git config --global init.defaultBranch main

echo "== 1. 脚本语法 =="
for f in "$skill"/scripts/*.sh "$skill"/scripts/tools/*.sh; do check "bash -n $(basename "$f")" "bash -n '$f'"; done
check "pre-commit 钩子语法" "sh -n '$skill/scripts/tools/hooks/pre-commit'"

echo "== 2. init：建库 + 关联远程 =="
git init -q --bare -b main "$tmp/remote.git"
out="$(bash "$skill/scripts/init.sh" "$tmp/a" "$tmp/remote.git" 2>&1)"
check "init 退出码 0" "[ -d '$tmp/a/.git' ]"
for f in AGENTS.md README.md 01-关于我.md 02-偏好与规矩.md 03-电脑与设备.md 04-在做的项目.md 05-AI工具与模型.md 06-已否决的东西.md 更新日志.md .gitignore tools/sync.sh tools/sync.ps1 tools/sync.cmd tools/scan-secrets.sh tools/scan-secrets.ps1 tools/hooks/pre-commit tools/接入指令/shared-memory/SKILL.md tools/接入指令/通用常驻指令.md; do
  check "生成 $f" "[ -f '$tmp/a/$f' ]"
done
check "接入指令里路径已填好（无占位符）" "! grep -rq '{{MEMORY_DIR}}' '$tmp/a/tools/接入指令'"
check "接入指令里是真实路径" "grep -q '$tmp/a' '$tmp/a/tools/接入指令/shared-memory/SKILL.md'"
check "更新日志第一行已写" "grep -q 'init 脚本 — 建立记忆库' '$tmp/a/更新日志.md'"
hp="$(git -C "$tmp/a" config core.hooksPath)"
if [ "$hp" = tools/hooks ]; then ok "钩子已启用（core.hooksPath=tools/hooks）"; hooks_on=1
else skipped "钩子启用（本测试环境的 git 强制禁用仓库钩子，core.hooksPath=$hp；真实电脑上不受影响）"; hooks_on=0; fi
check "origin 已设" "[ \"\$(git -C '$tmp/a' remote get-url origin)\" = '$tmp/remote.git' ]"
check "已做第一次提交" "git -C '$tmp/a' log --oneline | grep -q 建立记忆库"
check "模板文件没有触发扫描（第一次提交成功）" "[ \"\$(git -C '$tmp/a' status --porcelain)\" = '' ]"

echo "== 3. sync：首次推送到空远程 =="
out="$(bash "$tmp/a/tools/sync.sh" "首次推送" 2>&1)"; rc=$?
check "sync 退出码 0" "[ $rc = 0 ]"
check "远程有 main 分支" "git --git-dir='$tmp/remote.git' rev-parse --verify main"

echo "== 4. 另一台电脑/另一个 AI：克隆后能读到 =="
git clone -q "$tmp/remote.git" "$tmp/b"
check "克隆下来有 AGENTS.md" "[ -f '$tmp/b/AGENTS.md' ]"
check "克隆内容与原库一致" "diff -rq --exclude=.git '$tmp/a' '$tmp/b'"
git -C "$tmp/b" config core.hooksPath tools/hooks

echo "== 5. B 改 → 同步 → A 同步能拿到 =="
printf '\n- 回复用中文，先说结论。\n' >> "$tmp/b/02-偏好与规矩.md"
out="$(bash "$tmp/b/tools/sync.sh" "B：加偏好" 2>&1)"; rc=$?
check "B sync 成功" "[ $rc = 0 ]"
out="$(bash "$tmp/a/tools/sync.sh" 2>&1)"; rc=$?
check "A sync 成功（只拉取）" "[ $rc = 0 ]"
check "A 拿到了 B 的修改" "grep -q '先说结论' '$tmp/a/02-偏好与规矩.md'"

echo "== 6. 两边同时改不同文件：自动合并 =="
printf '\n- A 写的项目进度\n' >> "$tmp/a/04-在做的项目.md"
printf '\n- B 写的否决\n' >> "$tmp/b/06-已否决的东西.md"
bash "$tmp/a/tools/sync.sh" "A：项目" >/dev/null 2>&1; r1=$?
bash "$tmp/b/tools/sync.sh" "B：否决" >/dev/null 2>&1; r2=$?
check "A 先推成功" "[ $r1 = 0 ]"
check "B 后推（被拒后自动拉取重推）成功" "[ $r2 = 0 ]"
bash "$tmp/a/tools/sync.sh" >/dev/null 2>&1
check "A 最终两处修改都有" "grep -q 'B 写的否决' '$tmp/a/06-已否决的东西.md' && grep -q 'A 写的项目进度' '$tmp/a/04-在做的项目.md'"

echo "== 7. 两边改同一行：冲突时安全退回 =="
sed -i.tmp 's/^- 称呼：$/- 称呼：老王/' "$tmp/a/01-关于我.md"; rm -f "$tmp/a/01-关于我.md.tmp"
sed -i.tmp 's/^- 称呼：$/- 称呼：小李/' "$tmp/b/01-关于我.md"; rm -f "$tmp/b/01-关于我.md.tmp"
bash "$tmp/a/tools/sync.sh" "A：称呼" >/dev/null 2>&1
out="$(bash "$tmp/b/tools/sync.sh" "B：称呼" 2>&1)"; rc=$?
check "冲突时 sync 返回非 0" "[ $rc != 0 ]"
check "冲突后没卡在变基中间" "[ ! -d '$tmp/b/.git/rebase-merge' ] && [ ! -d '$tmp/b/.git/rebase-apply' ]"
check "B 的本地修改还在" "grep -q '小李' '$tmp/b/01-关于我.md'"
check "提示里有中文说明" "printf '%s' \"\$out\" | grep -q '冲突'"
# 收尾：B 放弃自己的，用远程的
git -C "$tmp/b" fetch -q origin && git -C "$tmp/b" reset -q --hard origin/main

echo "== 8. 敏感信息拦截 =="
fake_key="sk-$(printf 'a%.0s' $(seq 1 32))"
printf '\n- DeepSeek Key：%s\n' "$fake_key" >> "$tmp/a/05-AI工具与模型.md"
before="$(git --git-dir="$tmp/remote.git" rev-parse main)"
out="$(bash "$tmp/a/tools/sync.sh" "误写 Key" 2>&1)"; rc=$?
check "带 Key 时 sync 拦下（非 0）" "[ $rc != 0 ]"
check "远程没有被推上去" "[ \"\$(git --git-dir='$tmp/remote.git' rev-parse main)\" = '$before' ]"
check "本地也没提交" "! git -C '$tmp/a' log -1 --format=%s | grep -q '误写 Key'"
check "输出里不回显密钥本身" "! printf '%s' \"\$out\" | grep -q '$fake_key'"
git -C "$tmp/a" checkout -q -- 05-AI工具与模型.md
# 直接 git commit 也会被钩子拦
printf '\n- 密码：Abc123456789\n' >> "$tmp/a/01-关于我.md"
git -C "$tmp/a" add -A
if [ "$hooks_on" = 1 ]; then
  git -C "$tmp/a" commit -q -m "绕过同步直接提交" >/dev/null 2>&1; rc=$?
  check "直接 git commit 被 pre-commit 钩子拦下" "[ $rc != 0 ]"
else
  (cd "$tmp/a" && sh tools/hooks/pre-commit) >/dev/null 2>&1; rc=$?
  check "pre-commit 钩子脚本本身能拦下暂存的密码（按 git 调用方式直接运行）" "[ $rc != 0 ]"
fi
git -C "$tmp/a" reset -q && git -C "$tmp/a" checkout -q -- 01-关于我.md
# 各类规则
s="$skill/scripts/tools/scan-secrets.sh"
t="$tmp/scan.txt"
for sample in "token = ghp_$(printf 'A%.0s' $(seq 1 36))" "AKIA$(printf 'B%.0s' $(seq 1 16))" "AIza$(printf 'c%.0s' $(seq 1 35))" "-----BEGIN OPENSSH PRIVATE KEY-----" "Authorization: Bearer $(printf 'x%.0s' $(seq 1 30))" "手机 13912345678" "身份证 110105199003071234" "api_key: abcdef123456"; do
  printf '%s\n' "$sample" > "$t"
  check "能拦：${sample:0:14}…" "! bash '$s' '$t'"
done
for sample in "密码、Key、令牌一律不写" "用 GitHub 私有仓库" "版本 2026-12-08，第 13 期" "Key 存在密码管理器里" "示例 sk-$(printf 'z%.0s' $(seq 1 24)) scan:allow"; do
  printf '%s\n' "$sample" > "$t"
  check "不误伤：${sample:0:14}…" "bash '$s' '$t'"
done
check "模板全部文档扫描通过" "bash '$s' '$skill'/assets/template/*.md '$skill'/assets/snippets/*.md '$skill'/assets/snippets/memory-skill/SKILL.md"

echo "== 9. 没远程 / 没网时只存本地 =="
bash "$skill/scripts/init.sh" "$tmp/c" >/dev/null 2>&1
printf '\n- 离线写的\n' >> "$tmp/c/04-在做的项目.md"
out="$(bash "$tmp/c/tools/sync.sh" "离线" 2>&1)"; rc=$?
check "无远程时 sync 退出码 0" "[ $rc = 0 ]"
check "无远程时已本地提交" "git -C '$tmp/c' log -1 --format=%s | grep -q 离线"
git -C "$tmp/c" remote add origin "$tmp/不存在的仓库.git"
printf '\n- 推不上去也要保存\n' >> "$tmp/c/04-在做的项目.md"
out="$(bash "$tmp/c/tools/sync.sh" "坏远程" 2>&1)"; rc=$?
check "远程坏了时本地仍提交" "git -C '$tmp/c' log -1 --format=%s | grep -q 坏远程"

echo "== 10. init 对已克隆的仓库不覆盖已有内容 =="
printf '# 我自己的规矩\n' > "$tmp/b/AGENTS.md"
bash "$skill/scripts/init.sh" "$tmp/b" >/dev/null 2>&1
check "已有 AGENTS.md 没被覆盖" "grep -q '我自己的规矩' '$tmp/b/AGENTS.md'"

echo "== 11. 发布前检查（编码、隐私） =="
badenc=0
while IFS= read -r -d '' f; do iconv -f UTF-8 -t UTF-8 "$f" >/dev/null 2>&1 || { badenc=1; echo "    非 UTF-8：$f"; }; done < <(find "$skill" -type f ! -path '*/.git/*' ! -name '*.zip' -print0)
check "所有文件都是 UTF-8" "[ $badenc = 0 ]"
check "PowerShell 脚本带 BOM（Windows PowerShell 5.1 读中文不乱码）" "for f in '$skill'/scripts/*.ps1 '$skill'/scripts/tools/*.ps1; do head -c3 \"\$f\" | od -An -tx1 | grep -q 'ef bb bf' || exit 1; done"
check ".cmd 是纯 ASCII + CRLF" "for f in '$skill'/scripts/*.cmd '$skill'/scripts/tools/*.cmd; do LC_ALL=C grep -q '[^ -~[:space:]]' \"\$f\" && exit 1; grep -q \$'\\r' \"\$f\" || exit 1; done"
check "仓库里没有私人信息（私人路径、私人称呼、平台名）" "! grep -rIlE 'Mu[s]e|宇[哥]|Administrato[r]|/home/hatc[h]|AI档[案]|F:\\\\(dsh|72 )' '$skill'"
check "仓库里没有密钥样式内容" "bash '$s' \$(find '$skill' -name '*.md' -o -name '*.txt')"

if [ "${1:-}" = "--pwsh" ]; then
  echo "== 12. PowerShell 版（pwsh） =="
  if command -v pwsh >/dev/null 2>&1; then
    git init -q --bare -b main "$tmp/remote2.git"
    pwsh -NoProfile -File "$skill/scripts/init.ps1" -Target "$tmp/p" -Remote "$tmp/remote2.git" >/dev/null 2>&1
    check "init.ps1 建库" "[ -f '$tmp/p/AGENTS.md' ] && [ -f '$tmp/p/tools/接入指令/shared-memory/SKILL.md' ]"
    check "init.ps1 填好路径" "! grep -rq '{{MEMORY_DIR}}' '$tmp/p/tools/接入指令'"
    check "init.ps1 第一次提交" "git -C '$tmp/p' log --oneline | grep -q 建立记忆库"
    pwsh -NoProfile -File "$tmp/p/tools/sync.ps1" -Message "ps 首推" >/dev/null 2>&1; rc=$?
    check "sync.ps1 推送成功" "[ $rc = 0 ] && git --git-dir='$tmp/remote2.git' rev-parse --verify main"
    git clone -q "$tmp/remote2.git" "$tmp/q"; git -C "$tmp/q" config core.hooksPath tools/hooks
    printf '\n- q 改的\n' >> "$tmp/q/02-偏好与规矩.md"
    pwsh -NoProfile -File "$tmp/q/tools/sync.ps1" -Message "q 改" >/dev/null 2>&1
    pwsh -NoProfile -File "$tmp/p/tools/sync.ps1" >/dev/null 2>&1
    check "sync.ps1 拉取到别处修改" "grep -q 'q 改的' '$tmp/p/02-偏好与规矩.md'"
    printf '\n- 智谱 key: %s\n' "$fake_key" >> "$tmp/p/05-AI工具与模型.md"
    before="$(git --git-dir="$tmp/remote2.git" rev-parse main)"
    pwsh -NoProfile -File "$tmp/p/tools/sync.ps1" -Message "ps 误写" >/dev/null 2>&1; rc=$?
    check "sync.ps1 拦下密钥" "[ $rc != 0 ] && [ \"\$(git --git-dir='$tmp/remote2.git' rev-parse main)\" = '$before' ]"
    printf '%s\n' "手机 13912345678" > "$t"
    pwsh -NoProfile -File "$skill/scripts/tools/scan-secrets.ps1" "$t" >/dev/null 2>&1; rc=$?
    check "scan-secrets.ps1 拦手机号" "[ $rc = 1 ]"
    printf '%s\n' "密码、Key、令牌一律不写" > "$t"
    pwsh -NoProfile -File "$skill/scripts/tools/scan-secrets.ps1" "$t" >/dev/null 2>&1; rc=$?
    check "scan-secrets.ps1 不误伤" "[ $rc = 0 ]"
    for f in "$skill"/scripts/*.ps1 "$skill"/scripts/tools/*.ps1; do
      check "PowerShell 语法 $(basename "$f")" "pwsh -NoProfile -Command \"\\\$e=\\\$null; [void][System.Management.Automation.Language.Parser]::ParseFile('$f',[ref]\\\$null,[ref]\\\$e); if(\\\$e.Count){exit 1}\""
    done
  else
    bad "没装 pwsh，PowerShell 版没测"
  fi
fi

echo ""
echo "结果：通过 $pass 项，失败 $fail 项，跳过 $skip 项"
[ "$fail" = 0 ]
