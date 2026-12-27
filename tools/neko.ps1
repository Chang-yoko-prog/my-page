# タスクトレイに住む猫。1時間ごとに「水を飲もう」と知らせる。
# 動かす: tools\neko.cmd　止める: 猫を右クリック →「おやすみ（終了）」
param([double]$Minutes = 60)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# 猫は一匹だけ
$isNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\NekoJukuMizuNeko', [ref]$isNew)
if (-not $isNew) { $mutex.Dispose(); return }

function New-CatBitmap {
    $bmp = New-Object System.Drawing.Bitmap 32, 32
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $fur  = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(245, 166, 80))
    $pink = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 205, 195))
    $dark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(60, 40, 30))
    $pen  = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(60, 40, 30)), 1.5
    # 耳
    $g.FillPolygon($fur,  [System.Drawing.Point[]]@('3,1', '15,9', '3,18'))
    $g.FillPolygon($fur,  [System.Drawing.Point[]]@('28,1', '16,9', '28,18'))
    $g.FillPolygon($pink, [System.Drawing.Point[]]@('6,6', '11,9', '6,13'))
    $g.FillPolygon($pink, [System.Drawing.Point[]]@('25,6', '20,9', '25,13'))
    # 顔・目・鼻・口
    $g.FillEllipse($fur, 1, 7, 29, 24)
    $g.FillEllipse($dark, 8, 15, 4, 6)
    $g.FillEllipse($dark, 19, 15, 4, 6)
    $g.FillEllipse($dark, 14, 21, 3, 2)
    $g.DrawArc($pen, 11, 21, 5, 5, 0, 180)
    $g.DrawArc($pen, 15, 21, 5, 5, 0, 180)
    $fur, $pink, $dark, $pen, $g | ForEach-Object { $_.Dispose() }
    return $bmp
}

$state = @{ Due = Get-Date; Count = 0 }

function Restart-Hour {
    $state.Due = (Get-Date).AddMinutes($Minutes)
    $tray.Text = '猫：つぎの水は ' + $state.Due.ToString('HH:mm')
}

$bmp  = New-CatBitmap
$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Items.Add('水を飲んだ（1時間を数え直す）').add_Click({ Restart-Hour })
$menu.Items.Add('おやすみ（終了）').add_Click({ [System.Windows.Forms.Application]::Exit() })
$tray.ContextMenuStrip = $menu

# 知らせか猫を押したら、数え直す
$tray.add_BalloonTipClicked({ Restart-Hour })
$tray.add_MouseClick({ if ($_.Button -eq 'Left') { Restart-Hour } })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.add_Tick({
    if ((Get-Date) -ge $state.Due) {
        Restart-Hour
        $state.Count++
        $tray.ShowBalloonTip(10000, '猫より', '水を飲もう', 'None')
    }
})

try {
    Restart-Hour
    $tray.Visible = $true
    $timer.Start()
    [System.Windows.Forms.Application]::Run()
} finally {
    $timer.Dispose()
    $tray.Visible = $false
    $tray.Dispose()
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}