param(
  [string]$Exe = 'E:\POBR\PobRemote_M\build\windows\x64\runner\Debug\pob_remote_m.exe',
  [string]$Out = 'E:\POBR\packages\pobr_ui\tool\preview_mobile_screen.png'
)
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class PobrCap2 {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT rect, int size);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
$process = Start-Process -FilePath $Exe -PassThru
try {
  Start-Sleep -Seconds 7
  $process.Refresh()
  $handle = $process.MainWindowHandle
  [void][PobrCap2]::SetForegroundWindow($handle)
  Start-Sleep -Milliseconds 900
  $rect = New-Object PobrCap2+RECT
  [void][PobrCap2]::DwmGetWindowAttribute($handle, 9, [ref]$rect, 16)
  $width = $rect.Right - $rect.Left
  $height = $rect.Bottom - $rect.Top
  $bitmap = New-Object System.Drawing.Bitmap($width, $height)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $bitmap.Size)
  $bitmap.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $bitmap.Dispose()
  Write-Output ("rect=" + $rect.Left + "," + $rect.Top + " " + $width + "x" + $height)
  Write-Output ('saved ' + $Out)
}
finally { if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force } }
