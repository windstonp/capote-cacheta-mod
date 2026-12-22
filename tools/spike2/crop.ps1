# Recorta tools/shots/<Name>.png (x, y, w, h em fração 0..1) e amplia para -Width; salva <Name>_crop.png
param([string]$Name, [double]$X, [double]$Y, [double]$W, [double]$H, [int]$Width = 1200, [string]$Out = "")
Add-Type -AssemblyName System.Drawing
$dir = Join-Path (Split-Path $PSScriptRoot) "shots"
$img = [System.Drawing.Image]::FromFile((Join-Path $dir "$Name.png"))
$r = New-Object System.Drawing.Rectangle ([int]($X * $img.Width)), ([int]($Y * $img.Height)), ([int]($W * $img.Width)), ([int]($H * $img.Height))
$hgt = [int]($r.Height * $Width / $r.Width)
$bmp = New-Object System.Drawing.Bitmap $Width, $hgt
$g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'
$g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $Width, $hgt), $r, 'Pixel')
if (-not $Out) { $Out = "$($Name)_crop" }
$p = Join-Path $dir "$Out.png"; $bmp.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $p
