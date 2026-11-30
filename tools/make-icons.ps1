# Generates HML Player icons into resources/:
#   hml.ico       - application icon (exe, taskbar, shortcuts)
#   hml-file.ico  - icon shown on video files associated with HML Player
#   hml-256.png   - 256px app icon (installer art / docs)
# Each .ico holds PNG frames from 16 to 256 px.
param([string]$OutDir = (Join-Path $PSScriptRoot "..\resources"))

Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force $OutDir | Out-Null

$Purple = [System.Drawing.Color]::FromArgb(255, 124, 92, 255)
$Cyan   = [System.Drawing.Color]::FromArgb(255, 34, 211, 238)

function New-RoundRect([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = [Math]::Max(1, $r * 2)
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function New-Canvas([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::Transparent)
    return @($bmp, $g)
}

# Gradient rounded square with a white play triangle.
function Draw-Badge($g, [float]$x, [float]$y, [float]$s) {
    $rect = New-Object System.Drawing.RectangleF $x, $y, $s, $s
    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $Purple, $Cyan, ([single]45)
    $g.FillPath($brush, (New-RoundRect $x $y $s $s ($s * 0.24)))
    $cx = $x + $s * 0.53; $cy = $y + $s * 0.5; $t = $s * 0.44
    $pts = [System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF ([float]($cx - $t * 0.42)), ([float]($cy - $t * 0.52))),
        (New-Object System.Drawing.PointF ([float]($cx + $t * 0.56)), ([float]$cy)),
        (New-Object System.Drawing.PointF ([float]($cx - $t * 0.42)), ([float]($cy + $t * 0.52)))
    )
    $tri = New-Object System.Drawing.Drawing2D.GraphicsPath
    $tri.AddPolygon($pts)
    $g.FillPath([System.Drawing.Brushes]::White, $tri)
    if ($s -ge 24) {
        # soften the triangle corners a little
        $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), ([float]($s * 0.05))
        $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
        $g.DrawPath($pen, $tri)
    }
}

function Render-App([int]$size) {
    $bmp, $g = New-Canvas $size
    $m = [Math]::Max(0.5, $size * 0.04)
    Draw-Badge $g $m $m ($size - 2 * $m)
    $g.Dispose()
    return $bmp
}

function Render-File([int]$size) {
    $bmp, $g = New-Canvas $size
    if ($size -le 20) {
        # too small for a page: plain badge reads best
        Draw-Badge $g 0.5 0.5 ($size - 1)
        $g.Dispose(); return $bmp
    }
    $x = $size * 0.15; $y = $size * 0.03; $w = $size * 0.70; $h = $size * 0.94
    $fold = $w * 0.28; $r = $size * 0.05
    $page = New-Object System.Drawing.Drawing2D.GraphicsPath
    $page.AddLine($x + $r, $y, $x + $w - $fold, $y)
    $page.AddLine($x + $w - $fold, $y, $x + $w, $y + $fold)
    $page.AddLine($x + $w, $y + $fold, $x + $w, $y + $h - $r)
    $page.AddArc($x + $w - 2 * $r, $y + $h - 2 * $r, 2 * $r, 2 * $r, 0, 90)
    $page.AddArc($x, $y + $h - 2 * $r, 2 * $r, 2 * $r, 90, 90)
    $page.AddArc($x, $y, 2 * $r, 2 * $r, 180, 90)
    $page.CloseFigure()
    $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 246, 247, 251))), $page)
    $g.DrawPath((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 176, 181, 198)), ([float][Math]::Max(1, $size / 64))), $page)
    # folded corner
    $corner = [System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF ([float]($x + $w - $fold)), ([float]$y)),
        (New-Object System.Drawing.PointF ([float]($x + $w - $fold)), ([float]($y + $fold))),
        (New-Object System.Drawing.PointF ([float]($x + $w)), ([float]($y + $fold)))
    )
    $g.FillPolygon((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 214, 218, 232))), $corner)

    $bs = $w * 0.68
    Draw-Badge $g ($x + ($w - $bs) / 2) ($y + $h * 0.24) $bs
    if ($size -ge 32) {
        $font = New-Object System.Drawing.Font "Segoe UI", ([float]($size * 0.12)), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
        $fmt = New-Object System.Drawing.StringFormat
        $fmt.Alignment = [System.Drawing.StringAlignment]::Center
        $textRect = New-Object System.Drawing.RectangleF $x, ([float]($y + $h * 0.76)), $w, ([float]($h * 0.2))
        $g.DrawString("HML", $font, (New-Object System.Drawing.SolidBrush $Purple), $textRect, $fmt)
    }
    $g.Dispose()
    return $bmp
}

function Write-Ico([string]$path, [scriptblock]$render) {
    $sizes = @(16, 20, 24, 32, 40, 48, 64, 128, 256)
    $frames = New-Object 'System.Collections.Generic.List[byte[]]'
    foreach ($s in $sizes) {
        $bmp = & $render $s
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $frames.Add($ms.ToArray())
    }
    $fs = [System.IO.File]::Create($path)
    $bw = New-Object System.IO.BinaryWriter $fs
    $bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$sizes.Count)   # ICONDIR
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {                                       # ICONDIRENTRY
        $dim = [byte]($sizes[$i] -band 0xFF)                                         # 256 is stored as 0
        $bw.Write($dim); $bw.Write($dim); $bw.Write([byte]0); $bw.Write([byte]0)
        $bw.Write([UInt16]1); $bw.Write([UInt16]32)
        $bw.Write([UInt32]$frames[$i].Length); $bw.Write([UInt32]$offset)
        $offset += $frames[$i].Length
    }
    foreach ($f in $frames) { $bw.Write($f) }
    $bw.Close()
    Write-Host "wrote $path"
}

Write-Ico (Join-Path $OutDir "hml.ico") { param($s) Render-App $s }
Write-Ico (Join-Path $OutDir "hml-file.ico") { param($s) Render-File $s }
$png = Render-App 256; $png.Save((Join-Path $OutDir "hml-256.png"), [System.Drawing.Imaging.ImageFormat]::Png); $png.Dispose()
$png = Render-File 256; $png.Save((Join-Path $OutDir "hml-file-256.png"), [System.Drawing.Imaging.ImageFormat]::Png); $png.Dispose()
Write-Host "wrote previews"
