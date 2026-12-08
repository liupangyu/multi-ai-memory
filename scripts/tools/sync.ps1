# 记忆库同步（Windows）：加入改动 → 扫描敏感信息 → 本地提交 → 拉取最新（变基）→ 推送。
# 双击同目录的 sync.cmd 即可；AI 也可以运行：
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\sync.ps1 -Message "这次改了什么"
# 先在本地提交再拉取：就算拉取冲突、没网、推送失败，你的修改也已经安全存在本地提交里。
# 退出码：0 成功；1 被拦或环境问题；2 冲突；3 网络/权限问题（本地已保存）
param([string]$Message = '')
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$env:GIT_PAGER = 'cat'
$DOC = 'multi-ai-memory 技能里的 references'

function Say([string]$t) { Write-Output ("[记忆库] " + $t) }
function Fail([string]$t, [int]$code = 1) { Write-Output ("[记忆库][失败] " + $t); exit $code }
function Git-Ok { & git @args *> $null; return ($LASTEXITCODE -eq 0) }
function Git-Out { $o = & git @args 2>$null; if ($o) { return ($o | Out-String).Trim() } else { return '' } }

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $here
Set-Location -LiteralPath $repo

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Fail '没找到 git。先装 Git for Windows：https://git-scm.com/download/win ，装完重开窗口再试。'
}
if (-not (Git-Ok rev-parse --git-dir)) { Fail ("这个文件夹不是 git 仓库：{0}。先运行 init 脚本，或用 git clone 拉下来。" -f $repo) }
if (-not (Git-Out config user.name) -or -not (Git-Out config user.email)) {
  Fail ('git 还不知道你是谁。先在命令行运行一次：' + "`n" + '  git config --global user.name "你的名字"' + "`n" + '  git config --global user.email "你的GitHub邮箱"')
}

function In-Rebase {
  $a = Git-Out rev-parse --git-path rebase-merge
  $b = Git-Out rev-parse --git-path rebase-apply
  return ((Test-Path -LiteralPath $a) -or (Test-Path -LiteralPath $b))
}
if ((In-Rebase) -or (Test-Path -LiteralPath (Git-Out rev-parse --git-path MERGE_HEAD))) {
  Fail ("上一次同步留下了没解决的冲突。看 {0}/08-同步与冲突处理.md，或运行 git rebase --abort 回到冲突前。" -f $DOC)
}

if (-not $Message) { $Message = "同步：{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm'), $env:COMPUTERNAME }
$branch = Git-Out symbolic-ref --short HEAD
if (-not $branch) { $branch = 'main' }

# 1. 加入改动、扫描、本地提交
& git add -A
& git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
  $scanner = Join-Path $here 'scan-secrets.ps1'
  if (-not (Test-Path -LiteralPath $scanner)) { & git reset -q; Fail '找不到 tools\scan-secrets.ps1（可能被删了），为安全起见不提交。重新运行 init 脚本补回来。' }
  & $scanner -Staged
  if ($LASTEXITCODE -ne 0) {
    & git reset -q
    Fail '有疑似敏感信息，已撤回暂存，什么都没提交。改掉后再同步。'
  }
  # pre-commit 钩子会再扫一遍，双保险
  & git commit -q -m $Message
  if ($LASTEXITCODE -ne 0) { Fail '提交失败，看上面的报错。' }
  Say ("已在本地提交：" + $Message)
} else {
  Say '没有新改动。'
}

# 2. 没有远程就到此为止
if (-not (Git-Ok remote get-url origin)) {
  Say '没有设远程，只保存在本地。设远程：git remote add origin 你的仓库地址'
  exit 0
}

# 返回 'ok' / 'conflict' / 'fail'
function Pull-Rebase {
  if (-not (Git-Ok ls-remote --exit-code --heads origin $branch)) {
    & git ls-remote origin *> $null
    if ($LASTEXITCODE -eq 0) { return 'ok' }   # 远程还是空仓库
    return 'fail'
  }
  & git pull --rebase -q origin $branch
  if ($LASTEXITCODE -eq 0) { return 'ok' }
  if (In-Rebase) { & git rebase --abort *> $null; return 'conflict' }
  return 'fail'
}
$conflictMsg = "和别处的修改冲突了（同一个文件的同一段被两边改了）。已经退回到拉取前，你的修改在本地提交里，一个字没丢。看 $DOC/08-同步与冲突处理.md 的「冲突了怎么办」。"
$netMsg = "拉取失败（多半是没网、没登录 GitHub 或没权限）。修改已在本地提交保存，下次同步会一起推上去。看 $DOC/12-常见报错.md。"

# 3. 拉取最新
Say '拉取最新…'
$r = Pull-Rebase
if ($r -eq 'conflict') { Fail $conflictMsg 2 }
if ($r -eq 'fail') { Fail $netMsg 3 }

# 4. 推送
if (Git-Ok rev-parse --verify -q "origin/$branch") {
  if ((Git-Out rev-list --count "origin/$branch..HEAD") -eq '0') { Say '已经是最新，不用推送。'; exit 0 }
}
Say '推送到 GitHub…'
$err = (& git push -q -u origin $branch 2>&1 | Out-String)
if ($LASTEXITCODE -eq 0) { Say '同步完成。'; exit 0 }
if ($err -match 'rejected|fetch first|non-fast-forward') {
  Say '远程刚有别的 AI 推了新的，再拉一次…'
  $r = Pull-Rebase
  if ($r -eq 'conflict') { Fail $conflictMsg 2 }
  if ($r -eq 'fail') { Fail $netMsg 3 }
  & git push -q -u origin $branch
  if ($LASTEXITCODE -eq 0) { Say '同步完成。'; exit 0 }
  Fail ("重试后还是推不上去，修改已在本地提交保存。看 {0}/08-同步与冲突处理.md。" -f $DOC) 3
}
Write-Output $err
Fail ("推送失败（多半是没网、没登录 GitHub 或没权限）。修改已在本地提交保存，下次同步会一起推上去。看 {0}/12-常见报错.md。" -f $DOC) 3
