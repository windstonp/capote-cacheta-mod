# Junta quadros tools/shots/<Prefix>_NN.png numa folha (grade) tools/shots/<Prefix>_sheet.png, com o número de cada quadro.
param([string]$Prefix, [int]$Cols = 5, [int]$Width = 320, [int]$From = 0, [int]$To = 999)
Add-Type -AssemblyName System.Drawing
$dir = Join-Path (Split-Path $PSScriptRoot) "shots"
$files = Get-ChildItem $dir -Filter "$($Prefix)_??.png" | Sort-Object Name | Where-Object { $n = [int]($_.BaseName -replace '.*_', ''); $n -ge $From -and $n -le $To }
$first = [System.Drawing.Image]::FromFile($files[0].FullName); $h = [int]($first.Height * $Width / $first.Width); $first.Dispose()
$rows = [math]::Ceiling($files.Count / $Cols)
$sheet = New-Object System.Drawing.Bitmap ($Cols * $Width), ($rows * $h)
$g = [System.Drawing.Graphics]::FromImage($sheet)
$font = New-Object System.Drawing.Font "Arial", 14, ([System.Drawing.FontStyle]::Bold)
$i = 0
foreach ($f in $files) {
  $img = [System.Drawing.Image]::FromFile($f.FullName)
  $x = ($i % $Cols) * $Width; $y = [math]::Floor($i / $Cols) * $h
  $g.DrawImage($img, $x, $y, $Width, $h); $img.Dispose()
  $g.FillRectangle([System.Drawing.Brushes]::Black, $x, $y, 34, 22)
  $g.DrawString(($f.BaseName -replace '.*_', ''), $font, [System.Drawing.Brushes]::Yellow, $x + 2, $y + 1)
  $i++
}
$out = Join-Path $dir "$($Prefix)_sheet.png"; $sheet.Save($out, [System.Drawing.Imaging.ImageFormat]::Png); $out
