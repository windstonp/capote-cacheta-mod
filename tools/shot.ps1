# Captura a janela do jogo (PrintWindow, funciona com o terminal por cima) em tools/shots/<Name>.png
param([string]$Name = 'shot', [int]$Width = 1600)
Add-Type -AssemblyName System.Drawing
if (-not ('PW3' -as [type])) { Add-Type @"
using System; using System.Runtime.InteropServices;
public class PW3 { [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r); }
"@ }
$p = Get-Process -Name 'Capote-Win64-Shipping' | Select-Object -First 1
$r = New-Object PW3+RECT; [PW3]::GetClientRect($p.MainWindowHandle, [ref]$r) | Out-Null
$w = $r.R - $r.L; $h = $r.B - $r.T
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp); $hdc = $g.GetHdc()
[PW3]::PrintWindow($p.MainWindowHandle, $hdc, 3) | Out-Null; $g.ReleaseHdc($hdc)
$small = New-Object System.Drawing.Bitmap $bmp, $Width, ([int]($h * $Width / $w))
$dir = Join-Path $PSScriptRoot "shots"; New-Item -ItemType Directory -Force $dir | Out-Null
$out = Join-Path $dir "$Name.png"
$small.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $out
