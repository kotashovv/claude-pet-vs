param(
    [Parameter(Mandatory = $true)][string]$StatusFile,
    [Parameter(Mandatory = $true)][string]$ActionFile,
    [Parameter(Mandatory = $true)][int]$ParentPid,
    [string]$InstanceKey = ''
)

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

[bool]$createdNew = $false
$mutexSuffix = if ($InstanceKey) { $InstanceKey } else { [Environment]::UserName }
$mutexName = "Local\ClaudePetDesktopOverlay-$mutexSuffix"
$script:SingleInstanceMutex = [Threading.Mutex]::new($true, $mutexName, [ref]$createdNew)
if (-not $createdNew) {
    $script:SingleInstanceMutex.Dispose()
    exit 17
}

$script:PetState = 'idle'
$script:PetColor = '#DA7756'
$script:PetScale = 1.0
$script:AnimationSpeed = 1.0
$script:Frame = 0
$script:LastStatusRead = [datetime]::MinValue
$script:PositionFile = Join-Path (Split-Path -Parent $StatusFile) 'position.json'
$script:Dragging = $false
$script:IsDragging = $false
$script:NotificationId = ''
$script:NotificationKind = ''
$script:NotificationTitle = ''
$script:NotificationText = ''
$script:WorkspaceName = ''
$script:WallWalking = $false
$script:HideAtEdgeWhenIdle = $false
$script:AttachedWall = 'none'
$script:WallDirection = if ((Get-Random -Minimum 0 -Maximum 2) -eq 0) { -1 } else { 1 }
$script:NextDirectionChange = [datetime]::Now.AddSeconds((Get-Random -Minimum 4 -Maximum 10))
$script:DialogProgress = 0.0
$script:LastNotificationId = ''
$script:DialogClickAction = 'externalTerminal'
$script:IsHovered = $false
$script:HoverUntil = [datetime]::MinValue
$script:LastTerminalHandle = [IntPtr]::Zero
$script:LastTerminalProcessId = 0
$script:AgentCount = 1
$script:DialogFontScale = 1.35
$script:PetYOffset = 0.0
$script:DialogMinimized = $false
$script:IsDialogHovered = $false

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class ClaudePetWindowFocus {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
}
'@

$window = New-Object Windows.Window
$window.Title = 'Claude Pet'
$window.Width = 176
$window.Height = 132
$window.WindowStyle = [Windows.WindowStyle]::None
$window.ResizeMode = [Windows.ResizeMode]::NoResize
$window.AllowsTransparency = $true
$window.Background = [Windows.Media.Brushes]::Transparent
$window.Topmost = $true
$window.ShowInTaskbar = $false
$window.SnapsToDevicePixels = $true

$root = New-Object Windows.Controls.Grid
$petCanvas = New-Object Windows.Controls.Canvas
$petCanvas.Background = $null
$root.Children.Add($petCanvas) | Out-Null
$script:DrawCanvas = $petCanvas
$window.Content = $root

$dialogWindow = New-Object Windows.Window
$dialogWindow.Title = 'Claude Pet notification'
$dialogWindow.WindowStyle = [Windows.WindowStyle]::None
$dialogWindow.ResizeMode = [Windows.ResizeMode]::NoResize
$dialogWindow.AllowsTransparency = $true
$dialogWindow.Background = [Windows.Media.Brushes]::Transparent
$dialogWindow.Topmost = $true
$dialogWindow.ShowInTaskbar = $false
$dialogWindow.ShowActivated = $false
$dialogWindow.SnapsToDevicePixels = $true
$dialogCanvas = New-Object Windows.Controls.Canvas
$dialogCanvas.Background = [Windows.Media.Brushes]::Transparent
$dialogWindow.Content = $dialogCanvas

function New-Brush([string]$Color) {
    try { return [Windows.Media.BrushConverter]::new().ConvertFromString($Color) }
    catch { return [Windows.Media.Brushes]::Coral }
}

function Add-Block([double]$X, [double]$Y, [double]$W = 1, [double]$H = 1, $Brush = $null) {
    if ($null -eq $Brush) { $Brush = New-Brush $script:PetColor }
    $unit = 8.0 * $script:PetScale
    $rect = New-Object Windows.Shapes.Rectangle
    $rect.Width = $W * $unit
    $rect.Height = $H * $unit
    $rect.Fill = $Brush
    $rect.SnapsToDevicePixels = $true
    [Windows.Controls.Canvas]::SetLeft($rect, [math]::Round($X * $unit))
    [Windows.Controls.Canvas]::SetTop($rect, [math]::Round($Y * $unit))
    $script:DrawCanvas.Children.Add($rect) | Out-Null
}

function Get-DialogMetrics {
    $width = 230 + (50 * ($script:DialogFontScale - 1.0))
    $titleFont = 10.5 * $script:DialogFontScale
    $messageFont = 9.0 * $script:DialogFontScale
    $height = 30 + $titleFont + ($messageFont * 2.6)
    return [pscustomobject]@{
        Width = [math]::Round($width)
        Height = [math]::Round($height)
        TitleFont = $titleFont
        MessageFont = $messageFont
    }
}

function Update-WindowDimensions {
    $window.Width = 176 * $script:PetScale
    $window.Height = 132 * $script:PetScale
}

function Add-DialogRect([double]$X, [double]$Y, [double]$W, [double]$H, $Brush) {
    $rect = New-Object Windows.Shapes.Rectangle
    $rect.Width = $W
    $rect.Height = $H
    $rect.Fill = $Brush
    $rect.SnapsToDevicePixels = $true
    [Windows.Controls.Canvas]::SetLeft($rect, $X)
    [Windows.Controls.Canvas]::SetTop($rect, $Y)
    $dialogCanvas.Children.Add($rect) | Out-Null
}

function Add-PixelText([string]$Text, [double]$X, [double]$Y, $Brush) {
    $glyphs = @{
        'Z' = @('111','001','010','100','111')
        '?' = @('110','001','010','000','010')
        '!' = @('1','1','1','0','1')
        '+' = @('010','010','111','010','010')
        'X' = @('101','101','010','101','101')
    }
    $cursor = $X
    foreach ($character in $Text.ToCharArray()) {
        $rows = $glyphs[[string]$character]
        if ($null -eq $rows) { $cursor += 2; continue }
        for ($row = 0; $row -lt $rows.Count; $row++) {
            for ($column = 0; $column -lt $rows[$row].Length; $column++) {
                if ($rows[$row][$column] -eq '1') { Add-Block ($cursor + $column * 0.45) ($Y + $row * 0.45) 0.38 0.38 $Brush }
            }
        }
        $cursor += 1.8
    }
}

function Add-Crab([double]$OffsetY, [string]$Mood) {
    $body = New-Brush $script:PetColor
    $dark = New-Brush '#171717'
    $highlight = New-Brush '#FFD0BF'

    # Square terminal-cell silhouette based on the supplied reference.
    Add-Block 5 (4 + $OffsetY) 6 1 $body
    Add-Block 4 (5 + $OffsetY) 8 3 $body
    Add-Block 3 (6 + $OffsetY) 1 2 $body
    Add-Block 12 (6 + $OffsetY) 1 2 $body
    Add-Block 2 (7 + $OffsetY) 2 1 $body
    Add-Block 12 (7 + $OffsetY) 2 1 $body

    $legShift = if (($script:Frame % 4) -lt 2 -and $Mood -in @('working','celebrate')) { 0.35 } else { 0 }
    Add-Block (5 + $legShift) (8 + $OffsetY) 1 1.35 $body
    Add-Block 7 (8 + $OffsetY) 1 1.45 $body
    Add-Block 10 (8 + $OffsetY) 1 1.35 $body

    if ($Mood -eq 'sleeping') {
        Add-Block 5.5 (5.8 + $OffsetY) 1.2 0.25 $dark
        Add-Block 9.3 (5.8 + $OffsetY) 1.2 0.25 $dark
    } elseif ($Mood -eq 'error') {
        Add-Block 5.7 (5.7 + $OffsetY) 0.65 0.65 $dark
        Add-Block 9.7 (5.7 + $OffsetY) 0.65 0.65 $dark
        Add-Block 7 (7.15 + $OffsetY) 3 0.28 $dark
    } else {
        $blink = ($Mood -eq 'idle' -and ($script:Frame % 32) -eq 0)
        if ($blink) {
            Add-Block 5.7 (5.95 + $OffsetY) 0.75 0.22 $dark
            Add-Block 9.6 (5.95 + $OffsetY) 0.75 0.22 $dark
        } else {
            Add-Block 5.8 (5.65 + $OffsetY) 0.65 0.75 $dark
            Add-Block 9.6 (5.65 + $OffsetY) 0.65 0.75 $dark
            Add-Block 5.9 (5.68 + $OffsetY) 0.18 0.2 $highlight
            Add-Block 9.7 (5.68 + $OffsetY) 0.18 0.2 $highlight
        }
    }
}

function Add-MicroCrabs {
    $microCount = [math]::Min(5, [math]::Max(0, $script:AgentCount - 1))
    if ($microCount -le 0) { return }
    $body = New-Brush $script:PetColor
    $dark = New-Brush '#171717'
    $legStep = if (($script:Frame % 4) -lt 2) { 0.18 } else { 0 }
    for ($index = 0; $index -lt $microCount; $index++) {
        $x = 2.4 + ($index * 2.55)
        # Children sit behind the parent's back, away from its feet. When the
        # whole family rotates toward a wall, this keeps them inside the screen.
        $y = 0.2
        Add-Block ($x + 0.35) $y 1.35 0.32 $body
        Add-Block $x ($y + 0.32) 2.05 0.78 $body
        Add-Block ($x - 0.3) ($y + 0.55) 0.3 0.35 $body
        Add-Block ($x + 2.05) ($y + 0.55) 0.3 0.35 $body
        Add-Block ($x + 0.38) ($y + 0.5) 0.18 0.2 $dark
        Add-Block ($x + 1.48) ($y + 0.5) 0.18 0.2 $dark
        Add-Block ($x + 0.35 + $legStep) ($y + 1.1) 0.3 0.45 $body
        Add-Block ($x + 1.35 - $legStep) ($y + 1.1) 0.3 0.45 $body
    }
    if ($script:AgentCount -gt 6) {
        Add-PixelText '+' 15.3 0.2 (New-Brush '#F5E6DE')
    }
}

function Toggle-DialogPinned {
    $script:DialogMinimized = -not $script:DialogMinimized
    $script:DialogProgress = 0.0
    if ($script:DialogMinimized) {
        $script:IsDialogHovered = $false
        $script:HoverUntil = [datetime]::MinValue
        if ($dialogWindow.IsVisible) { $dialogWindow.Hide() }
    } else {
        Draw-Pet
    }
    Save-Position
}

function Add-Notification {
    if (-not $script:NotificationId) { return }
    if ($script:DialogMinimized -and -not (Test-HoverActive)) {
        if ($dialogWindow.IsVisible) { $dialogWindow.Hide() }
        return
    }
    $metrics = Get-DialogMetrics
    $dialogWindow.Width = $metrics.Width
    $dialogWindow.Height = $metrics.Height
    $panel = New-Brush '#202020'
    $border = New-Brush $script:PetColor
    $textBrush = New-Brush '#F5E6DE'

    # The panel starts at (12, 12), leaving the close control outside its
    # upper-left corner like a small pinned desktop notification.
    Add-DialogRect 12 12 ($metrics.Width - 14) ($metrics.Height - 14) $border
    Add-DialogRect 14 14 ($metrics.Width - 18) ($metrics.Height - 18) $panel

    $closeButton = New-Object Windows.Shapes.Ellipse
    $closeButton.Width = 20
    $closeButton.Height = 20
    $closeButton.Fill = New-Brush '#3B3B3B'
    $closeButton.Stroke = $border
    $closeButton.StrokeThickness = 1
    [Windows.Controls.Canvas]::SetLeft($closeButton, 1)
    [Windows.Controls.Canvas]::SetTop($closeButton, 1)
    $dialogCanvas.Children.Add($closeButton) | Out-Null
    foreach ($coords in @(@(7,7,15,15), @(15,7,7,15))) {
        $line = New-Object Windows.Shapes.Line
        $line.X1, $line.Y1, $line.X2, $line.Y2 = $coords
        $line.Stroke = New-Brush '#FFFFFF'
        $line.StrokeThickness = 1.6
        $dialogCanvas.Children.Add($line) | Out-Null
    }
    $closeHitTarget = New-Object Windows.Controls.Button
    $closeHitTarget.Width = 24
    $closeHitTarget.Height = 24
    $closeHitTarget.Background = [Windows.Media.Brushes]::Transparent
    $closeHitTarget.BorderThickness = New-Object Windows.Thickness 0
    $closeHitTarget.Opacity = 0.02
    $closeHitTarget.Cursor = [Windows.Input.Cursors]::Hand
    $closeHitTarget.ToolTip = 'Close'
    [Windows.Automation.AutomationProperties]::SetName($closeHitTarget, 'Close notification')
    $closeHitTarget.Add_Click({ Dismiss-Notification })
    [Windows.Controls.Canvas]::SetLeft($closeHitTarget, 0)
    [Windows.Controls.Canvas]::SetTop($closeHitTarget, 0)
    $dialogCanvas.Children.Add($closeHitTarget) | Out-Null

    $pinButton = New-Object Windows.Shapes.Ellipse
    $pinButton.Width = 20
    $pinButton.Height = 20
    $pinButton.Fill = New-Brush '#3B3B3B'
    $pinButton.Stroke = $border
    $pinButton.StrokeThickness = 1
    [Windows.Controls.Canvas]::SetLeft($pinButton, 23)
    [Windows.Controls.Canvas]::SetTop($pinButton, 1)
    $dialogCanvas.Children.Add($pinButton) | Out-Null
    if ($script:DialogMinimized) {
        Add-DialogRect 29 5 8 5 (New-Brush '#FFFFFF')
        Add-DialogRect 32.25 10 1.5 6 (New-Brush '#FFFFFF')
        $pinPoint = New-Object Windows.Shapes.Polygon
        $pinPoint.Points = New-Object Windows.Media.PointCollection
        $pinPoint.Points.Add((New-Object Windows.Point 30.5, 15))
        $pinPoint.Points.Add((New-Object Windows.Point 35.5, 15))
        $pinPoint.Points.Add((New-Object Windows.Point 33, 18))
        $pinPoint.Fill = New-Brush '#FFFFFF'
        $dialogCanvas.Children.Add($pinPoint) | Out-Null
    } else {
        Add-DialogRect 28 10 10 1.7 (New-Brush '#FFFFFF')
    }
    $pinHitTarget = New-Object Windows.Controls.Button
    $pinHitTarget.Width = 24
    $pinHitTarget.Height = 24
    $pinHitTarget.Background = [Windows.Media.Brushes]::Transparent
    $pinHitTarget.BorderThickness = New-Object Windows.Thickness 0
    $pinHitTarget.Opacity = 0.02
    $pinHitTarget.Cursor = [Windows.Input.Cursors]::Hand
    $pinHitTarget.ToolTip = if ($script:DialogMinimized) { 'Pin notification' } else { 'Minimize until pet hover' }
    [Windows.Automation.AutomationProperties]::SetName($pinHitTarget, $pinHitTarget.ToolTip)
    $pinHitTarget.Add_Click({ Toggle-DialogPinned })
    [Windows.Controls.Canvas]::SetLeft($pinHitTarget, 22)
    [Windows.Controls.Canvas]::SetTop($pinHitTarget, 0)
    $dialogCanvas.Children.Add($pinHitTarget) | Out-Null

    $title = New-Object Windows.Controls.TextBlock
    $title.Text = $script:NotificationTitle
    $title.Foreground = $border
    $title.FontFamily = New-Object Windows.Media.FontFamily 'Consolas'
    $title.FontSize = $metrics.TitleFont
    $title.FontWeight = [Windows.FontWeights]::Bold
    [Windows.Controls.Canvas]::SetLeft($title, 52)
    [Windows.Controls.Canvas]::SetTop($title, 14)
    $dialogCanvas.Children.Add($title) | Out-Null

    $message = New-Object Windows.Controls.TextBlock
    $message.Text = $script:NotificationText
    $message.Foreground = $textBrush
    $message.FontFamily = New-Object Windows.Media.FontFamily 'Consolas'
    $message.FontSize = $metrics.MessageFont
    $message.TextWrapping = [Windows.TextWrapping]::Wrap
    $message.Width = $metrics.Width - 34
    $messageTop = 18 + $metrics.TitleFont
    $message.MaxHeight = $metrics.Height - $messageTop - 5
    [Windows.Controls.Canvas]::SetLeft($message, 19)
    [Windows.Controls.Canvas]::SetTop($message, $messageTop)
    $dialogCanvas.Children.Add($message) | Out-Null

    $script:DialogProgress = [math]::Min(1.0, $script:DialogProgress + (0.12 * $script:AnimationSpeed))
    $eased = 1.0 - [math]::Pow(1.0 - $script:DialogProgress, 3)
    $dialogCanvas.Opacity = $eased
    $origin = switch ($script:AttachedWall) {
        'right' { New-Object Windows.Point 1.0, 0.5 }
        'left' { New-Object Windows.Point 0.0, 0.5 }
        'top' { New-Object Windows.Point 0.5, 0.0 }
        default { New-Object Windows.Point 0.5, 1.0 }
    }
    $dialogCanvas.RenderTransformOrigin = $origin
    $dialogCanvas.RenderTransform = New-Object Windows.Media.ScaleTransform 1.0, (0.15 + 0.85 * $eased)
    Position-DialogWindow
    if (-not $dialogWindow.IsVisible) {
        $script:DialogProgress = 0.0
        $dialogWindow.Show()
    }
}

function Draw-Pet {
    $petCanvas.Children.Clear()
    $dialogCanvas.Children.Clear()
    $script:DrawCanvas = $petCanvas
    $script:PetYOffset = 0
    $state = $script:PetState
    if ((Test-HoverActive) -and $state -in @('idle', 'sleeping')) { $state = 'hover' }
    $accent = New-Brush '#F5E6DE'
    $warning = New-Brush '#FF5757'
    $phase = $script:Frame % 8

    switch ($state) {
        'working' {
            $bob = if ($phase -lt 4) { 0 } else { 0.2 }
            Add-Crab $bob 'working'
            # Fast alternating claws and tiny work sparks.
            if (($script:Frame % 2) -eq 0) {
                Add-Block 1.4 (5.8 + $bob) 1 1 (New-Brush $script:PetColor)
                Add-Block 13.6 (7.8 + $bob) 1 1 (New-Brush $script:PetColor)
                Add-PixelText '+' 14.8 4.8 $accent
            } else {
                Add-Block 1.4 (7.8 + $bob) 1 1 (New-Brush $script:PetColor)
                Add-Block 13.6 (5.8 + $bob) 1 1 (New-Brush $script:PetColor)
                Add-PixelText '+' 0.1 4.8 $accent
            }
        }
        'thinking' {
            Add-Crab 0 'thinking'
            Add-Block 12.7 3.1 0.45 0.45 $accent
            Add-Block 13.6 2.1 0.65 0.65 $accent
            Add-PixelText '?' 14.5 0.1 $accent
        }
        'hover' {
            Add-Crab 0 'thinking'
            # A small wave makes the revealed state feel responsive.
            if (($script:Frame % 4) -lt 2) {
                Add-Block 13.1 4.8 1 1.8 (New-Brush $script:PetColor)
            } else {
                Add-Block 13.5 5.7 1 1.4 (New-Brush $script:PetColor)
            }
            Add-PixelText '+' 14.8 3.2 $accent
        }
        'sleeping' {
            $breath = if ($phase -lt 4) { 0.15 } else { 0 }
            Add-Crab $breath 'sleeping'
            Add-PixelText 'Z' 12.8 (2.2 - ($phase * 0.06)) $accent
            if ($phase -gt 3) { Add-PixelText 'Z' 14.4 0.4 $accent }
        }
        'celebrate' {
            $jump = if ($phase -in @(1,2,3,4)) { -0.8 } else { 0 }
            Add-Crab $jump 'celebrate'
            Add-Block 2.1 (4.2 + $jump) 1 2 (New-Brush $script:PetColor)
            Add-Block 13 (4.2 + $jump) 1 2 (New-Brush $script:PetColor)
            Add-PixelText '+' 0.2 2.2 $accent
            Add-PixelText '+' 14.5 1.6 $accent
        }
        'error' {
            $shake = if (($script:Frame % 2) -eq 0) { -0.25 } else { 0.25 }
            $oldColor = $script:PetColor
            $script:PetColor = '#E05252'
            Add-Crab 0 'error'
            $script:PetColor = $oldColor
            Add-PixelText '!' (14.4 + $shake) 1.5 $warning
        }
        default {
            $sway = if ($phase -lt 4) { 0 } else { 0.12 }
            $idleMood = if ($script:WallWalking -and $script:AttachedWall -ne 'none') { 'working' } else { 'idle' }
            Add-Crab $sway $idleMood
        }
    }
    Add-MicroCrabs
    if ($script:NotificationId) { Add-Notification }
    elseif ($dialogWindow.IsVisible) { $dialogWindow.Hide() }
}

function Get-CurrentWorkArea {
    $center = [Drawing.Point]::new(
        [int]($window.Left + $window.Width / 2),
        [int]($window.Top + $window.Height / 2))
    return [Windows.Forms.Screen]::FromPoint($center).WorkingArea
}

function Position-DialogWindow {
    if (-not $script:NotificationId) { return }
    $metrics = Get-DialogMetrics
    $area = Get-CurrentWorkArea
    $gap = 7
    switch ($script:AttachedWall) {
        'right' {
            $left = $area.Right - (88 * $script:PetScale) - $metrics.Width
            $top = $window.Top + (($window.Height - $metrics.Height) / 2)
        }
        'left' {
            $left = $area.Left + (88 * $script:PetScale)
            $top = $window.Top + (($window.Height - $metrics.Height) / 2)
        }
        'top' {
            $left = $window.Left + (($window.Width - $metrics.Width) / 2)
            $top = $area.Top + (88 * $script:PetScale)
        }
        'bottom' {
            $left = $window.Left + (($window.Width - $metrics.Width) / 2)
            $top = $area.Bottom - (88 * $script:PetScale) - $metrics.Height
        }
        default {
            $left = $window.Left + (($window.Width - $metrics.Width) / 2)
            $top = $window.Top - $metrics.Height - $gap
            if ($top -lt $area.Top) { $top = $window.Top + $window.Height + $gap }
        }
    }
    $dialogWindow.Left = [math]::Max($area.Left + 6, [math]::Min($area.Right - $metrics.Width - 6, $left))
    $dialogWindow.Top = [math]::Max($area.Top + 6, [math]::Min($area.Bottom - $metrics.Height - 6, $top))
}

function Test-HoverActive {
    return $script:IsHovered -or $script:IsDialogHovered -or [datetime]::Now -lt $script:HoverUntil
}

function Apply-PetOrientation {
    $angle = switch ($script:AttachedWall) {
        'top' { 180 }
        'left' { 90 }
        'right' { -90 }
        default { 0 }
    }
    $centerX = 64 * $script:PetScale
    $centerY = 60 * $script:PetScale
    $petCanvas.RenderTransform = New-Object Windows.Media.RotateTransform $angle, $centerX, $centerY
}

function Protect-TopRightCorner($Area) {
    $reservedWidth = [math]::Max(220, 180 * $script:PetScale)
    $reservedHeight = [math]::Max(110, 80 * $script:PetScale)
    $overlapsRight = ($window.Left + $window.Width) -gt ($Area.Right - $reservedWidth)
    $overlapsTop = $window.Top -lt ($Area.Top + $reservedHeight)
    if ($overlapsRight -and $overlapsTop) {
        if ($script:AttachedWall -eq 'right') {
            $window.Top = $Area.Top + $reservedHeight
        } else {
            $window.Left = [math]::Max($Area.Left, $Area.Right - $reservedWidth - $window.Width)
        }
        $script:WallDirection *= -1
    }
}

function Set-AttachedWall([string]$Wall, [bool]$SnapNow = $true) {
    $script:AttachedWall = $Wall
    Apply-PetOrientation
    if ($SnapNow -and $Wall -ne 'none') { Update-EdgePosition $true }
}

function Snap-ToNearestWall {
    $area = Get-CurrentWorkArea
    $distances = @{
        left = [math]::Max(0, $window.Left - $area.Left)
        right = [math]::Max(0, $area.Right - ($window.Left + $window.Width))
        top = [math]::Max(0, $window.Top - $area.Top)
        bottom = [math]::Max(0, $area.Bottom - ($window.Top + $window.Height))
    }
    $nearest = $distances.GetEnumerator() | Sort-Object Value | Select-Object -First 1
    $threshold = 38 * $script:PetScale
    if ($nearest.Value -le $threshold) {
        Set-AttachedWall ([string]$nearest.Key) $true
    } else {
        Set-AttachedWall 'none' $false
        Protect-TopRightCorner $area
    }
    Save-Position
}

function Update-EdgePosition([bool]$Immediate = $false) {
    if ($script:AttachedWall -eq 'none' -or $script:IsDragging) { return }
    $area = Get-CurrentWorkArea
    $showDialog = [bool]$script:NotificationId -and
        (-not $script:DialogMinimized -or (Test-HoverActive))
    $hide = $script:HideAtEdgeWhenIdle -and
        $script:PetState -in @('idle', 'sleeping') -and
        -not $showDialog -and -not (Test-HoverActive)
    # Keep the eyes visible: the pet hides, but still clearly peeks at the user.
    $peekOffset = if ($hide) { 20 * $script:PetScale } else { 0 }

    switch ($script:AttachedWall) {
        'bottom' {
            $target = $area.Bottom - (76 * $script:PetScale) + $peekOffset
            $factor = if (Test-HoverActive) { 0.42 } else { 0.18 }
            $window.Top = if ($Immediate) { $target } else { $window.Top + (($target - $window.Top) * $factor) }
        }
        'top' {
            $target = $area.Top - (44 * $script:PetScale) - $peekOffset
            $factor = if (Test-HoverActive) { 0.42 } else { 0.18 }
            $window.Top = if ($Immediate) { $target } else { $window.Top + (($target - $window.Top) * $factor) }
        }
        'left' {
            $target = $area.Left - (48 * $script:PetScale) - $peekOffset
            $factor = if (Test-HoverActive) { 0.42 } else { 0.18 }
            $window.Left = if ($Immediate) { $target } else { $window.Left + (($target - $window.Left) * $factor) }
        }
        'right' {
            $target = $area.Right - (80 * $script:PetScale) + $peekOffset
            $factor = if (Test-HoverActive) { 0.42 } else { 0.18 }
            $window.Left = if ($Immediate) { $target } else { $window.Left + (($target - $window.Left) * $factor) }
        }
    }

    if ($script:WallWalking) {
        if ([datetime]::Now -ge $script:NextDirectionChange) {
            $script:WallDirection = if ((Get-Random -Minimum 0 -Maximum 2) -eq 0) { -1 } else { 1 }
            $script:NextDirectionChange = [datetime]::Now.AddSeconds((Get-Random -Minimum 4 -Maximum 10))
        }
        $step = 0.75 * $script:AnimationSpeed * $script:WallDirection
        if ($script:AttachedWall -in @('top', 'bottom')) {
            $min = [double]$area.Left
            $max = [double]($area.Right - $window.Width)
            if ($script:AttachedWall -eq 'top') {
                $max = [math]::Max($min, $max - [math]::Max(220, 180 * $script:PetScale))
            }
            $window.Left += $step
            if ($window.Left -le $min -or $window.Left -ge $max) {
                $window.Left = [math]::Max($min, [math]::Min($max, $window.Left))
                $script:WallDirection *= -1
            }
        } else {
            $min = [double]$area.Top
            $max = [double]($area.Bottom - $window.Height)
            if ($script:AttachedWall -eq 'right') {
                $min = [math]::Min($max, $min + [math]::Max(110, 80 * $script:PetScale))
            }
            $window.Top += $step
            if ($window.Top -le $min -or $window.Top -ge $max) {
                $window.Top = [math]::Max($min, [math]::Min($max, $window.Top))
                $script:WallDirection *= -1
            }
        }
    }
    Protect-TopRightCorner $area
    if ($script:NotificationId) { Position-DialogWindow }
}

function Open-ClaudeInVSCode {
    try {
        $windows = Get-Process -Name 'Code' -ErrorAction SilentlyContinue |
            Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero }
        $codeWindow = $windows | Where-Object {
            $script:WorkspaceName -and $_.MainWindowTitle -like "*$($script:WorkspaceName)*"
        } | Select-Object -First 1
        if (-not $codeWindow) { $codeWindow = $windows | Select-Object -First 1 }
        if ($codeWindow) {
            [ClaudePetWindowFocus]::ShowWindowAsync($codeWindow.MainWindowHandle, 9) | Out-Null
            [ClaudePetWindowFocus]::SetForegroundWindow($codeWindow.MainWindowHandle) | Out-Null
        }
        $actionJson = @{ type = 'openClaude'; notificationId = $script:NotificationId } |
            ConvertTo-Json -Compress
        [IO.File]::WriteAllText($ActionFile, $actionJson, [Text.UTF8Encoding]::new($false))
        $script:NotificationId = ''
        $script:NotificationTitle = ''
        $script:NotificationText = ''
        Update-WindowDimensions
        Draw-Pet
    } catch { }
}

function Dismiss-Notification {
    if (-not $script:NotificationId) { return }
    try {
        $actionJson = @{ type = 'dismiss'; notificationId = $script:NotificationId } |
            ConvertTo-Json -Compress
        [IO.File]::WriteAllText($ActionFile, $actionJson, [Text.UTF8Encoding]::new($false))
    } catch { }
    $script:NotificationId = ''
    $script:NotificationKind = ''
    $script:NotificationTitle = ''
    $script:NotificationText = ''
    $script:DialogProgress = 0.0
    Update-WindowDimensions
    Draw-Pet
}

function Test-IsTerminalProcess([string]$Name) {
    return $Name -match '^(WindowsTerminal|powershell|pwsh|cmd|ConEmu64|wezterm-gui|alacritty|mintty|Hyper|Tabby|FluentTerminal)$'
}

function Remember-ForegroundTerminal {
    try {
        $handle = [ClaudePetWindowFocus]::GetForegroundWindow()
        if ($handle -eq [IntPtr]::Zero) { return }
        [uint32]$processId = 0
        [ClaudePetWindowFocus]::GetWindowThreadProcessId($handle, [ref]$processId) | Out-Null
        if ($processId -eq $PID) { return }
        $process = Get-Process -Id $processId -ErrorAction Stop
        if (Test-IsTerminalProcess $process.ProcessName) {
            $script:LastTerminalHandle = $handle
            $script:LastTerminalProcessId = $processId
        }
    } catch { }
}

function Focus-ExternalClaudeTerminal {
    try {
        if ($script:LastTerminalProcessId) {
            $remembered = Get-Process -Id $script:LastTerminalProcessId -ErrorAction SilentlyContinue
            if ($remembered -and $remembered.MainWindowHandle -ne [IntPtr]::Zero) {
                [ClaudePetWindowFocus]::ShowWindowAsync($remembered.MainWindowHandle, 9) | Out-Null
                [ClaudePetWindowFocus]::SetForegroundWindow($remembered.MainWindowHandle) | Out-Null
                return $true
            }
        }

        $candidates = Get-Process -ErrorAction SilentlyContinue | Where-Object {
            $_.Id -ne $PID -and $_.MainWindowHandle -ne [IntPtr]::Zero -and
            (Test-IsTerminalProcess $_.ProcessName)
        }
        $terminal = $candidates | Sort-Object `
            @{ Expression = { if ($_.MainWindowTitle -match 'claude') { 0 } else { 1 } } },
            @{ Expression = { $_.StartTime }; Descending = $true } | Select-Object -First 1
        if ($terminal) {
            [ClaudePetWindowFocus]::ShowWindowAsync($terminal.MainWindowHandle, 9) | Out-Null
            [ClaudePetWindowFocus]::SetForegroundWindow($terminal.MainWindowHandle) | Out-Null
            return $true
        }
    } catch { }
    return $false
}

function Handle-NotificationBodyClick {
    switch ($script:DialogClickAction) {
        'vscodeTerminal' { Open-ClaudeInVSCode }
        'dismiss' { Dismiss-Notification }
        default {
            Focus-ExternalClaudeTerminal | Out-Null
            Dismiss-Notification
        }
    }
}

function Open-ClaudePetSettings {
    try {
        $actionJson = @{ type = 'openSettings' } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($ActionFile, $actionJson, [Text.UTF8Encoding]::new($false))
        $windows = Get-Process -Name 'Code' -ErrorAction SilentlyContinue |
            Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero }
        $codeWindow = $windows | Where-Object {
            $script:WorkspaceName -and $_.MainWindowTitle -like "*$($script:WorkspaceName)*"
        } | Select-Object -First 1
        if (-not $codeWindow) { $codeWindow = $windows | Select-Object -First 1 }
        if ($codeWindow) {
            [ClaudePetWindowFocus]::ShowWindowAsync($codeWindow.MainWindowHandle, 9) | Out-Null
            [ClaudePetWindowFocus]::SetForegroundWindow($codeWindow.MainWindowHandle) | Out-Null
        }
    } catch { }
}

function Read-PetStatus {
    if (-not (Test-Path -LiteralPath $StatusFile)) { return }
    try {
        $item = Get-Item -LiteralPath $StatusFile
        if ($item.LastWriteTime -le $script:LastStatusRead) { return }
        $data = [IO.File]::ReadAllText($StatusFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
        $script:PetState = [string]$data.status
        if ($data.color) { $script:PetColor = [string]$data.color }
        if ($data.scale) {
            $script:PetScale = [math]::Max(0.6, [math]::Min(3.0, [double]$data.scale))
            Update-WindowDimensions
            Apply-PetOrientation
        }
        if ($data.animationSpeed) {
            $script:AnimationSpeed = [math]::Max(0.25, [math]::Min(3.0, [double]$data.animationSpeed))
            $animationTimer.Interval = [TimeSpan]::FromMilliseconds(130 / $script:AnimationSpeed)
        }
        $script:WallWalking = [bool]$data.wallWalking
        $script:HideAtEdgeWhenIdle = [bool]$data.hideAtEdgeWhenIdle
        if ($data.dialogClickAction) { $script:DialogClickAction = [string]$data.dialogClickAction }
        if ($data.dialogFontScale) {
            $script:DialogFontScale = [math]::Max(0.8, [math]::Min(2.0, [double]$data.dialogFontScale))
        }
        if ($data.agentCount) { $script:AgentCount = [math]::Max(1, [int]$data.agentCount) }
        if ($data.notification) {
            $newNotificationId = [string]$data.notification.id
            if ($newNotificationId -ne $script:LastNotificationId) { $script:DialogProgress = 0.0 }
            $script:NotificationId = [string]$data.notification.id
            $script:NotificationKind = [string]$data.notification.kind
            $script:NotificationTitle = [string]$data.notification.title
            $script:NotificationText = [string]$data.notification.text
            $script:LastNotificationId = $newNotificationId
        } else {
            $script:NotificationId = ''
            $script:NotificationKind = ''
            $script:NotificationTitle = ''
            $script:NotificationText = ''
            $script:LastNotificationId = ''
            $script:DialogProgress = 0.0
            $dialogCanvas.Opacity = 1.0
            $dialogCanvas.RenderTransform = $null
        }
        Update-WindowDimensions
        $window.Topmost = [bool]$data.alwaysOnTop
        $dialogWindow.Topmost = [bool]$data.alwaysOnTop
        if ($data.workspaceName) { $script:WorkspaceName = [string]$data.workspaceName }
        $script:LastStatusRead = $item.LastWriteTime
    } catch {
        # The extension replaces this file atomically. A partial read simply retries.
    }
}

function Save-Position {
    try {
        $positionJson = @{
            left = $window.Left
            top = $window.Top
            wall = $script:AttachedWall
            dialogMinimized = $script:DialogMinimized
        } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($script:PositionFile, $positionJson, [Text.UTF8Encoding]::new($false))
    } catch { }
}

$window.Add_SourceInitialized({
    try {
        if (Test-Path -LiteralPath $script:PositionFile) {
            $saved = [IO.File]::ReadAllText($script:PositionFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
            $window.Left = [double]$saved.left
            $window.Top = [double]$saved.top
            if ($saved.wall) { Set-AttachedWall ([string]$saved.wall) $false }
            if ($null -ne $saved.dialogMinimized) { $script:DialogMinimized = [bool]$saved.dialogMinimized }
        } else {
            $area = [Windows.SystemParameters]::WorkArea
            $window.Left = $area.Right - $window.Width - 24
            $window.Top = $area.Bottom - $window.Height - 24
        }
        if ($script:AttachedWall -ne 'none') { Update-EdgePosition $true }
        Protect-TopRightCorner (Get-CurrentWorkArea)
    } catch { }
})

$window.Add_MouseLeftButtonDown({
    param($sender, $eventArgs)
    $script:IsDragging = $true
    try { $window.DragMove() } catch { }
    $script:IsDragging = $false
    Snap-ToNearestWall
})
$dialogCanvas.Add_PreviewMouseLeftButtonDown({
    param($sender, $eventArgs)
    $point = $eventArgs.GetPosition($dialogCanvas)
    if ($point.X -le 22 -and $point.Y -le 22) { Dismiss-Notification }
    elseif ($point.X -le 46 -and $point.Y -le 22) { Toggle-DialogPinned }
    else { Handle-NotificationBodyClick }
    $eventArgs.Handled = $true
})
$dialogCanvas.Add_MouseEnter({
    $script:IsDialogHovered = $true
    $script:HoverUntil = [datetime]::Now.AddSeconds(2)
})
$dialogCanvas.Add_MouseLeave({
    $script:IsDialogHovered = $false
    $script:HoverUntil = [datetime]::Now.AddSeconds(1.2)
})
$petCanvas.Add_MouseEnter({
    $script:IsHovered = $true
    $script:HoverUntil = [datetime]::Now.AddSeconds(2)
    Update-EdgePosition $false
})
$petCanvas.Add_MouseLeave({
    $script:IsHovered = $false
    $script:HoverUntil = [datetime]::Now.AddSeconds(1.5)
})
$window.Add_MouseLeftButtonUp({ Save-Position })
$window.Add_Closed({
    Save-Position
    try { $dialogWindow.Close() } catch { }
})

$menu = New-Object Windows.Controls.ContextMenu
$topItem = New-Object Windows.Controls.MenuItem
$topItem.Header = 'Always on top'
$topItem.IsCheckable = $true
$topItem.IsChecked = $true
$topItem.Add_Click({
    $window.Topmost = $topItem.IsChecked
    $dialogWindow.Topmost = $topItem.IsChecked
})
$menu.Items.Add($topItem) | Out-Null
$settingsItem = New-Object Windows.Controls.MenuItem
$settingsItem.Header = 'Pet settings...'
$settingsItem.Add_Click({ Open-ClaudePetSettings })
$menu.Items.Add($settingsItem) | Out-Null
$closeItem = New-Object Windows.Controls.MenuItem
$closeItem.Header = 'Hide Claude Pet'
$closeItem.Add_Click({ $window.Close() })
$menu.Items.Add($closeItem) | Out-Null
$root.ContextMenu = $menu

$animationTimer = New-Object Windows.Threading.DispatcherTimer
$animationTimer.Interval = [TimeSpan]::FromMilliseconds(130)
$animationTimer.Add_Tick({
    $script:Frame++
    Draw-Pet
})

$movementTimer = New-Object Windows.Threading.DispatcherTimer
$movementTimer.Interval = [TimeSpan]::FromMilliseconds(33)
$movementTimer.Add_Tick({ Update-EdgePosition $false })

$statusTimer = New-Object Windows.Threading.DispatcherTimer
$statusTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$statusTimer.Add_Tick({
    Read-PetStatus
    Remember-ForegroundTerminal
    try { Get-Process -Id $ParentPid -ErrorAction Stop | Out-Null }
    catch { $window.Close() }
})

Read-PetStatus
Draw-Pet
$animationTimer.Start()
$movementTimer.Start()
$statusTimer.Start()
$window.ShowDialog() | Out-Null
$script:SingleInstanceMutex.ReleaseMutex()
$script:SingleInstanceMutex.Dispose()
