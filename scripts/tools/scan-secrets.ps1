# 敏感信息扫描（Windows PowerShell 5.1 / PowerShell 7 通用）
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\scan-secrets.ps1 -Staged
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\scan-secrets.ps1 -All
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\scan-secrets.ps1 文件1 文件2
# 命中返回 1；没命中返回 0。确实不是敏感值的行，行末加 scan:allow 放行。
param(
  [switch]$Staged,
  [switch]$All,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Files
)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$env:GIT_PAGER = 'cat'

$Rules = @(
  @{ d = 'OpenAI/DeepSeek 等 sk- 开头的 Key'; r = 'sk-[A-Za-z0-9_-]{20,}' },
  @{ d = 'GitHub 令牌'; r = '(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}' },
  @{ d = 'AWS 访问密钥'; r = 'AKIA[0-9A-Z]{16}' },
  @{ d = 'Google API Key'; r = 'AIza[0-9A-Za-z_-]{35}' },
  @{ d = 'Slack 令牌'; r = 'xox[abprs]-[A-Za-z0-9-]{10,}' },
  @{ d = '私钥文件内容'; r = '-----BEGIN [A-Z ]*PRIVATE KEY-----' },
  @{ d = 'Bearer 令牌'; r = 'bearer\s+[A-Za-z0-9._~+/-]{20,}' },
  @{ d = '带值的密码/密钥/令牌字段'; r = '(password|passwd|pwd|api[_-]?key|secret|token|access[_-]?key|密码|密钥|令牌|口令)["'']?\s*[:=：]\s*["'']?[^\s"''<>*]{6,}' },
  @{ d = '中国大陆手机号'; r = '(^|[^0-9])1[3-9][0-9]{9}([^0-9]|$)' },
  @{ d = '18 位身份证号'; r = '(^|[^0-9])[1-9][0-9]{5}(19|20)[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])[0-9]{3}[0-9Xx]([^0-9]|$)' }
)

$script:hits = 0
function Test-Line([string]$loc, [string]$text) {
  if ($text -like '*scan:allow*') { return }
  foreach ($rule in $Rules) {
    if ([regex]::IsMatch($text, $rule.r, 'IgnoreCase')) {
      $script:hits++
      Write-Output ("  [拦截] {0}  —— {1}" -f $loc, $rule.d)
      return
    }
  }
}

function Invoke-GitUtf8([string[]]$GitArgs) {
  # 让 git 输出按 UTF-8 解码，避免中文文件名和内容乱码
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = 'git'
  $psi.Arguments = ($GitArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $psi.UseShellExecute = $false
  $psi.WorkingDirectory = (Get-Location).ProviderPath   # 跟随当前所在目录，否则会在启动目录里跑 git
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($psi)
  $out = $p.StandardOutput.ReadToEnd()
  $null = $p.StandardError.ReadToEnd()
  $p.WaitForExit()
  return $out
}

function Scan-File([string]$path, [string]$label) {
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return }
  $n = 0
  foreach ($line in [System.IO.File]::ReadAllLines((Resolve-Path -LiteralPath $path).Path, [System.Text.Encoding]::UTF8)) {
    $n++
    Test-Line ("{0}:{1}" -f $label, $n) $line
  }
}

if ($Staged -or (-not $All -and -not $Files)) {
  $diff = Invoke-GitUtf8 @('-c', 'core.quotepath=off', 'diff', '--cached', '-U0', '--no-color', '--diff-filter=ACMR')
  $file = ''; $line = 0
  foreach ($l in ($diff -split "`n")) {
    $l = $l.TrimEnd("`r")
    if ($l.StartsWith('+++ b/')) { $file = $l.Substring(6); continue }
    if ($l.StartsWith('@@')) {
      $m = [regex]::Match($l, '\+(\d+)')
      if ($m.Success) { $line = [int]$m.Groups[1].Value - 1 }
      continue
    }
    if ($l.StartsWith('+') -and -not $l.StartsWith('+++')) {
      $line++
      Test-Line ("{0}:{1}" -f $file, $line) $l.Substring(1)
    }
  }
}
elseif ($All) {
  $list = Invoke-GitUtf8 @('-c', 'core.quotepath=off', 'ls-files')
  foreach ($f in ($list -split "`n")) {
    $f = $f.Trim()
    if ($f -match '\.(md|txt|mdc)$') { Scan-File $f $f }
  }
}
else {
  foreach ($f in $Files) { Scan-File $f $f }
}

if ($script:hits -gt 0) {
  Write-Output ''
  Write-Output ("发现 {0} 处疑似敏感信息，已拦下，这次不提交。" -f $script:hits)
  Write-Output '处理办法：把上面这些行里的密码/Key/令牌/手机号/身份证号删掉或换成「（不记录）」，再重新同步。'
  Write-Output '如果确定不是真的敏感值（比如教程里的假例子），在那一行末尾加  scan:allow  。'
  exit 1
}
exit 0
