[Reflection.Assembly]::LoadWithPartialName('System.Drawing')

function New-RoundedBitmap {
    param($size, $radius, $bgTransparent)
    # Use simpler constructor for Bitmap to avoid PixelFormat conversion issues on older PowerShell
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    if ($bgTransparent) { $g.Clear([System.Drawing.Color]::FromArgb(0,255,255,255)) } else { $g.Clear([System.Drawing.Color]::White) }
    return @{Bitmap=$bmp; Graphics=$g}
}

function Get-RoundedPath {
    param($rect, $radius)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $diam = $radius * 2
    $path.AddArc($rect.X, $rect.Y, $diam, $diam, 180, 90)
    $path.AddArc($rect.Right - $diam, $rect.Y, $diam, $diam, 270, 90)
    $path.AddArc($rect.Right - $diam, $rect.Bottom - $diam, $diam, $diam, 0, 90)
    $path.AddArc($rect.X, $rect.Bottom - $diam, $diam, $diam, 90, 90)
    $path.CloseFigure()
    return $path
}

$logoPath = 'c:\Users\cesar\Desktop\angry_birds\assets\images\logo\logo.png'
$outDir = 'c:\Users\cesar\Desktop\angry_birds\assets\images\logo\'
$splashOut = 'c:\Users\cesar\Desktop\angry_birds\assets\images\splash\'

if (-not (Test-Path $logoPath)) {
    Write-Error "Logo not found at $logoPath"
    exit 1
}

$img = [System.Drawing.Image]::FromFile($logoPath)
$origW = $img.Width
$origH = $img.Height

$size = 1024
# set padding to 6% as requested (make icon logo larger)
$pad = [int]([Math]::Round($size * 0.06))
$radius = [int]([Math]::Round($size * 0.20))
$r = New-RoundedBitmap $size $radius $true
$bmp = $r.Bitmap
$g = $r.Graphics
$rect = New-Object System.Drawing.Rectangle(0,0,$size,$size)
$path = Get-RoundedPath $rect $radius
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
$g.FillPath($brush,$path)
$innerW = $size - 2 * $pad
$innerRect = New-Object System.Drawing.Rectangle($pad,$pad,$innerW,$innerW)
$scale = [Math]::Min([double]$innerRect.Width / $origW, [double]$innerRect.Height / $origH)
$tW = [int]([Math]::Round($origW * $scale))
$tH = [int]([Math]::Round($origH * $scale))
$x = $innerRect.X + ([int](($innerRect.Width - $tW) / 2))
$y = $innerRect.Y + ([int](($innerRect.Height - $tH) / 2))
$g.DrawImage($img, $x, $y, $tW, $tH)
$g.Dispose()
$outPath = Join-Path $outDir 'ic_launcher_foreground.png.flat'
if (Test-Path $outPath) { Remove-Item $outPath -Force }
$bmp.Save($outPath,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

$size = 512
# set padding to 6% as requested (make icon logo larger)
$pad = [int]([Math]::Round($size * 0.06))
$radius = [int]([Math]::Round($size * 0.20))
$r = New-RoundedBitmap $size $radius $true
$bmp = $r.Bitmap
$g = $r.Graphics
$rect = New-Object System.Drawing.Rectangle(0,0,$size,$size)
$path = Get-RoundedPath $rect $radius
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
$g.FillPath($brush,$path)
$innerW = $size - 2 * $pad
$innerRect = New-Object System.Drawing.Rectangle($pad,$pad,$innerW,$innerW)
$scale = [Math]::Min([double]$innerRect.Width / $origW, [double]$innerRect.Height / $origH)
$tW = [int]([Math]::Round($origW * $scale))
$tH = [int]([Math]::Round($origH * $scale))
$x = $innerRect.X + ([int](($innerRect.Width - $tW) / 2))
$y = $innerRect.Y + ([int](($innerRect.Height - $tH) / 2))
$g.DrawImage($img, $x, $y, $tW, $tH)
$g.Dispose()
$outPath = Join-Path $outDir 'icon_512.png.flat'
if (Test-Path $outPath) { Remove-Item $outPath -Force }
$bmp.Save($outPath,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# create splash 2048x2048 white background
# set splash padding to 6% as requested (make splash logo larger)
$size = 2048
$pad = [int]([Math]::Round($size * 0.06))
$r = New-RoundedBitmap $size 0 $false
$bmp = $r.Bitmap
$g = $r.Graphics
$innerW = $size - 2 * $pad
$innerRect = New-Object System.Drawing.Rectangle($pad,$pad,$innerW,$innerW)
$scale = [Math]::Min([double]$innerRect.Width / $origW, [double]$innerRect.Height / $origH)
$tW = [int]([Math]::Round($origW * $scale))
$tH = [int]([Math]::Round($origH * $scale))
$x = $innerRect.X + ([int](($innerRect.Width - $tW) / 2))
$y = $innerRect.Y + ([int](($innerRect.Height - $tH) / 2))
$g.DrawImage($img, $x, $y, $tW, $tH)
$g.Dispose()
$outPath = Join-Path $splashOut 'splash.png.flat'
if (Test-Path $outPath) { Remove-Item $outPath -Force }
$bmp.Save($outPath,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

$img.Dispose()
Write-Host 'Generated flat icon files.'

# Overwrite targets if they exist then move flat files into place
$target1 = Join-Path $outDir 'ic_launcher_foreground.png'
if (Test-Path $target1) { Remove-Item $target1 -Force }
Move-Item -Force (Join-Path $outDir 'ic_launcher_foreground.png.flat') $target1
$target2 = Join-Path $outDir 'icon_512.png'
if (Test-Path $target2) { Remove-Item $target2 -Force }
Move-Item -Force (Join-Path $outDir 'icon_512.png.flat') $target2
$target3 = Join-Path $splashOut 'splash.png'
if (Test-Path $target3) { Remove-Item $target3 -Force }
Move-Item -Force (Join-Path $splashOut 'splash.png.flat') $target3
Write-Host 'Replaced original files.'
