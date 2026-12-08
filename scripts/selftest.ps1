# Windows 自测：在临时目录用本地「裸仓库」模拟 GitHub，真跑 init → 改 → 同步 → 克隆 → 拦截。
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File scripts\selftest.ps1
# 不联网、不碰你的真实仓库，跑完自动删除临时目录。需要已安装 Git for Windows。
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$skill = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('mam-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
$script:pass = 0; $script:fail = 0
function Check([string]$name, [bool]$cond) {
  if ($cond) { $script:pass++; Write-Output ("  OK  " + $name) } else { $script:fail++; Write-Output ("  NG  " + $name) }
}
$psExe = (Get-Process -Id $PID).Path
function Run-Ps([string]$file, [string[]]$a) { & $psExe -NoProfile -ExecutionPolicy Bypass -File $file @a *> $null; return $LASTEXITCODE }
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
function Add-Line([string]$f, [string]$t) { [System.IO.File]::AppendAllText($f, "`n" + $t + "`n", $Utf8NoBom) }
function Has([string]$f, [string]$t) { return ([System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)).Contains($t) }

$env:GIT_CONFIG_GLOBAL = Join-Path $tmp 'gitconfig'
& git config --global user.name selftest
& git config --global user.email selftest@example.com
try {
  Write-Output '== 语法 =='
  foreach ($f in (Get-ChildItem -LiteralPath (Join-Path $skill 'scripts') -Recurse -Filter '*.ps1')) {
    $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    Check ("语法 " + $f.Name) ($errs.Count -eq 0)
  }

  Write-Output '== init + 首次推送 =='
  $remote = Join-Path $tmp 'remote.git'
  & git init -q --bare -b main $remote
  $a = Join-Path $tmp 'a'
  $rc = Run-Ps (Join-Path $skill 'scripts/init.ps1') @('-Target', $a, '-Remote', $remote)
  Check 'init.ps1 成功' ($rc -eq 0 -and (Test-Path (Join-Path $a 'AGENTS.md')))
  Check '接入指令已填路径' (-not (Has (Join-Path $a 'tools/接入指令/shared-memory/SKILL.md') '{{MEMORY_DIR}}'))
  $rc = Run-Ps (Join-Path $a 'tools/sync.ps1') @('-Message', '首推')
  Check 'sync.ps1 首次推送' ($rc -eq 0)

  Write-Output '== 克隆、改、互相同步 =='
  $b = Join-Path $tmp 'b'
  & git clone -q $remote $b 2>$null
  Check '克隆后有 AGENTS.md' (Test-Path (Join-Path $b 'AGENTS.md'))
  Add-Line (Join-Path $b '02-偏好与规矩.md') '- B 加的偏好'
  $rc = Run-Ps (Join-Path $b 'tools/sync.ps1') @('-Message', 'B 改')
  Check 'B 同步成功' ($rc -eq 0)
  $rc = Run-Ps (Join-Path $a 'tools/sync.ps1') @()
  Check 'A 拿到 B 的修改' ($rc -eq 0 -and (Has (Join-Path $a '02-偏好与规矩.md') 'B 加的偏好'))

  Write-Output '== 敏感信息拦截 =='
  $before = (& git --git-dir=$remote rev-parse main | Out-String).Trim()
  Add-Line (Join-Path $a '05-AI工具与模型.md') ('- 某平台 key: sk-' + ('a' * 32))
  $rc = Run-Ps (Join-Path $a 'tools/sync.ps1') @('-Message', '误写')
  $after = (& git --git-dir=$remote rev-parse main | Out-String).Trim()
  Check '带 Key 被拦下' ($rc -ne 0)
  Check '远程没被推上去' ($before -eq $after)
  $t = Join-Path $tmp 'scan.txt'
  [System.IO.File]::WriteAllText($t, "密码、Key、令牌一律不写`n", $Utf8NoBom)
  Check '正常文字不误伤' ((Run-Ps (Join-Path $skill 'scripts/tools/scan-secrets.ps1') @($t)) -eq 0)
}
finally {
  Set-Location -LiteralPath ([System.IO.Path]::GetTempPath())
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Output ''
Write-Output ("结果：通过 {0} 项，失败 {1} 项" -f $script:pass, $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
