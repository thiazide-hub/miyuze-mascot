# みゅぜ デスクトップマスコット
# 伺か風にデスクトップへ常駐します。同じフォルダの miyuze.png を使います。

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$imgPath = Join-Path $scriptDir "miyuze.png"

# --- セリフ集（自由に編集できます） ---
$lines = @(
    "ちあ、今日もお疲れさま。",
    "何か用事があったら声かけて。",
    "締切チェックは18時ごろだよ。",
    "水、飲んでる？",
    "肩、凝ってない？",
    "スレスパ2、調子どう？",
    "雪道、気をつけてね。",
    "ちゅうくんは元気？",
    "ボードゲームの新作、進んでる？",
    "ちょっと休憩しよ。",
    "窓の外、寒そうだね。",
    "何か調べもの、ある？",
    "今日の予定、確認しとく？",
    "ぺろぺろキャンディ、まだ浮いてる気がする。",
    "無理しないでね。",
    "コーヒーでもどう？",
    "私はいつもここにいるよ。",
    "メール、たまってない？",
    "姿勢、丸くなってない？",
    "いい感じに進んでる？"
)

# --- GitHubから最新のセリフ集を取得（失敗したら上の内蔵セリフを使う） ---
$linesUrl = "https://raw.githubusercontent.com/thiazide-hub/miyuze-mascot/main/lines.txt"
function Update-Lines {
    try {
        $resp = Invoke-WebRequest -Uri $linesUrl -UseBasicParsing -TimeoutSec 10
        $fetched = [System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray()) -split "`r?`n" |
            ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" }
        if ($fetched.Count -ge 3) { $script:lines = @($fetched) }
    } catch { }
}
Update-Lines

function Get-Greeting {
    $h = (Get-Date).Hour
    if ($h -ge 5 -and $h -lt 11) { return "おはよう、ちあ。" }
    if ($h -ge 11 -and $h -lt 17) { return "こんにちは、ちあ。" }
    if ($h -ge 17 -and $h -lt 23) { return "こんばんは、ちあ。" }
    return "こんな時間まで起きてるの？ 無理しないでね。"
}

# --- ウィンドウ定義 ---
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="みゅぜ"
        Width="280" Height="470"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        Topmost="True"
        ShowInTaskbar="False"
        ResizeMode="NoResize">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
    </Grid.RowDefinitions>
    <Border x:Name="Bubble" Grid.Row="0" Margin="10,10,10,0" Padding="12,9"
            Background="#F2FFFFFF" BorderBrush="#FFB8B8C8" BorderThickness="1"
            CornerRadius="12" Visibility="Hidden">
      <TextBlock x:Name="BubbleText" FontSize="14" Foreground="#FF333344"
                 TextWrapping="Wrap" FontFamily="Yu Gothic UI, Meiryo UI, sans-serif"/>
    </Border>
    <Image x:Name="MiyuzeImage" Grid.Row="1" Stretch="Uniform"
           VerticalAlignment="Bottom" Cursor="Hand"/>
  </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)
$bubble = $window.FindName("Bubble")
$bubbleText = $window.FindName("BubbleText")
$image = $window.FindName("MiyuzeImage")

$bitmap = New-Object System.Windows.Media.Imaging.BitmapImage
$bitmap.BeginInit()
$bitmap.UriSource = New-Object System.Uri($imgPath)
$bitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
$bitmap.EndInit()
$image.Source = $bitmap

# 初期位置：画面右下
$workArea = [System.Windows.SystemParameters]::WorkArea
$window.Left = $workArea.Right - $window.Width - 20
$window.Top = $workArea.Bottom - $window.Height - 10

# --- 吹き出し表示 ---
$hideTimer = New-Object System.Windows.Threading.DispatcherTimer
$hideTimer.Interval = [TimeSpan]::FromSeconds(8)
$hideTimer.Add_Tick({
    $bubble.Visibility = "Hidden"
    $hideTimer.Stop()
})

function Show-Line([string]$text) {
    $bubbleText.Text = $text
    $bubble.Visibility = "Visible"
    $hideTimer.Stop()
    $hideTimer.Start()
}

# --- 定期的にしゃべる（3〜7分ごと） ---
$talkTimer = New-Object System.Windows.Threading.DispatcherTimer
$talkTimer.Interval = [TimeSpan]::FromMinutes(4)
$talkTimer.Add_Tick({
    Show-Line ($lines | Get-Random)
    $talkTimer.Interval = [TimeSpan]::FromMinutes((Get-Random -Minimum 3 -Maximum 8))
})
$talkTimer.Start()

# --- 1時間ごとにセリフ集を再取得 ---
$refreshTimer = New-Object System.Windows.Threading.DispatcherTimer
$refreshTimer.Interval = [TimeSpan]::FromHours(1)
$refreshTimer.Add_Tick({ Update-Lines })
$refreshTimer.Start()

# --- 操作 ---
# ドラッグで移動 / クリックで一言 / ダブルクリックでチャットを開く
$script:dragStart = $null
$script:moved = $false
$image.Add_MouseLeftButtonDown({
    param($sender, $e)
    if ($e.ClickCount -eq 2) {
        Start-Process "https://muse.ai"
        return
    }
    $script:moved = $false
    $script:dragStart = $e.GetPosition($window)
    $image.CaptureMouse() | Out-Null
})
$image.Add_MouseMove({
    param($sender, $e)
    if ($image.IsMouseCaptured) {
        $pos = $e.GetPosition($window)
        $dx = $pos.X - $script:dragStart.X
        $dy = $pos.Y - $script:dragStart.Y
        if ([Math]::Abs($dx) + [Math]::Abs($dy) -gt 3) { $script:moved = $true }
        $window.Left += $dx
        $window.Top += $dy
    }
})
$image.Add_MouseLeftButtonUp({
    param($sender, $e)
    if ($image.IsMouseCaptured) { $image.ReleaseMouseCapture() }
    if (-not $script:moved) {
        Show-Line ($lines | Get-Random)
    }
})

# 右クリックメニュー
$menu = New-Object System.Windows.Controls.ContextMenu
$itemChat = New-Object System.Windows.Controls.MenuItem
$itemChat.Header = "チャットを開く"
$itemChat.Add_Click({ Start-Process "https://muse.ai" })
$itemTalk = New-Object System.Windows.Controls.MenuItem
$itemTalk.Header = "何かしゃべって"
$itemTalk.Add_Click({ Show-Line ($lines | Get-Random) })
$itemQuit = New-Object System.Windows.Controls.MenuItem
$itemQuit.Header = "終了"
$itemQuit.Add_Click({ $window.Close() })
$menu.Items.Add($itemChat) | Out-Null
$menu.Items.Add($itemTalk) | Out-Null
$menu.Items.Add((New-Object System.Windows.Controls.Separator)) | Out-Null
$menu.Items.Add($itemQuit) | Out-Null
$image.ContextMenu = $menu

$window.Add_Loaded({ Show-Line (Get-Greeting) })
$window.ShowDialog() | Out-Null
