$ErrorActionPreference = 'Continue'
$log = "E:\POBR\_hyperv_enable.log"
"=== 开始启用 Hyper-V 相关功能 $(Get-Date) ===" | Out-File $log -Encoding UTF8

$feats = @(
  'Microsoft-Hyper-V-All',
  'HypervisorPlatform',
  'VirtualMachinePlatform'
)

foreach ($f in $feats) {
    $r = & dism.exe /online /enable-feature /featurename:$f /all /norestart 2>&1
    $code = $LASTEXITCODE
    "--- $f : exit=$code ---" | Out-File $log -Append -Encoding UTF8
    $r | Out-File $log -Append -Encoding UTF8
}

"=== 设置 hypervisorlaunchtype=auto ===" | Out-File $log -Append -Encoding UTF8
$b = & bcdedit /set hypervisorlaunchtype auto 2>&1
"bcdedit exit=$LASTEXITCODE" | Out-File $log -Append -Encoding UTF8
$b | Out-File $log -Append -Encoding UTF8

"=== 完成 $(Get-Date) ===" | Out-File $log -Append -Encoding UTF8
