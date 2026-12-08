# 一键建好记忆库（Windows）
# 用法（双击 init.cmd 会一步步问你）：
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\init.ps1 -Target "D:\AI记忆库" -Remote "https://github.com/你的用户名/my-ai-memory.git"
# 做的事和 init.sh 一样：建文件夹/git 仓库 → 拷模板（不覆盖）→ 拷 tools 和接入指令 → 启用钩子、设远程 → 第一次本地提交。
param([string]$Target = '', [string]$Remote = '')
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

function Say([string]$t) { Write-Output ("[记忆库] " + $t) }
function Fail([string]$t) { Write-Output ("[失败] " + $t); exit 1 }
function Git-Out { $o = & git @args 2>$null; if ($o) { return ($o | Out-String).Trim() } else { return '' } }
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Fail '没找到 git。先装 Git for Windows：https://git-scm.com/download/win ，装完重开窗口再试。'
}
if (-not $Target) { $Target = Read-Host '记忆库放在哪个文件夹？（例如 D:\AI记忆库，别放在 C 盘桌面这种会被同步盘接管的地方）' }
if (-not $Target) { Fail '没有填文件夹。' }
if (-not $Remote) { $Remote = Read-Host 'GitHub 私有仓库地址？（没有就直接回车，以后再设）' }

$skill = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not (Test-Path -LiteralPath $Target)) { New-Item -ItemType Directory -Path $Target -Force | Out-Null }
$Target = (Resolve-Path -LiteralPath $Target).Path
Set-Location -LiteralPath $Target

if (-not (Test-Path -LiteralPath (Join-Path $Target '.git'))) {
  & git init -q -b main 2>$null
  if ($LASTEXITCODE -ne 0) { & git init -q; & git symbolic-ref HEAD refs/heads/main }
  Say ("已在 {0} 新建 git 仓库" -f $Target)
} else {
  Say ("{0} 已经是 git 仓库，直接使用" -f $Target)
}

# 2. 模板（不覆盖）
$copied = 0
Get-ChildItem -LiteralPath (Join-Path $skill 'assets/template') -Force | ForEach-Object {
  $dest = Join-Path $Target $_.Name
  if (-not (Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse; $copied++ }
}
Say ("拷入模板文件 {0} 个（已存在的没动）" -f $copied)

# 3. tools
$tools = Join-Path $Target 'tools'
New-Item -ItemType Directory -Path (Join-Path $tools 'hooks') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $tools '接入指令/shared-memory') -Force | Out-Null
foreach ($n in @('sync.sh', 'sync.ps1', 'sync.cmd', 'scan-secrets.sh', 'scan-secrets.ps1')) {
  Copy-Item -LiteralPath (Join-Path $skill "scripts/tools/$n") -Destination $tools -Force
}
Copy-Item -LiteralPath (Join-Path $skill 'scripts/tools/hooks/pre-commit') -Destination (Join-Path $tools 'hooks') -Force

$memPath = $Target -replace '\\', '/'
function Fill([string]$src, [string]$dst) {
  $text = [System.IO.File]::ReadAllText($src, [System.Text.Encoding]::UTF8)
  [System.IO.File]::WriteAllText($dst, $text.Replace('{{MEMORY_DIR}}', $memPath), $Utf8NoBom)
}
Get-ChildItem -LiteralPath (Join-Path $skill 'assets/snippets') -Filter '*.md' | ForEach-Object {
  Fill $_.FullName (Join-Path $tools ('接入指令/' + $_.Name))
}
Fill (Join-Path $skill 'assets/snippets/memory-skill/SKILL.md') (Join-Path $tools '接入指令/shared-memory/SKILL.md')
Say ("各 AI 接入指令已生成：tools\接入指令\（路径已填成 {0}）" -f $memPath)

# 首次：填 03 和更新日志
$f03 = Join-Path $Target '03-电脑与设备.md'
if (Test-Path -LiteralPath $f03) {
  $t = [System.IO.File]::ReadAllText($f03, [System.Text.Encoding]::UTF8)
  if ($t.Contains('（init 脚本会填）')) { [System.IO.File]::WriteAllText($f03, $t.Replace('（init 脚本会填）', $memPath), $Utf8NoBom) }
}
$flog = Join-Path $Target '更新日志.md'
if (Test-Path -LiteralPath $flog) {
  $t = [System.IO.File]::ReadAllText($flog, [System.Text.Encoding]::UTF8)
  $line = '- {0} — init 脚本 — 建立记忆库：总规矩 AGENTS.md、01–06 六份文档、同步脚本和敏感信息扫描。' -f (Get-Date -Format 'yyyy-MM-dd')
  if ($t.Contains('- （init 脚本会在这里写第一行）')) { [System.IO.File]::WriteAllText($flog, $t.Replace('- （init 脚本会在这里写第一行）', $line), $Utf8NoBom) }
}

# 4. 钩子和远程
& git config core.hooksPath tools/hooks
& git config core.quotepath off
if ($Remote) {
  $old = Git-Out remote get-url origin
  if ($old) { Say ("已有 origin：{0}，没改。" -f $old) }
  else { & git remote add origin $Remote; Say ("远程已设为：" + $Remote) }
}

# 5. 第一次提交
if (-not (Git-Out config user.name) -or -not (Git-Out config user.email)) {
  Say 'git 还不知道你是谁，先运行：'
  Write-Output '  git config --global user.name "你的名字"'
  Write-Output '  git config --global user.email "你的GitHub邮箱"'
  Write-Output ('然后双击 {0}\tools\sync.cmd' -f $Target)
  exit 0
}
& git add -A
& git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
  & git commit -q -m '建立记忆库（multi-ai-memory 模板）'
  if ($LASTEXITCODE -ne 0) { Fail '第一次提交没成功，看上面的提示。' }
  Say '已做第一次本地提交。'
} else { Say '没有需要提交的新文件。' }
Write-Output ''
Write-Output '下一步：'
Write-Output '  1. 把 01–06 文档按自己的情况填一填（也可以让 AI 边聊边帮你填）'
Write-Output ('  2. 推到 GitHub：双击 {0}\tools\sync.cmd' -f $Target)
Write-Output '  3. 按 tools\接入指令\ 里的说明，给每个 AI 加上「开工先读记忆库」'
exit 0
