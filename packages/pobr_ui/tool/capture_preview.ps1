param(
  [string]$Exe = 'E:\POBR\PobRemote_C\build\windows\x64\runner\Debug\pob_remote_c.exe',
  [string]$Out = 'E:\POBR\packages\pobr_ui\tool\preview_desktop.png',
  [int]$WaitSeconds = 8
)

Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class PobrWin32b {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hWnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT point);
}
"@

$process = Start-Process -FilePath $Exe -PassThru
try {
  Start-Sleep -Seconds $WaitSeconds
  $process.Refresh()
  $handle = $process.MainWindowHandle
  if ($handle -eq [IntPtr]::Zero) { throw 'window handle not found' }
  [void][PobrWin32b]::SetForegroundWindow($handle)
  Start-Sleep -Milliseconds 700

  $rect = New-Object PobrWin32b+RECT
  [void][PobrWin32b]::GetClientRect($handle, [ref]$rect)
  $width = $rect.Right - $rect.Left
  $height = $rect.Bottom - $rect.Top
  Write-Output ("client=" + $width + "x" + $height)

  $bitmap = New-Object System.Drawing.Bitmap($width, $height)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $hdc = $graphics.GetHdc()
  $ok = [PobrWin32b]::PrintWindow($handle, $hdc, 2)
  $graphics.ReleaseHdc($hdc)
  if (-not $ok) {
    $point = New-Object PobrWin32b+POINT
    [void][PobrWin32b]::ClientToScreen($handle, [ref]$point)
    $graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)
  }
  $bitmap.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $bitmap.Dispose()
  Write-Output ('saved ' + $Out + ' printWindow=' + $ok)
}
finally {
  if ($process -and -not $process.HasExited) { Stop-Process -Id $process.Id -Force }
}
