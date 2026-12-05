# 生成 packages/pobr_ui/lib/src/uu/uu_keyboard_layout.dart
# 数据来源：E:\POBR\_src\uu449\assets\fullkeyboard\*.json（UU 远程 v4.49.0 APK）
$ErrorActionPreference = 'Stop'
$root = 'E:\POBR\_src\uu449\assets\fullkeyboard'
$out = 'E:\POBR\packages\pobr_ui\lib\src\uu\uu_keyboard_layout.dart'

function Emit-Set($constName, $path) {
  $j = Get-Content $path -Raw | ConvertFrom-Json
  $lines = New-Object System.Collections.Generic.List[string]
  $lines.Add("const List<UuKeyRow> $constName = <UuKeyRow>[")
  foreach ($r in $j.keyRowList) {
    $lines.Add("  UuKeyRow(")
    $lines.Add("    height: $([double]$r.height),")
    $lines.Add("    topMargin: $([double]$r.topMargin),")
    $lines.Add("    keys: <UuKeySpec>[")
    foreach ($k in $r.keyItemList) {
      $dn = ([string]$k.displayName) -replace "`r?`n", ' ' -replace "'", "\'"
      $w = [math]::Round([double]$k.width, 4)
      $sm = [math]::Round([double]$k.startMargin, 4)
      $kc = [int]$k.keyCode
      $lines.Add("      UuKeySpec(androidCode: $kc, label: '$dn', width: $w, startMargin: $sm),")
    }
    $lines.Add("    ],")
    $lines.Add("  ),")
  }
  $lines.Add("];")
  return ($lines -join "`n")
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("// GENERATED from E:\POBR\_src\uu449\assets\fullkeyboard\*.json (UU v4.49.0 APK).")
[void]$sb.AppendLine("// Do not hand-edit: regenerate with tools/gen_uu_keyboard.ps1.")
[void]$sb.AppendLine("")
[void]$sb.AppendLine((Get-Content 'E:\POBR\tools\uu_keyboard_header.dart' -Raw))
[void]$sb.AppendLine((Emit-Set 'kUuFullKeyboardMain' (Join-Path $root 'win_full_keyboard_main.json')))
[void]$sb.AppendLine("")
[void]$sb.AppendLine((Emit-Set 'kUuFullKeyboardFunc' (Join-Path $root 'full_keyboard_func.json')))
[void]$sb.AppendLine("")
[void]$sb.AppendLine((Emit-Set 'kUuFullKeyboardNum' (Join-Path $root 'full_keyboard_num.json')))
[void]$sb.AppendLine("")
[void]$sb.AppendLine("/// 键数统计（测试用）：主键区 / 功能键 / 小键盘。")
[void]$sb.AppendLine("int uuKeyCount(List<UuKeyRow> rows) =>")
[void]$sb.AppendLine("    rows.fold<int>(0, (int sum, UuKeyRow row) => sum + row.keys.length);")
$sb.ToString() | Set-Content $out -Encoding UTF8
Write-Output "written $out"

