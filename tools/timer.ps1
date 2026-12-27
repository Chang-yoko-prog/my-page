# 25分の作業と5分の休みを数える小さな窓。休みになると猫が伸びをする。
# 動かす: tools\timer.cmd　止める: 窓の「×」
param([double]$WorkMinutes = 25, [double]$RestMinutes = 5)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# 窓は一つだけ
$isNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\NekoJukuTimerNeko', [ref]$isNew)
if (-not $isNew) { $mutex.Dispose(); return }

$workBack = [System.Drawing.Color]::FromArgb(255, 246, 232)
$restBack = [System.Drawing.Color]::FromArgb(223, 242, 226)
$ink      = [System.Drawing.Color]::FromArgb(60, 40, 30)
$furColor = [System.Drawing.Color]::FromArgb(245, 166, 80)
$legColor = [System.Drawing.Color]::FromArgb(226, 142, 58)

$state = @{
    Rest    = $false                                   # 休み中か
    Running = $false
    Left    = [TimeSpan]::FromMinutes($WorkMinutes)    # 止めている時の残り
    Due     = Get-Date
    Folded  = $false
    Anim    = [System.Diagnostics.Stopwatch]::new()
    Drag    = $null
}

function New-Pt($x, $y) { [System.Drawing.PointF]::new([single]$x, [single]$y) }
function Get-Mix($a, $b, $t) { $a + ($b - $a) * $t }

# 伸び具合（0=立つ 1=伸びきる）。約4.4秒でひと伸び
function Get-Stretch([double]$sec) {
    $t = $sec % 4.4
    if     ($t -lt 0.6) { $v = 0 }
    elseif ($t -lt 1.8) { $v = ($t - 0.6) / 1.2 }
    elseif ($t -lt 3.2) { $v = 1 }
    else                { $v = 1 - ($t - 3.2) / 1.2 }
    return $v * $v * (3 - 2 * $v)
}

function Show-Head($g, $x, $y, $closed) {
    $fur = [System.Drawing.SolidBrush]::new($furColor)
    $dark = [System.Drawing.SolidBrush]::new($ink)
    $pen = [System.Drawing.Pen]::new($ink, 2)
    $g.FillPolygon($fur, [System.Drawing.PointF[]]@((New-Pt ($x-17) ($y-24)), (New-Pt ($x-2) ($y-13)), (New-Pt ($x-17) ($y-2))))
    $g.FillPolygon($fur, [System.Drawing.PointF[]]@((New-Pt ($x+17) ($y-24)), (New-Pt ($x+2) ($y-13)), (New-Pt ($x+17) ($y-2))))
    $g.FillEllipse($fur, [single]($x-19), [single]($y-16), [single]38, [single]32)
    if ($closed) {
        $g.DrawArc($pen, [single]($x-12), [single]($y-5), [single]8, [single]6, [single]0, [single]180)
        $g.DrawArc($pen, [single]($x+4),  [single]($y-5), [single]8, [single]6, [single]0, [single]180)
    } else {
        $g.FillEllipse($dark, [single]($x-10), [single]($y-5), [single]5, [single]7)
        $g.FillEllipse($dark, [single]($x+5),  [single]($y-5), [single]5, [single]7)
    }
    $g.FillEllipse($dark, [single]($x-2), [single]($y+4), [single]4, [single]3)
    $fur, $dark, $pen | ForEach-Object { $_.Dispose() }
}

function New-RoundPen($color, $width) {
    $p = [System.Drawing.Pen]::new($color, [single]$width)
    $p.StartCap = 'Round'; $p.EndCap = 'Round'; $p.LineJoin = 'Round'
    return $p
}

# 休み: お尻を上げ、前足を伸ばして、ぐーっと
function Show-StretchCat($g, [double]$sec) {
    $v = Get-Stretch $sec
    $shake = if ($v -ge 1) { [Math]::Sin($sec * 40) * 0.6 } else { 0 }
    $body = New-RoundPen $furColor 32
    $leg  = New-RoundPen $legColor 10
    $tail = New-RoundPen $furColor 8
    $hipY = Get-Mix 66 58 $v
    $chX  = Get-Mix 128 134 $v
    $chY  = (Get-Mix 66 88 $v) + $shake
    $pawX = Get-Mix 130 184 $v
    $sway = [Math]::Sin($sec * 2.5) * 5
    $g.DrawCurve($tail, [System.Drawing.PointF[]]@((New-Pt 62 $hipY), (New-Pt (42 - $sway / 2) ($hipY - 18)), (New-Pt (46 + $sway) ($hipY - 44))))
    $g.DrawLine($leg, (New-Pt 62 $hipY), (New-Pt 60 110))
    $g.DrawLine($leg, (New-Pt 74 $hipY), (New-Pt 76 110))
    $g.DrawLine($leg, (New-Pt ($chX - 8) $chY), (New-Pt ($pawX - 14) 110))
    $g.DrawLine($leg, (New-Pt $chX $chY), (New-Pt $pawX 110))
    $g.DrawCurve($body, [System.Drawing.PointF[]]@((New-Pt 70 $hipY), (New-Pt 100 (Get-Mix 65 76 $v)), (New-Pt $chX $chY)))
    Show-Head $g (Get-Mix 146 160 $v) ((Get-Mix 42 80 $v) + $shake) ($v -gt 0.5)
    $body, $leg, $tail | ForEach-Object { $_.Dispose() }
}

# 作業中: 邪魔をしないよう、丸くなって眠る（動かない）
function Show-SleepCat($g) {
    $fur = [System.Drawing.SolidBrush]::new($furColor)
    $tail = New-RoundPen $legColor 9
    $g.FillEllipse($fur, 58, 58, 108, 56)
    $g.DrawCurve($tail, [System.Drawing.PointF[]]@((New-Pt 68 98), (New-Pt 92 109), (New-Pt 124 108)))
    Show-Head $g 148 88 $true
    $fur, $tail | ForEach-Object { $_.Dispose() }
}

function New-Btn($text, $x, $y, $w, $h) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.SetBounds($x, $y, $w, $h)
    $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderSize = 0
    $b.ForeColor = $ink; $b.TabStop = $false
    $form.Controls.Add($b)
    return $b
}

$form = New-Object System.Windows.Forms.Form
$form.Text = '猫の時計'
$form.FormBorderStyle = 'None'
$form.AutoScaleMode = 'None'
$form.StartPosition = 'Manual'
$form.MaximizeBox = $false
$form.TopMost = $true
$form.Font = New-Object System.Drawing.Font('Yu Gothic UI', 9)

$head = New-Object System.Windows.Forms.Label
$head.SetBounds(8, 4, 96, 24)
$head.TextAlign = 'MiddleLeft'; $head.ForeColor = $ink
$head.Font = New-Object System.Drawing.Font('Yu Gothic UI', 10, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($head)

$pinBtn   = New-Btn '手前●' 104 4 56 24
$foldBtn  = New-Btn '－' 162 4 28 24
$closeBtn = New-Btn '×' 192 4 28 24

$pic = New-Object System.Windows.Forms.PictureBox
$pic.SetBounds(0, 30, 224, 118)
$form.Controls.Add($pic)

$big = New-Object System.Windows.Forms.Label
$big.SetBounds(0, 148, 224, 46)
$big.TextAlign = 'MiddleCenter'; $big.ForeColor = $ink
$big.Font = New-Object System.Drawing.Font('Yu Gothic UI', 24, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($big)

$goBtn    = New-Btn '開始' 12 198 64 28
$skipBtn  = New-Btn '次へ' 80 198 64 28
$resetBtn = New-Btn '最初から' 148 198 64 28

function Update-View {
    if ($state.Running) { $state.Left = $state.Due - (Get-Date) }
    $sec = [int][Math]::Max(0, [Math]::Ceiling($state.Left.TotalSeconds))
    $time = '{0:00}:{1:00}' -f [Math]::Floor($sec / 60), ($sec % 60)
    $name = if ($state.Rest) { '休み' } else { '作業' }
    $headText = if ($state.Folded) { "$name $time" } else { $name }
    if ($head.Text -ne $headText) { $head.Text = $headText }
    if ($big.Text -ne $time) { $big.Text = $time }
    $goText = if ($state.Running) { '一時停止' } else { '開始' }
    if ($goBtn.Text -ne $goText) { $goBtn.Text = $goText }
}

function Set-Phase([bool]$rest) {
    $state.Rest = $rest
    $minutes = if ($rest) { $RestMinutes } else { $WorkMinutes }
    $state.Left = [TimeSpan]::FromMinutes($minutes)
    $state.Due = (Get-Date).AddMinutes($minutes)
    $form.BackColor = if ($rest) { $restBack } else { $workBack }
    $state.Anim.Reset()
    if ($rest -and $state.Running) { $state.Anim.Start() }
    $pic.Invalidate()
    Update-View
}

function Set-Running([bool]$on) {
    if ($on) { $state.Due = (Get-Date) + $state.Left }
    elseif ($state.Running) { $state.Left = $state.Due - (Get-Date) }
    $state.Running = $on
    if ($on -and $state.Rest) { $state.Anim.Start() } else { $state.Anim.Stop() }
    Update-View
}

# 右下の角を動かさずに畳む・開く。画面の外へは出さない
function Set-Folded([bool]$fold) {
    $right = $form.Right; $bottom = $form.Bottom
    $state.Folded = $fold
    foreach ($c in $pic, $big, $goBtn, $skipBtn, $resetBtn, $pinBtn, $closeBtn) { $c.Visible = -not $fold }
    if ($fold) { $w = 136; $h = 32; $foldBtn.Left = 106; $foldBtn.Text = '＋' }
    else       { $w = 224; $h = 234; $foldBtn.Left = 162; $foldBtn.Text = '－' }
    $area = [System.Windows.Forms.Screen]::FromControl($form).WorkingArea
    $x = [Math]::Max($area.Left, [Math]::Min($right - $w, $area.Right - $w))
    $y = [Math]::Max($area.Top, [Math]::Min($bottom - $h, $area.Bottom - $h))
    $form.SetBounds($x, $y, $w, $h)
    Update-View
}

$pic.add_Paint({
    $g = $_.Graphics
    $g.SmoothingMode = 'AntiAlias'
    if ($state.Rest) { Show-StretchCat $g $state.Anim.Elapsed.TotalSeconds } else { Show-SleepCat $g }
})

$goBtn.add_Click({ Set-Running (-not $state.Running) })
$skipBtn.add_Click({ Set-Phase (-not $state.Rest) })
$resetBtn.add_Click({ Set-Running $false; Set-Phase $false })
$foldBtn.add_Click({ Set-Folded (-not $state.Folded) })
$closeBtn.add_Click({ $form.Close() })
$pinBtn.add_Click({
    $form.TopMost = -not $form.TopMost
    $pinBtn.Text = if ($form.TopMost) { '手前●' } else { '手前○' }
})

# 窓のどこでもつかんで動かせる
foreach ($c in $form, $head, $pic, $big) {
    $c.add_MouseDown({ if ($_.Button -eq 'Left') {
        $m = [System.Windows.Forms.Cursor]::Position
        $state.Drag = [System.Drawing.Point]::new($m.X - $form.Left, $m.Y - $form.Top) } })
    $c.add_MouseMove({ if ($state.Drag) {
        $m = [System.Windows.Forms.Cursor]::Position
        $form.Location = [System.Drawing.Point]::new($m.X - $state.Drag.X, $m.Y - $state.Drag.Y) } })
    $c.add_MouseUp({ $state.Drag = $null })
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 50
$timer.add_Tick({
    if (-not $state.Running) { return }
    if ((Get-Date) -ge $state.Due) {
        Set-Phase (-not $state.Rest)
        [System.Media.SystemSounds]::Asterisk.Play()
    }
    Update-View
    if ($state.Rest -and -not $state.Folded) { $pic.Invalidate() }
})

try {
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.SetBounds($area.Right - 240, $area.Bottom - 250, 224, 234)
    Set-Phase $false
    $timer.Start()
    [System.Windows.Forms.Application]::Run($form)
} finally {
    $timer.Dispose()
    $form.Dispose()
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}