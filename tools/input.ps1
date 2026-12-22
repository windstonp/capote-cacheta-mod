# Teclas, cliques e arrastos REAIS na janela do jogo; o cursor volta ao lugar no fim.
# Antes de usar: confira se o usuário não está usando o PC (plano da fase 2, Global Constraints).
#   powershell -File tools/input.ps1 -Action idle   (segundos desde a última tecla/mouse de qualquer um)
#   powershell -File tools/input.ps1 -Action info
#   powershell -File tools/input.ps1 -Action key -Key Space [-Mod Shift]
#   powershell -File tools/input.ps1 -Action type -Key abc123   (letras minúsculas e números)
#   powershell -File tools/input.ps1 -Action click -X 1280 -Y 720
#   powershell -File tools/input.ps1 -Action drag -X 1200 -Y 1300 -X2 1400 -Y2 1300
#   powershell -File tools/input.ps1 -Action down|move|up -X .. -Y ..   (passos de um arrasto)
# X/Y são pixels do viewport (cliente da janela).
param([string]$Action, [int]$X = 0, [int]$Y = 0, [int]$X2 = 0, [int]$Y2 = 0, [string]$Key = "", [string]$Mod = "")
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Inp {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, int dx, int dy, uint data, UIntPtr extra);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint mapType);
  [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LASTINPUT li);
  [DllImport("kernel32.dll")] public static extern uint GetTickCount();
  public struct LASTINPUT { public uint cbSize; public uint dwTime; }
  public struct POINT { public int X; public int Y; }
  public struct RECT { public int L; public int T; public int R; public int B; }
}
"@
$p = Get-Process -Name "Capote-Win64-Shipping" -ErrorAction SilentlyContinue | Select-Object -First 1
$h = if ($p) { $p.MainWindowHandle } else { [IntPtr]::Zero }
# Sem a janela do jogo, só "idle" roda: um clique ou tecla iria para a janela de outra pessoa.
if ($Action -ne "idle" -and $h -eq [IntPtr]::Zero) { "RECUSADO: o jogo não está aberto"; exit 2 }
# Se o jogo não ficar em primeiro plano, nada é enviado.
function Focus-Game {
  [Inp]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Milliseconds 300
  if ([Inp]::GetForegroundWindow() -ne $h) { "RECUSADO: o jogo não ficou em primeiro plano"; exit 3 }
}
$vk = @{ F10 = 0x79; A = 0x41; D = 0x44; B = 0x42; Esc = 0x1B; Enter = 0x0D; E = 0x45; Space = 0x20; Left = 0x25; Up = 0x26; Right = 0x27; Down = 0x28; Shift = 0xA0 }
$extended = @("Left", "Up", "Right", "Down")
function Send-Key([string]$name, [bool]$down) {
  $v = [byte]$vk[$name]; $sc = [byte][Inp]::MapVirtualKey($v, 0)
  $flags = 0; if ($extended -contains $name) { $flags = 1 }
  if (-not $down) { $flags = $flags -bor 2 }
  [Inp]::keybd_event($v, $sc, $flags, [UIntPtr]::Zero)
}
function To-Screen([int]$cx, [int]$cy) {
  $o = New-Object Inp+POINT; [Inp]::ClientToScreen($h, [ref]$o) | Out-Null
  return @(($o.X + $cx), ($o.Y + $cy))
}
switch ($Action) {
  "idle" {
    $li = New-Object Inp+LASTINPUT; $li.cbSize = 8; [Inp]::GetLastInputInfo([ref]$li) | Out-Null
    "ocioso $([int](([Inp]::GetTickCount() - $li.dwTime) / 1000)) s; jogo em primeiro plano=$([Inp]::GetForegroundWindow() -eq $h)"
  }
  "info" {
    $o = New-Object Inp+POINT; [Inp]::ClientToScreen($h, [ref]$o) | Out-Null
    $r = New-Object Inp+RECT; [Inp]::GetClientRect($h, [ref]$r) | Out-Null
    "origem $($o.X),$($o.Y) cliente $($r.R)x$($r.B) foreground=$([Inp]::GetForegroundWindow() -eq $h)"
  }
  "key" {
    Focus-Game
    if ($Mod) { Send-Key $Mod $true; Start-Sleep -Milliseconds 60 }
    Send-Key $Key $true; Start-Sleep -Milliseconds 120; Send-Key $Key $false
    if ($Mod) { Start-Sleep -Milliseconds 60; Send-Key $Mod $false }
    "tecla $Mod $Key"
  }
  "click" {
    $old = New-Object Inp+POINT; [Inp]::GetCursorPos([ref]$old) | Out-Null
    Focus-Game
    $s = To-Screen $X $Y
    [Inp]::SetCursorPos($s[0], $s[1]) | Out-Null; Start-Sleep -Milliseconds 150
    [Inp]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100
    [Inp]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 250
    [Inp]::SetCursorPos($old.X, $old.Y) | Out-Null
    "clique em $X,$Y (cursor devolvido)"
  }
  "drag" {
    $old = New-Object Inp+POINT; [Inp]::GetCursorPos([ref]$old) | Out-Null
    Focus-Game
    $a = To-Screen $X $Y; $b = To-Screen $X2 $Y2
    [Inp]::SetCursorPos($a[0], $a[1]) | Out-Null; Start-Sleep -Milliseconds 150
    [Inp]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 150
    for ($i = 1; $i -le 10; $i++) {
      [Inp]::SetCursorPos([int]($a[0] + ($b[0] - $a[0]) * $i / 10), [int]($a[1] + ($b[1] - $a[1]) * $i / 10)) | Out-Null
      Start-Sleep -Milliseconds 30
    }
    [Inp]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 250
    [Inp]::SetCursorPos($old.X, $old.Y) | Out-Null
    "arrasto de $X,$Y para $X2,$Y2 (cursor devolvido)"
  }
  # digita letras minúsculas e números (o campo já precisa estar em foco)
  "type" {
    Focus-Game
    foreach ($ch in $Key.ToCharArray()) {
      $v = [byte][char]::ToUpper($ch); $sc = [byte][Inp]::MapVirtualKey($v, 0)
      [Inp]::keybd_event($v, $sc, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40
      [Inp]::keybd_event($v, $sc, 2, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
    }
    "digitado: $($Key.Length) caracteres"
  }
  # passos de um arrasto, para depurar (o cursor NÃO volta: termine com -Action up)
  "down" { Focus-Game; $s = To-Screen $X $Y; [Inp]::SetCursorPos($s[0], $s[1]) | Out-Null; Start-Sleep -Milliseconds 150; [Inp]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero); "botão apertado em $X,$Y" }
  "move" { $s = To-Screen $X $Y; [Inp]::SetCursorPos($s[0], $s[1]) | Out-Null; "cursor em $X,$Y" }
  "up" { [Inp]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero); "botão solto" }
}
