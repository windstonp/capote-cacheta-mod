# Q9: captura a janela do jogo a cada -Ms por -Count quadros em tools/shots/<Prefix>_NN.png
param([string]$Prefix = 'burst', [int]$Count = 40, [int]$Ms = 500, [int]$Width = 800)
Add-Type -AssemblyName System.Drawing
if (-not ('PW4' -as [type])) { Add-Type @"
using System; using System.Runtime.InteropServices;
public class PW4 { [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r); }
"@ }
$p = Get-Process -Name 'Capote-Win64-Shipping' | Select-Object -First 1
$dir = Join-Path (Split-Path $PSScriptRoot) "shots"
for ($i = 0; $i -lt $Count; $i++) {
  $t0 = Get-Date
  $r = New-Object PW4+RECT; [PW4]::GetClientRect($p.MainWindowHandle, [ref]$r) | Out-Null
  $w = $r.R - $r.L; $h = $r.B - $r.T
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp); $hdc = $g.GetHdc()
  [PW4]::PrintWindow($p.MainWindowHandle, $hdc, 3) | Out-Null; $g.ReleaseHdc($hdc)
  $small = New-Object System.Drawing.Bitmap $bmp, $Width, ([int]($h * $Width / $w))
  $small.Save((Join-Path $dir ("{0}_{1:D2}.png" -f $Prefix, $i)), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose(); $small.Dispose()
  $el = ((Get-Date) - $t0).TotalMilliseconds; if ($el -lt $Ms) { Start-Sleep -Milliseconds ($Ms - $el) }
}
"$Count quadros"
