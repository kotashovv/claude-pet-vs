param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '..\media')
)

Add-Type -AssemblyName System.Drawing

$colors = @{
    Background = [Drawing.ColorTranslator]::FromHtml('#111214')
    Surface    = [Drawing.ColorTranslator]::FromHtml('#1D1F22')
    Surface2   = [Drawing.ColorTranslator]::FromHtml('#25282C')
    Coral      = [Drawing.ColorTranslator]::FromHtml('#DA7756')
    CoralLight = [Drawing.ColorTranslator]::FromHtml('#F09A79')
    Text       = [Drawing.ColorTranslator]::FromHtml('#F5E6DE')
    Muted      = [Drawing.ColorTranslator]::FromHtml('#AAA29E')
    Green      = [Drawing.ColorTranslator]::FromHtml('#79C995')
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

function New-Canvas([int]$Width, [int]$Height) {
    $bitmap = [Drawing.Bitmap]::new($Width, $Height)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.TextRenderingHint = [Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $graphics.Clear($colors.Background)
    return @{ Bitmap = $bitmap; Graphics = $graphics }
}

function Add-RoundedRectangle($Graphics, [Drawing.Brush]$Brush, [float]$X, [float]$Y, [float]$Width, [float]$Height, [float]$Radius) {
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $diameter = $Radius * 2
    $path.AddArc($X, $Y, $diameter, $diameter, 180, 90)
    $path.AddArc($X + $Width - $diameter, $Y, $diameter, $diameter, 270, 90)
    $path.AddArc($X + $Width - $diameter, $Y + $Height - $diameter, $diameter, $diameter, 0, 90)
    $path.AddArc($X, $Y + $Height - $diameter, $diameter, $diameter, 90, 90)
    $path.CloseFigure()
    $Graphics.FillPath($Brush, $path)
    $path.Dispose()
}

function Add-Text($Graphics, [string]$Text, [float]$X, [float]$Y, [float]$Size, [Drawing.Color]$Color, [Drawing.FontStyle]$Style = [Drawing.FontStyle]::Regular, [string]$Family = 'Segoe UI') {
    $font = [Drawing.Font]::new($Family, $Size, $Style, [Drawing.GraphicsUnit]::Pixel)
    $brush = [Drawing.SolidBrush]::new($Color)
    $Graphics.DrawString($Text, $font, $brush, $X, $Y)
    $font.Dispose()
    $brush.Dispose()
}

function Add-PixelCrab($Graphics, [float]$X, [float]$Y, [float]$Unit, [string]$Mood = 'idle', [int]$Children = 0) {
    $body = [Drawing.SolidBrush]::new($colors.Coral)
    $dark = [Drawing.SolidBrush]::new($colors.Background)
    $light = [Drawing.SolidBrush]::new($colors.Text)
    $blocks = @(
        @(5,4,6,1), @(4,5,8,3), @(3,6,1,2), @(12,6,1,2),
        @(2,7,2,1), @(12,7,2,1), @(5,8,1,1.35), @(7,8,1,1.45), @(10,8,1,1.35)
    )
    foreach ($block in $blocks) {
        $Graphics.FillRectangle($body, $X + $block[0] * $Unit, $Y + $block[1] * $Unit, $block[2] * $Unit, $block[3] * $Unit)
    }
    if ($Mood -eq 'sleeping') {
        $Graphics.FillRectangle($dark, $X + 5.5 * $Unit, $Y + 5.9 * $Unit, 1.2 * $Unit, .25 * $Unit)
        $Graphics.FillRectangle($dark, $X + 9.3 * $Unit, $Y + 5.9 * $Unit, 1.2 * $Unit, .25 * $Unit)
        Add-Text $Graphics 'Z' ($X + 13 * $Unit) ($Y + .5 * $Unit) (2.4 * $Unit) $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
    } else {
        $Graphics.FillRectangle($dark, $X + 5.8 * $Unit, $Y + 5.65 * $Unit, .65 * $Unit, .75 * $Unit)
        $Graphics.FillRectangle($dark, $X + 9.6 * $Unit, $Y + 5.65 * $Unit, .65 * $Unit, .75 * $Unit)
        $Graphics.FillRectangle($light, $X + 5.9 * $Unit, $Y + 5.72 * $Unit, .16 * $Unit, .18 * $Unit)
        $Graphics.FillRectangle($light, $X + 9.7 * $Unit, $Y + 5.72 * $Unit, .16 * $Unit, .18 * $Unit)
    }
    if ($Mood -eq 'working') {
        $Graphics.FillRectangle($body, $X + 1.4 * $Unit, $Y + 5.8 * $Unit, $Unit, $Unit)
        $Graphics.FillRectangle($body, $X + 13.6 * $Unit, $Y + 7.8 * $Unit, $Unit, $Unit)
        Add-Text $Graphics '+' ($X + 14.4 * $Unit) ($Y + 3.3 * $Unit) (2.3 * $Unit) $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
    }
    if ($Mood -eq 'thinking') {
        Add-Text $Graphics '?' ($X + 14.2 * $Unit) ($Y + .2 * $Unit) (2.6 * $Unit) $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
    }
    for ($index = 0; $index -lt [Math]::Min(5, $Children); $index++) {
        $microX = $X + (2.4 + $index * 2.55) * $Unit
        $microY = $Y + .2 * $Unit
        $Graphics.FillRectangle($body, $microX + .35 * $Unit, $microY, 1.35 * $Unit, .32 * $Unit)
        $Graphics.FillRectangle($body, $microX, $microY + .32 * $Unit, 2.05 * $Unit, .78 * $Unit)
        $Graphics.FillRectangle($dark, $microX + .38 * $Unit, $microY + .5 * $Unit, .18 * $Unit, .2 * $Unit)
        $Graphics.FillRectangle($dark, $microX + 1.48 * $Unit, $microY + .5 * $Unit, .18 * $Unit, .2 * $Unit)
        $Graphics.FillRectangle($body, $microX + .35 * $Unit, $microY + 1.1 * $Unit, .3 * $Unit, .45 * $Unit)
        $Graphics.FillRectangle($body, $microX + 1.35 * $Unit, $microY + 1.1 * $Unit, .3 * $Unit, .45 * $Unit)
    }
    $body.Dispose(); $dark.Dispose(); $light.Dispose()
}

function Save-Canvas($Canvas, [string]$Name) {
    $path = Join-Path $OutputDirectory $Name
    $Canvas.Bitmap.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $Canvas.Graphics.Dispose()
    $Canvas.Bitmap.Dispose()
}

# Marketplace hero (1200 x 630, also suitable for repository social preview).
$hero = New-Canvas 1200 630
$g = $hero.Graphics
$glow = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(32, $colors.Coral))
$surface = [Drawing.SolidBrush]::new($colors.Surface)
$coral = [Drawing.SolidBrush]::new($colors.Coral)
Add-RoundedRectangle $g $glow 650 70 430 430 70
Add-RoundedRectangle $g $surface 680 100 380 380 54
Add-PixelCrab $g 700 150 22 'working' 3
Add-Text $g 'CLAUDE PET' 72 124 66 $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
$g.FillRectangle($coral, 76, 215, 148, 7)
Add-Text $g 'Your Claude Code activity,' 76 258 31 $colors.Muted
Add-Text $g 'alive on the desktop.' 76 302 31 $colors.Muted
Add-Text $g 'WORKS  |  THINKS  |  SLEEPS  |  CELEBRATES' 76 401 18 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'A lightweight pixel companion for Windows' 76 462 22 $colors.Text
$glow.Dispose(); $surface.Dispose(); $coral.Dispose()
Save-Canvas $hero 'hero.png'

# Feature overview.
$features = New-Canvas 1200 675
$g = $features.Graphics
Add-Text $g 'A tiny crab with a surprisingly busy life' 58 46 39 $colors.Text ([Drawing.FontStyle]::Bold)
Add-Text $g 'Live states, desktop movement, notifications, and agent offspring.' 60 98 22 $colors.Muted
$cards = @(
    @{ X=58;  Title='WORKING';  Caption='Claws animate with active tool use'; Mood='working' },
    @{ X=344; Title='THINKING'; Caption='Reacts while Claude considers'; Mood='thinking' },
    @{ X=630; Title='SLEEPING'; Caption='Rests after the idle timeout'; Mood='sleeping' },
    @{ X=916; Title='AGENTS';   Caption='Micro-crabs show parallel agents'; Mood='idle' }
)
$surface = [Drawing.SolidBrush]::new($colors.Surface)
foreach ($card in $cards) {
    Add-RoundedRectangle $g $surface $card.X 160 250 430 24
    Add-PixelCrab $g ($card.X + 35) 215 11 $card.Mood ($(if ($card.Title -eq 'AGENTS') { 4 } else { 0 }))
    Add-Text $g $card.Title ($card.X + 24) 405 21 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
    $words = $card.Caption -split ' '
    $line1 = ($words[0..([Math]::Min(3, $words.Count - 1))] -join ' ')
    $line2 = if ($words.Count -gt 4) { ($words[4..($words.Count - 1)] -join ' ') } else { '' }
    Add-Text $g $line1 ($card.X + 24) 453 17 $colors.Text
    if ($line2) { Add-Text $g $line2 ($card.X + 24) 481 17 $colors.Text }
}
$surface.Dispose()
Add-Text $g 'Adjust size, animation speed, color, wall walking, edge hiding, and dialog text.' 60 623 18 $colors.Muted
Save-Canvas $features 'features.png'

# Dialog and edge-behaviour overview.
$dialogs = New-Canvas 1200 675
$g = $dialogs.Graphics
Add-Text $g 'Useful without getting in the way' 58 46 39 $colors.Text ([Drawing.FontStyle]::Bold)
Add-Text $g 'The pet stays attached. Notifications open toward the center.' 60 98 22 $colors.Muted
$wall = [Drawing.SolidBrush]::new($colors.Surface2)
$panel = [Drawing.SolidBrush]::new($colors.Surface)
$border = [Drawing.Pen]::new($colors.Coral, 3)
$g.FillRectangle($wall, 1060, 155, 140, 430)
Add-PixelCrab $g 900 250 11 'idle' 3
$g.DrawRectangle($border, 405, 224, 430, 164)
$g.FillRectangle($panel, 408, 227, 424, 158)
Add-Text $g 'X' 386 200 27 $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g '-' 421 198 29 $colors.Text ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'TASK COMPLETE' 436 250 20 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'The latest Claude report appears here...' 436 293 18 $colors.Text 'Regular' 'Consolas'
Add-Text $g 'Click to focus your chosen terminal.' 436 329 17 $colors.Muted
Add-Text $g 'CLOSE' 155 485 18 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'Dismiss any dialog' 155 520 18 $colors.Text
Add-Text $g 'MINIMIZE' 435 485 18 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'Reveal again on hover' 435 520 18 $colors.Text
Add-Text $g 'PIN' 745 485 18 $colors.CoralLight ([Drawing.FontStyle]::Bold) 'Consolas'
Add-Text $g 'Keep the dialog visible' 745 520 18 $colors.Text
$wall.Dispose(); $panel.Dispose(); $border.Dispose()
Save-Canvas $dialogs 'notifications.png'

Write-Output "Marketplace assets written to $([IO.Path]::GetFullPath($OutputDirectory))"
