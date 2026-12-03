$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$iconPath = Join-Path $root 'assets/curadia_mark.png'
$baseDir = Join-Path $root 'android/app/src/main/res'
$size = 1024
$bmp = [System.Drawing.Bitmap]::new($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.Clear([System.Drawing.Color]::Transparent)
$cyan = [System.Drawing.ColorTranslator]::FromHtml('#33BCE6')
$blue = [System.Drawing.ColorTranslator]::FromHtml('#0E72B5')
$navy = [System.Drawing.ColorTranslator]::FromHtml('#1A3F66')
foreach ($arc in @(@{r=378;start=205;sweep=130;c=$blue},@{r=378;start=25;sweep=130;c=$cyan},@{r=300;start=205;sweep=130;c=$cyan},@{r=300;start=25;sweep=130;c=$blue},@{r=220;start=210;sweep=120;c=$blue},@{r=220;start=30;sweep=120;c=$cyan})) {
  $pen = [System.Drawing.Pen]::new($arc.c, 34)
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $rect = [System.Drawing.RectangleF]::new(512-$arc.r,512-$arc.r,2*$arc.r,2*$arc.r)
  $g.DrawArc($pen,$rect,[single]$arc.start,[single]$arc.sweep)
  $pen.Dispose()
}
$g.TranslateTransform(512,512)
$g.RotateTransform(-43)
$g.TranslateTransform(-512,-512)
$body = [System.Drawing.Drawing2D.GraphicsPath]::new()
$body.AddArc(387,277,250,250,180,180); $body.AddLine(637,402,637,622); $body.AddArc(387,497,250,250,0,180); $body.AddLine(387,622,387,402); $body.CloseFigure()
$g.SetClip($body)
$g.FillPath([System.Drawing.SolidBrush]::new($blue),$body)
$g.FillRectangle([System.Drawing.SolidBrush]::new($cyan),387,277,250,235)
$g.ResetClip()
$outline = [System.Drawing.Pen]::new([System.Drawing.Color]::White,18)
$g.DrawPath($outline,$body)
$seam = [System.Drawing.Pen]::new([System.Drawing.Color]::White,12)
$seam.StartCap = [System.Drawing.Drawing2D.LineCap]::Round; $seam.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$g.DrawLine($seam,411,512,613,512)
$g.ResetTransform()
$g.Save()
$bmp.Save($iconPath,[System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
$raw = [System.Drawing.Bitmap]::new($iconPath)
$background = [System.Drawing.ColorTranslator]::FromHtml('#F4FAFC')
$targets = @(@{name='mipmap-mdpi';px=48},@{name='mipmap-hdpi';px=72},@{name='mipmap-xhdpi';px=96},@{name='mipmap-xxhdpi';px=144},@{name='mipmap-xxxhdpi';px=192})
foreach($target in $targets) {
  $out = [System.Drawing.Bitmap]::new($target.px,$target.px,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $ctx = [System.Drawing.Graphics]::FromImage($out); $ctx.SmoothingMode='AntiAlias'; $ctx.Clear($background)
  $pad=[int]($target.px*.05); $ctx.DrawImage($raw,$pad,$pad,$target.px-2*$pad,$target.px-2*$pad)
  $ctx.Dispose(); $out.Save((Join-Path (Join-Path $baseDir $target.name) 'ic_launcher.png'),[System.Drawing.Imaging.ImageFormat]::Png); $out.Dispose()
}
$iosDir = Join-Path $root 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
$iosManifest = Get-Content (Join-Path $iosDir 'Contents.json') -Raw | ConvertFrom-Json
foreach($entry in $iosManifest.images) {
  if(-not $entry.filename) { continue }
  $sizeText = $entry.size -split 'x'
  $px = [int][Math]::Round(([double]$sizeText[0]) * [double]$entry.scale.TrimEnd('x'))
  $out = [System.Drawing.Bitmap]::new($px,$px,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $ctx = [System.Drawing.Graphics]::FromImage($out); $ctx.SmoothingMode='AntiAlias'; $ctx.Clear($background)
  $pad=[int]($px*.05); $ctx.DrawImage($raw,$pad,$pad,$px-2*$pad,$px-2*$pad)
  $ctx.Dispose(); $out.Save((Join-Path $iosDir $entry.filename),[System.Drawing.Imaging.ImageFormat]::Png); $out.Dispose()
}
$raw.Dispose()
Write-Output 'Smart Pillbox mark generated.'
