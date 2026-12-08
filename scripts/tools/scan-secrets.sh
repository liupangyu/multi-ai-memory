#!/usr/bin/env bash
# 敏感信息扫描：提交前检查有没有把密码、Key、令牌、私钥、手机号、身份证号写进记忆库。
# 用法：
#   bash tools/scan-secrets.sh --staged        只扫这次要提交的新增行（同步脚本和 pre-commit 钩子用这个）
#   bash tools/scan-secrets.sh 文件1 文件2 …    扫指定文件全文
#   bash tools/scan-secrets.sh --all           扫仓库里所有已跟踪的 .md/.txt 文件
# 命中返回 1 并列出位置；没命中返回 0。
# 确实不是敏感值（例如教程里的假例子）时，在同一行末尾加上  scan:allow  就会放行。
set -u
export LC_ALL="${LC_ALL:-C.UTF-8}"

# 每条规则：说明|正则（grep -E，不区分大小写）
RULES=(
  "OpenAI/DeepSeek 等 sk- 开头的 Key|sk-[A-Za-z0-9_-]{20,}"
  "GitHub 令牌|(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}"
  "AWS 访问密钥|AKIA[0-9A-Z]{16}"
  "Google API Key|AIza[0-9A-Za-z_-]{35}"
  "Slack 令牌|xox[abprs]-[A-Za-z0-9-]{10,}"
  "私钥文件内容|-----BEGIN [A-Z ]*PRIVATE KEY-----"
  "Bearer 令牌|bearer[[:space:]]+[A-Za-z0-9._~+/-]{20,}"
  "带值的密码/密钥/令牌字段|(password|passwd|pwd|api[_-]?key|secret|token|access[_-]?key|密码|密钥|令牌|口令)[\"']?[[:space:]]*[:=：][[:space:]]*[\"']?[^[:space:]\"'<>*]{6,}"
  "中国大陆手机号|(^|[^0-9])1[3-9][0-9]{9}([^0-9]|$)"
  "18 位身份证号|(^|[^0-9])[1-9][0-9]{5}(19|20)[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])[0-9]{3}[0-9Xx]([^0-9]|$)"
)

hits=0
report() { # $1=位置 $2=说明 $3=内容
  hits=$((hits+1))
  # 只报位置和类型，不把疑似密钥本身再打印一遍
  echo "  [拦截] $1  —— $2"
}

scan_stream() { # 从 stdin 读 "位置<TAB>内容"；每条规则只调用一次 grep，Windows 上也快
  local tmpf rule desc re n loc
  tmpf="$(mktemp)"
  grep -v 'scan:allow' > "$tmpf"
  declare -A seen=()
  for rule in "${RULES[@]}"; do
    desc="${rule%%|*}"; re="${rule#*|}"
    while IFS= read -r n; do
      [ -n "${seen[$n]:-}" ] && continue
      seen[$n]=1
      loc="$(sed -n "${n}p" "$tmpf" | cut -f1)"
      report "$loc" "$desc"
    done < <(cut -f2- "$tmpf" | grep -Ein -- "$re" | cut -d: -f1)
  done
  rm -f "$tmpf"
}

staged_lines() {
  # 输出：文件:行号<TAB>新增行内容
  git -c core.quotepath=off diff --cached -U0 --no-color --diff-filter=ACMR | awk '
    /^\+\+\+ b\// { file=substr($0,7); next }
    /^@@/ { s=$3; sub(/^\+/,"",s); split(s,a,","); line=a[1]-1; next }
    /^\+/ && !/^\+\+\+/ { line++; printf "%s:%d\t%s\n", file, line, substr($0,2); next }
  '
}

file_lines() {
  local f
  for f in "$@"; do
    [ -f "$f" ] || continue
    awk -v F="$f" '{ printf "%s:%d\t%s\n", F, NR, $0 }' "$f"
  done
}

mode="${1:---staged}"
case "$mode" in
  --staged)
    git rev-parse --git-dir >/dev/null 2>&1 || { echo "不在 git 仓库里，无法扫描暂存区"; exit 2; }
    scan_stream < <(staged_lines) ;;
  --all)
    git rev-parse --git-dir >/dev/null 2>&1 || { echo "不在 git 仓库里"; exit 2; }
    mapfile -t files < <(git -c core.quotepath=off ls-files -- '*.md' '*.txt' '*.mdc')
    scan_stream < <(file_lines "${files[@]}") ;;
  -h|--help)
    sed -n '2,9p' "$0"; exit 0 ;;
  *)
    scan_stream < <(file_lines "$@") ;;
esac

if [ "$hits" -gt 0 ]; then
  echo ""
  echo "发现 $hits 处疑似敏感信息，已拦下，这次不提交。"
  echo "处理办法：把上面这些行里的密码/Key/令牌/手机号/身份证号删掉或换成「（不记录）」，再重新同步。"
  echo "如果确定不是真的敏感值（比如教程里的假例子），在那一行末尾加  scan:allow  。"
  exit 1
fi
exit 0
