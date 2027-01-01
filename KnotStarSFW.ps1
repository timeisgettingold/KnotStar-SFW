# One launcher, four versions. edition.json decides the name, colors, words and art.
# Starts the game through the build in the picked folder (VODKA and others, see app\Builds.ps1), shows how far it has loaded, and stops it again.
# Settings are saved beside this script. WPF and PowerShell 5.1, nothing to install.
param(
    [string]$VodkaDir = (Join-Path $PSScriptRoot 'vodka'),
    [string]$GameDir = '',
    [string]$CacheDir = $(if (Test-Path -LiteralPath 'D:\vodka-cache') { 'D:\vodka-cache' } else { Join-Path $PSScriptRoot 'cache' }),
    [string]$Console = 'series-s',
    [string]$Resolution = '1920x1080',
    [int]$FrameRate = 60,
    # Extra switches for the build, 'NAME=value;...'. The default skips optional GPU copies under 1 GiB of free RAM.
    [string]$Switches = 'LARP_HOST_RAM_FLOOR_MB=1024',
    [switch]$Play,   # goes straight into the game, for shortcuts and Steam
    [switch]$CloseAfter,   # closes the launcher once the game has closed, unless it crashed
    [switch]$Jumpscare,   # always shows the rare one, to see what it looks like
    [switch]$NoShow   # builds the window without opening it, for the tests
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
trap { if ($NoShow) { break }; [Windows.MessageBox]::Show("The launcher couldn't start. $($_.Exception.Message)", 'Launcher') | Out-Null; exit 1 }
$Root = $PSScriptRoot
# The packer fills these in. Together with the launcher's own scripts they open assets.pack (see app\Vault.ps1).
$Seal = 'StWkTNDKKl00Emeds/pjhlezAAFlzNu2Rvdymm811LY='
$SealKey = '<RSAKeyValue><Modulus>1rr/+F5GlQw2zpCF5+LxxgHWkcDpJfLR61WoEXZiSehn9Sb4bNSlgkSqRdr1Q1VEc0znOFgiayhfI4/RuFA6rrLeGUQbo0vFgiGxlFbdH7k6H4jn1if6wE6HCE6ID2wulZHKFMcNHBlp6rUZSaT7LgcAkHlTa7m/eKV3idSNPBOuqdF81ucCJuh2QEEz17ozrPX6sFre7iOoN2IhNFojs5nGfrEjosR1Q7HqYjDSiEViGmvO89Hq9S9VG2dZ33Sx16NdU5WfxMY1RAXQe3OBeyFVbzut4vcK9K8hBU4cbJqITrpswAkG8yrxgKtGbzFSsvbmsPXkx9Fk8YoQoOjB4E0EkHnSveSYYA5MOluLl4WJqW02/9aRG2C1nUzUVuLDMQxNmu0ke1VyLY9+itz+mBk1d1hbsbn2SmmW73doU4GWvRzf+UlPU1yqEN5HomQFHHl/IKPM4XvcmYxXWMIY2oEsJxCQBaULkYYMfq4aLKgR4nKSIUle9FWvYqgF2zdp</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>'
$SealScript = $PSCommandPath
. (Join-Path $Root 'app\Look.ps1')
. (Join-Path $Root 'app\SheetButton.ps1')
. (Join-Path $Root 'app\Builds.ps1')
. (Join-Path $Root 'app\Mods.ps1')
. (Join-Path $Root 'app\Runs.ps1')
. (Join-Path $Root 'app\Finding.ps1')
. (Join-Path $Root 'app\Update.ps1')   # also hides any art an artist asked to pull
. (Join-Path $Root 'app\ModUpdates.ps1')
if ($Ed.bundled) { . (Join-Path $Root 'app\Bundled.ps1') }
$Words = $Ed.text
$settingsPath = Join-Path $Root $Ed.settings
$given = @($PSBoundParameters.Keys)   # anything asked for on the command line beats the saved settings
$firstStart = -not (Test-Path -LiteralPath $settingsPath)
if (-not $firstStart) {
    $saved = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
    foreach ($k in 'VodkaDir', 'GameDir', 'CacheDir', 'Console', 'Resolution', 'FrameRate', 'Switches') {
        if ($saved.$k -and $k -notin $given) { Set-Variable -Name $k -Value $saved.$k }
    }
}
# A finished full preparation left 28,133 files on the PC this was measured on, so the bar is an estimate.
$ShaderGoal = 28000
$QuietLimit = 60   # seconds without a new file before the loading screen says so

$window = Read-Xaml @"
<Window $ns Width="1300" Height="840" MinWidth="1100" MinHeight="700" WindowStartupLocation="CenterScreen"
        Background="{{bg}}" Foreground="{{text}}" FontFamily="Segoe UI" FontSize="14" UseLayoutRounding="True">
    <Window.Resources>$styles</Window.Resources>
    <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="236"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <DockPanel Background="{{side}}">
            <StackPanel DockPanel.Dock="Top" Margin="24,22,16,18">
                <Image x:Name="Logo" Width="92" Height="92" HorizontalAlignment="Left"/>
                <TextBlock x:Name="Title" Style="{StaticResource Head}" Margin="0,10,0,0"/>
                <TextBlock x:Name="Sub" Style="{StaticResource Quiet}" FontSize="12" FontWeight="SemiBold" Margin="1,-2,0,0"/>
                <TextBlock x:Name="Tagline" FontStyle="Italic" TextWrapping="Wrap" Margin="1,8,0,0"/>
            </StackPanel>
            <StackPanel DockPanel.Dock="Bottom" Margin="24,0,16,18">
                <Button x:Name="UpdateNeeded" Style="{StaticResource Main}" Content="Update needed" Margin="0,0,0,12" Visibility="Collapsed"/>
                <TextBlock x:Name="SideState" Style="{StaticResource Quiet}" Margin="0,0,0,10"/>
                <Button x:Name="ExitButton"/>
            </StackPanel>
            <ScrollViewer VerticalScrollBarVisibility="Auto" Focusable="False"><StackPanel x:Name="Nav"/></ScrollViewer>
        </DockPanel>
        <Grid x:Name="Pages" Grid.Column="1" ClipToBounds="True">
            <Image x:Name="Backdrop" Stretch="UniformToFill" Opacity="0.3"/>
            <Grid x:Name="PlayPage">
                <Image x:Name="Beach" Stretch="UniformToFill" HorizontalAlignment="Right" VerticalAlignment="Bottom"/>
                <Canvas x:Name="Critters" IsHitTestVisible="False" ClipToBounds="True"/>
                <Viewbox Stretch="Uniform" HorizontalAlignment="Right" VerticalAlignment="Bottom"><Canvas Width="900" Height="900">
                    <Ellipse x:Name="Shadow" Height="34" Canvas.Top="852" Fill="#8C3E224E"><Ellipse.Effect><BlurEffect Radius="16"/></Ellipse.Effect></Ellipse>
                    <Image x:Name="GirlA"/><Image x:Name="GirlB" Opacity="0"/></Canvas></Viewbox>
                <StackPanel VerticalAlignment="Bottom" HorizontalAlignment="Left" Width="360" Margin="28,0,0,58">
                    <Button x:Name="PlayButton" Style="{StaticResource Main}" FontSize="26" Padding="20,20"/>
                    <Button x:Name="SheetPlay" Style="{StaticResource Picture}" Visibility="Collapsed"><StackPanel>
                        <Image x:Name="SheetImage" Stretch="Uniform" MaxHeight="300"/><TextBlock x:Name="SheetLabel" Foreground="{{onAccent}}" FontSize="20" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,7,0,8"/></StackPanel></Button>
                    <Border Background="{{glass}}" CornerRadius="8" Padding="16,13" Margin="0,12,0,0"><StackPanel>
                        <TextBlock x:Name="Status" FontSize="15" TextWrapping="Wrap"/>
                        <TextBlock x:Name="Detail" Style="{StaticResource Quiet}" Margin="0,4,0,0"/>
                        <TextBlock x:Name="Swelling" FontSize="17" FontWeight="SemiBold" Foreground="{{link}}" Margin="0,10,0,7"/>
                        <ProgressBar x:Name="Bar"/>
                        <TextBlock x:Name="RunClock" FontSize="34" FontWeight="SemiBold" Margin="0,8,0,-4" Visibility="Collapsed" ToolTip="How long you've been playing"/>
                        <TextBlock x:Name="RunStats" Style="{StaticResource Quiet}" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/></StackPanel></Border>
                </StackPanel>
                <Button x:Name="MainCredit" Style="{StaticResource Credit}" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="28,0,0,14"/>
                <Button x:Name="ShiftButton" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,20,24,0" Visibility="Collapsed"/>
            </Grid>
            <Grid x:Name="SettingsPage" Margin="36,30,30,26"><Grid.ColumnDefinitions><ColumnDefinition Width="*" MinWidth="400"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel MaxWidth="640" HorizontalAlignment="Stretch" Margin="0,0,24,0">
                    <TextBlock Style="{StaticResource Head}" Text="Settings"/>
                    <TextBlock x:Name="BuildNote" FontSize="15" TextWrapping="Wrap" Margin="0,12,0,0"/>
                    <WrapPanel Margin="0,14,0,0"><Button x:Name="FindButton" Content="Find my game and build"/><TextBlock x:Name="FindNote" Style="{StaticResource Quiet}" TextWrapping="Wrap" MaxWidth="420" VerticalAlignment="Center" Margin="14,4,0,4"/></WrapPanel>
                    <StackPanel x:Name="FindList"/>
                    <StackPanel x:Name="SettingsPanel" Margin="0,16,0,0"/>
                    <WrapPanel Margin="0,12,0,0"><Button x:Name="SaveButton" Style="{StaticResource Main}" Content="Save settings"/><TextBlock x:Name="SaveNote" Style="{StaticResource Quiet}" VerticalAlignment="Center" Margin="14,0,0,0"/></WrapPanel>
                    <TextBlock Text="Straight into the game" FontWeight="SemiBold" Margin="0,26,0,4"/>
                    <TextBlock Style="{StaticResource Quiet}" TextWrapping="Wrap" Text="A shortcut that opens the launcher, starts the game and closes the launcher after you quit. If the game crashes, the launcher stays open and tells you why."/>
                    <WrapPanel Margin="0,10,0,0"><Button x:Name="MakeShortcut" Content="Put it on my desktop" Margin="0,0,10,8"/><Button x:Name="SteamHelp" Content="Add it to Steam" Margin="0,0,10,8"/></WrapPanel>
                    <StackPanel x:Name="SteamBox" Visibility="Collapsed">
                        <TextBlock TextWrapping="Wrap" Margin="0,4,0,0" Text="1. In Steam, press Games, then Add a Non-Steam Game, then Browse. Paste the program into the file name box and open it."/>
                        <TextBlock TextWrapping="Wrap" Margin="0,6,0,0" Text="2. Find it in your library and open its Properties. Paste the launch options there, and give it a better name."/>
                        <WrapPanel Margin="0,10,0,0"><Button x:Name="SteamExe" Content="Copy the program" Margin="0,0,10,8"/><Button x:Name="SteamLine" Content="Copy the launch options" Margin="0,0,10,8"/></WrapPanel></StackPanel>
                    <TextBlock x:Name="ShortcutNote" Style="{StaticResource Quiet}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                    <Button x:Name="OpenQuotes" Style="{StaticResource Link}" Content="Edit the quotes" Margin="0,16,0,0"/>
                </StackPanel></ScrollViewer>
                <Grid x:Name="SettingsArt" Grid.Column="1"/></Grid>
            <Grid x:Name="ShadersPage" Margin="36,30,30,26"><Grid.ColumnDefinitions><ColumnDefinition Width="*" MinWidth="400"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <StackPanel MaxWidth="640" Margin="0,0,24,0">
                    <TextBlock Style="{StaticResource Head}" Text="Shaders"/>
                    <TextBlock x:Name="ShaderAbout" TextWrapping="Wrap" FontSize="15" Margin="0,12,0,0"/>
                    <TextBlock x:Name="ShaderMore" Style="{StaticResource Quiet}" TextWrapping="Wrap" Margin="0,10,0,0"/>
                    <Border Background="{{panel}}" CornerRadius="8" Padding="16,13" Margin="0,20,0,20"><StackPanel>
                        <TextBlock x:Name="CacheCount" FontSize="20" FontWeight="SemiBold"/><TextBlock x:Name="CacheWhere" Style="{StaticResource Quiet}" Margin="0,4,0,0"/></StackPanel></Border>
                    <WrapPanel><Button x:Name="PrepareButton" Style="{StaticResource Main}" Content="Prepare Shaders" Margin="0,0,12,0"/><Button x:Name="ShowLoading" Content="Show loading screen" Visibility="Collapsed"/></WrapPanel>
                    <TextBlock x:Name="ShaderNote" TextWrapping="Wrap" Margin="0,16,0,0"/>
                </StackPanel>
                <Grid x:Name="ShadersArt" Grid.Column="1"/></Grid>
            <Grid x:Name="ModsPage" Margin="36,30,30,0" Background="Transparent" AllowDrop="True"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                <StackPanel Margin="0,0,0,14">
                    <TextBlock Style="{StaticResource Head}" Text="Mods"/>
                    <TextBlock x:Name="ModAbout" FontSize="15" TextWrapping="Wrap" Margin="0,10,0,0"/>
                    <TextBlock Style="{StaticResource Quiet}" Margin="0,6,0,0" Text="Mods are programs that run on your PC. Only add ones you trust."/>
                    <WrapPanel Margin="0,16,0,0"><Button x:Name="AddMods" Style="{StaticResource Main}" Content="Add mods" Margin="0,0,12,8"/><Button x:Name="AllMods" Margin="0,0,12,8"/><Button x:Name="ModUpdates" Content="Check for updates" ToolTip="Asks GitHub for the newest version of each mod that says where it lives. Nothing gets installed." Margin="0,0,12,8"/><Button x:Name="ModsFolder" Content="Open mods folder" Margin="0,0,12,8"/><Button x:Name="SaveCopies" Content="Save copies" ToolTip="Copies of your story saves, made before a mod goes in or gets turned on" Margin="0,0,12,8"/></WrapPanel>
                    <WrapPanel x:Name="ModLinks" Margin="0,2,0,0"/>
                    <TextBlock x:Name="ModNote" FontSize="15" TextWrapping="Wrap" Margin="0,8,0,0"/>
                </StackPanel>
                <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto"><StackPanel Margin="0,0,18,26"><StackPanel x:Name="ModBox"/><StackPanel x:Name="ModList"/></StackPanel></ScrollViewer></Grid>
            <Grid x:Name="LogPage" Margin="36,30,30,26"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                <StackPanel Margin="0,0,0,14">
                    <TextBlock Style="{StaticResource Head}" Text="Log"/>
                    <TextBlock x:Name="LogAbout" FontSize="15" TextWrapping="Wrap" Margin="0,10,0,0"/>
                    <Border x:Name="LogHelp" Background="{{panel}}" CornerRadius="8" Padding="16,13" Margin="0,14,0,0" Visibility="Collapsed"><StackPanel>
                        <TextBlock Style="{StaticResource Quiet}" Text="The last crash"/><TextBlock x:Name="LogHelpText" TextWrapping="Wrap" FontSize="15" Margin="0,4,0,0"/>
                        <Button x:Name="LogHelpLink" Style="{StaticResource Link}" Content="Open Microsoft's download page" Margin="0,8,0,0" Visibility="Collapsed"/></StackPanel></Border>
                    <WrapPanel Margin="0,14,0,0"><Button x:Name="SaveLog" Style="{StaticResource Main}" Content="Save a copy" ToolTip="For a bug report. Your Windows name and your PC's name are taken out." Margin="0,0,12,8"/><Button x:Name="LogFolder" Content="Open the logs folder" Margin="0,0,12,8"/><TextBlock x:Name="LogNote" Style="{StaticResource Quiet}" VerticalAlignment="Center" Margin="2,0,0,8"/></WrapPanel>
                </StackPanel>
                <TextBox x:Name="LogText" Grid.Row="1" IsReadOnly="True" FontFamily="Consolas" FontSize="12.5" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" TextWrapping="NoWrap" VerticalContentAlignment="Top" Padding="10,8"><TextBox.Resources><SolidColorBrush x:Key="{x:Static SystemColors.ControlBrushKey}" Color="Transparent"/></TextBox.Resources></TextBox></Grid>
            <Grid x:Name="UpdatesPage" Margin="36,30,30,26"><Grid.ColumnDefinitions><ColumnDefinition Width="*" MinWidth="400"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel MaxWidth="640" Margin="0,0,24,0">
                    <TextBlock Style="{StaticResource Head}" Text="Updates"/>
                    <TextBlock x:Name="UpdateText" TextWrapping="Wrap" FontSize="15" Margin="0,12,0,0"/>
                    <Border Background="{{panel}}" CornerRadius="8" Padding="16,13" Margin="0,20,0,20"><StackPanel>
                        <TextBlock x:Name="UpdateHead" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/>
                        <TextBlock x:Name="UpdateState" Style="{StaticResource Quiet}" TextWrapping="Wrap" Margin="0,4,0,0"/>
                        <TextBlock x:Name="UpdateNotes" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
                        <ProgressBar x:Name="UpdateBar" Margin="0,12,0,0" Visibility="Collapsed"/></StackPanel></Border>
                    <WrapPanel><Button x:Name="UpdateNow" Style="{StaticResource Main}" Content="Update now" Margin="0,0,12,8" Visibility="Collapsed"/><Button x:Name="UpdateCheck" Content="Check again" Margin="0,0,12,8"/><Button x:Name="UpdateStop" Content="Cancel" Margin="0,0,12,8" Visibility="Collapsed"/></WrapPanel>
                    <TextBlock Style="{StaticResource Quiet}" TextWrapping="Wrap" Margin="0,14,0,0" Text="Checking is a plain download from gitgud.io, or from GitHub when that one doesn&apos;t answer. No account, no ID, and nothing about you or your PC goes with it. Updates are signed, and the launcher only installs one that carries our signature and matches its fingerprint. Your settings, shaders and mods stay put."/>
                </StackPanel></ScrollViewer>
                <Grid x:Name="UpdatesArt" Grid.Column="1"/></Grid>
            <Grid x:Name="CreditsPage" Margin="36,30,12,0"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
                <StackPanel Margin="0,0,24,14"><TextBlock Style="{StaticResource Head}" Text="Credits"/><TextBlock x:Name="CreditsIntro" FontSize="15" TextWrapping="Wrap" Margin="0,8,0,0"/></StackPanel>
                <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="CreditList" Margin="0,0,18,26"/></ScrollViewer></Grid>
        </Grid>
        <Button x:Name="QuoteBar" Grid.Row="1" Grid.ColumnSpan="2" ToolTip="Click for another one">
            <Button.Template><ControlTemplate TargetType="Button"><Border x:Name="B" Background="{{strip}}" Padding="24,0" Height="44"><ContentPresenter VerticalAlignment="Center"/></Border>
                <ControlTemplate.Triggers><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="Background" Value="{{button}}"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template>
            <TextBlock x:Name="Quote" FontSize="15" FontStyle="Italic" Foreground="{{stripText}}" TextTrimming="CharacterEllipsis"/></Button>
        <Grid x:Name="Ask" Grid.ColumnSpan="2" Grid.RowSpan="2" Background="#B8000000" Visibility="Collapsed">
            <Border Background="{{panel}}" BorderBrush="{{line}}" BorderThickness="1" CornerRadius="10" Padding="28,24" MaxWidth="520" HorizontalAlignment="Center" VerticalAlignment="Center"><StackPanel>
                <TextBlock x:Name="AskText" FontSize="18" TextWrapping="Wrap"/>
                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0"><Button x:Name="AskNo" Margin="0,0,10,0"/><Button x:Name="AskYes" Style="{StaticResource Main}"/></StackPanel></StackPanel></Border></Grid>
        <Grid x:Name="Scare" Grid.ColumnSpan="2" Grid.RowSpan="2" Background="#FFEAD7" ClipToBounds="True" Visibility="Collapsed"><Image x:Name="ScarePic" Stretch="Uniform" RenderTransformOrigin="0.48,0.24"/></Grid>
    </Grid>
</Window>
"@
foreach ($n in 'Logo', 'Title', 'Sub', 'Tagline', 'Nav', 'SideState', 'ExitButton', 'Pages', 'Backdrop', 'PlayPage', 'Beach', 'Shadow', 'GirlA', 'GirlB', 'PlayButton', 'SheetPlay', 'SheetImage', 'SheetLabel', 'Status', 'Detail',
    'Swelling', 'Bar', 'RunClock', 'RunStats', 'FindButton', 'FindNote', 'FindList', 'MakeShortcut', 'SteamHelp', 'SteamBox', 'SteamExe', 'SteamLine', 'ShortcutNote', 'LogPage', 'LogAbout', 'LogHelp', 'LogHelpText', 'LogHelpLink', 'SaveLog', 'LogFolder', 'LogNote', 'LogText', 'MainCredit', 'SettingsPage', 'BuildNote', 'SettingsPanel', 'SaveButton', 'SaveNote', 'OpenQuotes', 'SettingsArt', 'ShadersPage', 'ShaderAbout', 'ShaderMore', 'CacheCount', 'CacheWhere', 'PrepareButton', 'ShowLoading', 'ShaderNote', 'ShadersArt',
    'Critters', 'ShiftButton', 'ModsPage', 'ModAbout', 'AddMods', 'AllMods', 'ModUpdates', 'ModsFolder', 'SaveCopies', 'ModLinks', 'ModNote', 'ModBox', 'ModList',
    'UpdatesPage', 'UpdateText', 'UpdateHead', 'UpdateState', 'UpdateNotes', 'UpdateBar', 'UpdateNow', 'UpdateCheck', 'UpdateStop', 'UpdatesArt', 'UpdateNeeded',
    'CreditsPage', 'CreditsIntro', 'CreditList', 'QuoteBar', 'Quote', 'Ask', 'AskText', 'AskNo', 'AskYes', 'Scare', 'ScarePic') { Set-Variable -Name $n -Value $window.FindName($n) -Scope Script }
$script:state = 'idle'; $script:problems = @()
$window.Dispatcher.Add_UnhandledException({ param($s, $e) $e.Handled = $true; $script:problems += $e.Exception.Message; $Status.Text = "Something broke: $($e.Exception.Message)" })

# ---------- small helpers ----------
function Open-Link([string]$url) { if ($url -like 'https://*') { Start-Process $url } }
function New-Link([string]$text, [string]$url) {
    $b = New-Bit 'Button' @{ Style = $window.FindResource('Link'); Content = $text; Tag = $url; ToolTip = $url }
    $b.Add_Click({ Open-Link $this.Tag }); $b
}
function Get-Piece([string]$id) { $Ed.pieces.$id }
function Set-Credit($button, $piece) {
    $url = if ($piece.post) { $piece.post } else { $piece.page }
    $button.Content = "Art by $($piece.artist)"; $button.Tag = $url; $button.ToolTip = $url; $button.Visibility = 'Visible'
}
$soft = New-Object Windows.Media.Animation.SineEase; $soft.EasingMode = 'EaseInOut'; $soft.Freeze()
function Set-Fade($thing, [double]$to, [int]$ms) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation $to, ([Windows.Duration][TimeSpan]::FromMilliseconds($ms)); $a.EasingFunction = $soft
    $thing.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
}
# Deals everything once before anything comes around again.
function New-Deck($ids, [bool]$mix = $false) {
    $all = @($ids); $rest = @($all | Select-Object -Skip 1)
    if ($rest.Count -gt 1) { $rest = @($rest | Get-Random -Count $rest.Count) }
    if ($mix -and $all.Count -gt 1) { $rest = @($all | Get-Random -Count $all.Count); return @{ All = $all; Left = $rest; Last = '' } }
    @{ All = $all; Left = $rest; Last = $all[0] }
}
function Get-Next($deck) {
    if (-not $deck.Left.Count) {
        $deck.Left = @($deck.All | Get-Random -Count $deck.All.Count)
        if ($deck.Left.Count -gt 1 -and $deck.Left[0] -eq $deck.Last) { $deck.Left = @($deck.Left | Select-Object -Skip 1) + $deck.Last }
    }
    $deck.Last = $deck.Left[0]; $deck.Left = @($deck.Left | Select-Object -Skip 1); $deck.Last
}
function Show-Ask([string]$text, [string]$yes, [string]$no, [scriptblock]$then) {
    $AskText.Text = $text; $AskYes.Content = $yes; $AskNo.Content = $no; $script:askThen = $then
    $Ask.Visibility = 'Visible'; $AskNo.Focus() | Out-Null
}
$AskYes.Add_Click({ $Ask.Visibility = 'Collapsed'; & $script:askThen })
$AskNo.Add_Click({ $Ask.Visibility = 'Collapsed' })
$window.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape' -and $Ask.Visibility -eq 'Visible') { $Ask.Visibility = 'Collapsed'; Clear-Adding; $e.Handled = $true } })

# ---------- names and looks ----------
$window.Title = $Ed.windowTitle; $Title.Text = $Ed.title; $Sub.Text = $Ed.sub; $Tagline.Text = $Ed.tagline
$Logo.Source = Get-Pic 'logo.png' 184
$window.Icon = Get-Pic 'logo.png' 64
$Beach.Source = Get-Pic 'background.jpg'
$Backdrop.Source = Get-Pic 'background.jpg' 0 24
$PlayButton.Content = $Words.play; $SheetLabel.Text = $Words.play; $ExitButton.Content = $Words.stop
$Status.Text = $Words.ready; $Swelling.Text = "$($Words.meter)... 0%"

# ---------- start button ----------
$script:player = $null
if ((Test-Asset 'button/button.json') -and 'button' -notin $script:pulled) {
    try {
        $script:player = New-SheetPlayer $SheetImage (Read-Asset 'button/button.json' | ConvertFrom-Json) 'button'
        $PlayButton.Visibility = 'Collapsed'; $SheetPlay.Visibility = 'Visible'
    } catch { $Status.Text = "Your picture button didn't load, so here's the plain one. $($_.Exception.Message)" }
}
$sheetTimer = New-Object Windows.Threading.DispatcherTimer
$sheetTimer.Interval = [TimeSpan]::FromMilliseconds($(if ($script:player) { $script:player.Speed } else { 1000 }))
$sheetTimer.Add_Tick({ Step-SheetPlayer $script:player })
$SheetPlay.Add_MouseEnter({ if ($script:player.Mode -ne 'press') { Set-SheetMode $script:player 'in' } })
$SheetPlay.Add_MouseLeave({ if ($script:player.Mode -ne 'press') { Set-SheetMode $script:player 'out' } })
function Set-PlayLook([bool]$busy) {
    $PlayButton.IsEnabled = -not $busy; $SheetPlay.IsHitTestVisible = -not $busy; $SheetPlay.Focusable = -not $busy; $PrepareButton.IsEnabled = -not $busy
    if ($script:player) {
        $script:player.Busy = $script:state -eq 'loading'
        if (-not $busy) { Set-SheetMode $script:player $(if ($SheetPlay.IsMouseOver) { 'in' } else { 'out' }) }
    }
}

# ---------- quotes along the bottom ----------
$lines = @(if (Test-Asset 'quotes.txt') { (Read-Asset 'quotes.txt') -split "`n" | ForEach-Object Trim | Where-Object { $_ -and -not $_.StartsWith('#') } })
if ($Seal) { $OpenQuotes.Visibility = 'Collapsed' }
$quoteTimer = New-Object Windows.Threading.DispatcherTimer; $quoteTimer.Interval = [TimeSpan]::FromSeconds(10)
function Show-Quote { $Quote.Text = Get-Next $script:quotes; Set-Fade $Quote 0 0; Set-Fade $Quote 1 500 }
if ($lines.Count) {
    $script:quotes = New-Deck $lines $true; Show-Quote
    $quoteTimer.Add_Tick({ if ($window.WindowState -ne 'Minimized') { Show-Quote } })
    $QuoteBar.Add_Click({ Show-Quote; $quoteTimer.Stop(); $quoteTimer.Start() })
} else { $QuoteBar.Visibility = 'Collapsed' }

# ---------- main page showcase ----------
$script:front = $GirlA; $script:back = $GirlB
$girls = New-Deck @($Ed.showcase | ForEach-Object id)
$FadeMs = 1500
# The next picture is loaded while nothing is moving, so the fade never stutters.
$script:next = @{ Id = ''; Pic = $null }
function Get-GirlPic([string]$id) { Get-Pic ($Ed.showcase | Where-Object id -eq $id).file }
function Initialize-NextGirl { if ($girls.All.Count -gt 1 -and -not $script:next.Id) { $id = Get-Next $girls; $script:next = @{ Id = $id; Pic = (Get-GirlPic $id) } } }
function Show-NextGirl { Initialize-NextGirl; Show-Girl $script:next.Id }
function Show-Girl([string]$id) {
    $g = $Ed.showcase | Where-Object id -eq $id; $im = $script:back
    if ($script:next.Id -eq $id) { $pic = $script:next.Pic; $script:next = @{ Id = ''; Pic = $null } } else { $pic = Get-GirlPic $id }
    # Full figures stand on the sand. Cropped ones start at the bottom edge of the page.
    $high = if ($g.full) { 810 } else { 855 }
    $scale = [Math]::Min([double]($high / $pic.PixelHeight), [double](720 / $pic.PixelWidth))
    $im.Source = $pic; $im.Width = $pic.PixelWidth * $scale; $im.Height = $pic.PixelHeight * $scale
    [Windows.Controls.Canvas]::SetLeft($im, 480 - $im.Width / 2)
    [Windows.Controls.Canvas]::SetTop($im, $(if ($g.full) { 868 } else { 900 }) - $im.Height)
    $Shadow.Width = $im.Width * 0.68; [Windows.Controls.Canvas]::SetLeft($Shadow, 480 - $Shadow.Width / 2)
    Set-Fade $Shadow $(if ($g.full) { 1 } else { 0 }) $FadeMs
    Set-Fade $im 1 $FadeMs; Set-Fade $script:front 0 $FadeMs; Set-Fade $MainCredit 0 0; Set-Fade $MainCredit 1 $FadeMs
    $script:back = $script:front; $script:front = $im; $script:girl = $id
    Set-Credit $MainCredit (Get-Piece $id); $readyTimer.Stop(); $readyTimer.Start()
}
$readyTimer = New-Object Windows.Threading.DispatcherTimer; $readyTimer.Interval = [TimeSpan]::FromSeconds(4); $readyTimer.Add_Tick({ $this.Stop(); Initialize-NextGirl })
$MainCredit.Add_Click({ Open-Link $this.Tag })
$girlTimer = New-Object Windows.Threading.DispatcherTimer; $girlTimer.Interval = [TimeSpan]::FromSeconds(12)
$girlTimer.Add_Tick({ if ($window.WindowState -ne 'Minimized' -and $PlayPage.Visibility -eq 'Visible' -and $script:state -in 'idle', 'preparing') { Show-NextGirl } })
if ($girls.All.Count) { Show-Girl $girls.All[0] } else { $MainCredit.Visibility = 'Collapsed'; $Shadow.Visibility = 'Collapsed' }

# ---------- art pages ----------
function New-Who($piece) {
    $s = New-Bit 'StackPanel' @{}
    if ($piece.who) { $s.Children.Add((New-Bit 'TextBlock' @{ Text = $piece.who; TextWrapping = 'Wrap'; FontSize = 14 })) | Out-Null }
    if ($piece.owner) { $s.Children.Add((New-Bit 'TextBlock' @{ Text = $piece.owner; Style = $window.FindResource('Quiet') })) | Out-Null }
    $s
}
function New-Links($piece) {
    $w = New-Bit 'WrapPanel' @{}
    if ($piece.post) { $w.Children.Add((New-Link 'See the post' $piece.post)) | Out-Null }
    if ($piece.page) { $w.Children.Add((New-Link "Artist's page" $piece.page)) | Out-Null }
    if ($piece.ownerPage) { $w.Children.Add((New-Link "Character owner's page" $piece.ownerPage)) | Out-Null }
    $w
}
function New-ArtPage($spec) {
    $g = Read-Xaml @"
<Grid $ns Visibility="Collapsed"><Image x:Name="Glow" Stretch="UniformToFill" Opacity="0.42"/>
    <Grid Margin="30,26,30,22"><Grid.ColumnDefinitions><ColumnDefinition Width="270"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <Border Background="{{glass}}" CornerRadius="8" Padding="18,16" VerticalAlignment="Bottom" Margin="0,0,20,0"><StackPanel x:Name="Info"/></Border>
        <Image x:Name="Art" Grid.Column="1" Stretch="Uniform"/>
        <DockPanel Grid.Row="1" Grid.ColumnSpan="2" Margin="0,16,0,0" HorizontalAlignment="Center">
            <Button x:Name="Prev" Content="Back" Margin="0,0,10,0" VerticalAlignment="Center" Visibility="Collapsed"/><Button x:Name="Next" DockPanel.Dock="Right" Content="Next" Margin="10,0,0,0" VerticalAlignment="Center" Visibility="Collapsed"/>
            <ScrollViewer x:Name="Strip" HorizontalScrollBarVisibility="Hidden" VerticalScrollBarVisibility="Disabled" Focusable="False"><StackPanel x:Name="Thumbs" Orientation="Horizontal"/></ScrollViewer></DockPanel></Grid></Grid>
"@
    $me = @{ Spec = $spec; Glow = $g.FindName('Glow'); Art = $g.FindName('Art'); Info = $g.FindName('Info'); Thumbs = $g.FindName('Thumbs') }
    if (@($spec.items).Count -gt 1) {
        foreach ($id in $spec.items) {
            $b = New-Bit 'Button' @{ Tag = @{ Id = $id; Page = $me }; Padding = '3'; Margin = '5,0,5,0'; ToolTip = "Art by $((Get-Piece $id).artist)"; Content = (New-Bit 'Image' @{ Source = (Get-Pic "thumbs/$id.jpg"); Width = 66; Height = 66 }) }
            $b.Add_Click({ Show-Art $this.Tag.Page $this.Tag.Id }); $me.Thumbs.Children.Add($b) | Out-Null
        }
    }
    if (@($spec.items).Count -gt 12) {
        foreach ($n in @('Prev', -1), @('Next', 1)) { $b = $g.FindName($n[0]); $b.Visibility = 'Visible'; $b.Tag = @{ Page = $me; By = $n[1] }; $b.Add_Click({ Step-Art $this.Tag.Page $this.Tag.By }) }
        $g.FindName('Strip').Add_PreviewMouseWheel({ param($s, $e) $s.ScrollToHorizontalOffset($s.HorizontalOffset - $e.Delta); $e.Handled = $true })
    }
    $g.Tag = $me; $g
}
function Step-Art($me, [int]$by) { $all = @($me.Spec.items); Show-Art $me $all[([Array]::IndexOf($all, $me.Now) + $by + $all.Count) % $all.Count] }
function Show-Art($me, [string]$id) {
    $p = Get-Piece $id; $me.Now = $id; $me.Art.Source = Get-Pic $p.file; $me.Glow.Source = Get-Pic $p.file 0 20; $me.Info.Children.Clear()
    $me.Info.Children.Add((New-Bit 'TextBlock' @{ Text = $me.Spec.name; Style = $window.FindResource('Head') })) | Out-Null
    $me.Info.Children.Add((New-Bit 'TextBlock' @{ Text = "Art by $($p.artist)"; FontSize = 17; FontWeight = 'SemiBold'; TextWrapping = 'Wrap'; Margin = '0,8,0,6' })) | Out-Null
    $me.Info.Children.Add((New-Who $p)) | Out-Null; $l = New-Links $p; $l.Margin = '0,8,0,0'; $me.Info.Children.Add($l) | Out-Null
    foreach ($b in $me.Thumbs.Children) { $on = $b.Tag.Id -eq $id; $b.Opacity = $(if ($on) { 1 } else { 0.55 }); if ($on) { $b.BringIntoView() } }
}
# ---------- art on the side ----------
# A picture loads on one tick and fades in on the next, so the fade never stutters.
function New-SideArt($grid, $ids) {
    $ids = @($ids | Where-Object { $_ }); if (-not $ids.Count) { return $null }
    $d = New-Bit 'DockPanel' @{}; $both = New-Bit 'Grid' @{}
    $c = New-Bit 'Button' @{ Style = $window.FindResource('Credit'); HorizontalAlignment = 'Right'; Margin = '0,10,0,0' }
    $c.Add_Click({ Open-Link $this.Tag }); [Windows.Controls.DockPanel]::SetDock($c, 'Bottom'); $d.Children.Add($c) | Out-Null
    $a, $b = foreach ($n in 1, 2) { $im = New-Bit 'Image' @{ Stretch = 'Uniform'; MaxWidth = 560; HorizontalAlignment = 'Right'; Opacity = 0 }; $both.Children.Add($im) | Out-Null; $im }
    $d.Children.Add($both) | Out-Null; $grid.Children.Add($d) | Out-Null
    $me = @{ Deck = (New-Deck $ids $true); Credit = $c; Front = $a; Back = $b; Now = ''; Next = '' }
    Step-SideArt $me 0; Step-SideArt $me 0; $me
}
function Step-SideArt($me, [int]$ms = $FadeMs) {
    if (-not $me.Next) { $me.Next = Get-Next $me.Deck; $me.Back.Source = Get-Pic (Get-Piece $me.Next).file; return }
    $new = $me.Back; $me.Back = $me.Front; $me.Front = $new; $me.Now = $me.Next; $me.Next = ''
    Set-Fade $me.Front 1 $ms; Set-Fade $me.Back 0 $ms; Set-Fade $me.Credit 0 0; Set-Fade $me.Credit 1 $ms; Set-Credit $me.Credit (Get-Piece $me.Now)
}
$settingsSide = New-SideArt $SettingsArt $Ed.sideArt.settings
$shadersSide = New-SideArt $ShadersArt $Ed.sideArt.shaders
$sideTimer = New-Object Windows.Threading.DispatcherTimer; $sideTimer.Interval = [TimeSpan]::FromSeconds(6)
$sideTimer.Add_Tick({
        if ($window.WindowState -eq 'Minimized') { return }
        foreach ($s in @($settingsSide, $SettingsPage), @($shadersSide, $ShadersPage)) { if ($s[0] -and $s[0].Deck.All.Count -gt 1 -and $s[1].Visibility -eq 'Visible') { Step-SideArt $s[0] } }
    })

# ---------- credits ----------
$CreditsIntro.Text = $Ed.creditsIntro
# Four or more pictures of one character by one artist share a row. Their art page has the link for each picture.
$sets = @{}; foreach ($id in $Ed.creditOrder) { $p = Get-Piece $id; $sets["$($p.artist)|$($p.who)|$($p.owner)"] += 1 }
foreach ($id in $Ed.creditOrder) {
    $p = Get-Piece $id; $k = "$($p.artist)|$($p.who)|$($p.owner)"; $many = $sets[$k]; if (-not $many) { continue }; $sets[$k] = $(if ($many -ge 4) { 0 } else { $many }); $row = New-Bit 'DockPanel' @{ Margin = '0,0,0,16' }
    $row.Children.Add((New-Bit 'Image' @{ Source = (Get-Pic "thumbs/$id.jpg"); Width = 78; Height = 78; VerticalAlignment = 'Top'; Margin = '0,2,18,0' })) | Out-Null
    $s = New-Bit 'StackPanel' @{}
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $p.artist; FontSize = 18; FontWeight = 'SemiBold'; TextWrapping = 'Wrap' })) | Out-Null
    $s.Children.Add((New-Who $p)) | Out-Null
    if ($many -ge 4) { $s.Children.Add((New-Bit 'TextBlock' @{ Text = "$many pictures. The link to each one is under it on its art page."; Style = $window.FindResource('Quiet') })) | Out-Null; $p = @{ page = $p.page; ownerPage = $p.ownerPage } }
    $s.Children.Add((New-Links $p)) | Out-Null
    $row.Children.Add($s) | Out-Null; $CreditList.Children.Add($row) | Out-Null
}
if (@($Ed.creditOrder).Count) { $CreditList.Children.Add((New-Bit 'TextBlock' @{ Text = 'The rest'; FontSize = 22; FontWeight = 'SemiBold'; Margin = '0,8,0,10' })) | Out-Null }
foreach ($x in @($(if ($script:player -and $Ed.buttonCredit) { $Ed.buttonCredit })) + @($Ed.otherCredits) | Where-Object { $_ }) {
    $s = New-Bit 'StackPanel' @{ Margin = '0,0,0,12' }
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $x.name; FontSize = 16; FontWeight = 'SemiBold' })) | Out-Null
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $x.what; Style = $window.FindResource('Quiet') })) | Out-Null
    if ($x.url) { $s.Children.Add((New-Link "Artist's page" $x.url)) | Out-Null }
    $CreditList.Children.Add($s) | Out-Null
}

# ---------- pages ----------
$script:views = [ordered]@{ Play = $PlayPage }
foreach ($spec in $Ed.pages) { $g = New-ArtPage $spec; $Pages.Children.Add($g) | Out-Null; $script:views[$spec.name] = $g }
$script:views['Settings'] = $SettingsPage; $script:views['Shaders'] = $ShadersPage; $script:views['Mods'] = $ModsPage; $script:views['Log'] = $LogPage
if ($Ed.update) { $script:views['Updates'] = $UpdatesPage } else { $UpdatesPage.Visibility = 'Collapsed' }
$script:views['Credits'] = $CreditsPage
function Show-Page([string]$name) {
    foreach ($k in @($script:views.Keys)) { $script:views[$k].Visibility = $(if ($k -eq $name) { 'Visible' } else { 'Collapsed' }) }
    $me = $script:views[$name].Tag
    if ($me -is [hashtable] -and -not $me.Now) { $first = @($me.Spec.items)[0]; Show-Art $me $first }
    $script:pageNow = $name
    if ($name -in 'Play', 'Settings') { Update-Build }
    if ($name -eq 'Shaders') { Update-CacheInfo }
    if ($name -eq 'Mods') { $ModNote.Text = ''; Update-Mods }
    if ($name -eq 'Log') { $LogNote.Text = ''; $script:logSize = -1; Update-Log }
}
foreach ($k in @($script:views.Keys)) {
    $r = New-Bit 'RadioButton' @{ Style = $window.FindResource('Nav'); Content = $k; Tag = $k }
    $r.Add_Checked({ Show-Page $this.Tag }); $Nav.Children.Add($r) | Out-Null
}
Initialize-Updates

# The SFW version points to the adult ones, once they have addresses.
if (@($Ed.furry).Count -and $Ed.furry) {
    $Nav.Children.Add((New-Bit 'TextBlock' @{ Text = 'Want the dirty ones?'; Style = $window.FindResource('Quiet'); Margin = '24,10,16,4' })) | Out-Null
    foreach ($x in $Ed.furry) {
        $b = New-Bit 'Button' @{ Style = $window.FindResource('Link'); Content = "$($x.name) (18+)"; Tag = $x.url; ToolTip = $x.url; Margin = '24,0,0,4'; HorizontalAlignment = 'Left' }
        $b.Add_Click({ $script:goTo = $this.Tag; Show-Ask 'That version is for adults. Only go there if you are 18 or older.' "I'm 18+, open it" 'Never mind' { Open-Link $script:goTo } }); $Nav.Children.Add($b) | Out-Null
    }
}

# ---------- settings ----------
function Add-Row([string]$label, [string]$name, [string[]]$items, [string]$text, [string]$hint, [bool]$folder) {
    $s = New-Bit 'StackPanel' @{ Margin = '0,0,0,12' }
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $label; FontWeight = 'SemiBold'; Margin = '0,0,0,4' })) | Out-Null
    if ($items) {
        if ($text -and $items -notcontains $text) { $items += $text }
        $box = New-Bit 'ComboBox' @{ ItemsSource = $items }; $box.SelectedItem = $text
        $s.Children.Add($box) | Out-Null
    } else {
        $box = New-Bit 'TextBox' @{ Text = $text }
        if ($folder) {
            $d = New-Bit 'DockPanel' @{}; $b = New-Bit 'Button' @{ Content = 'Browse'; Padding = '14,6'; Margin = '8,0,0,0'; Tag = $box }
            $b.Add_Click({ $pick = New-Object System.Windows.Forms.FolderBrowserDialog; if ($this.Tag.Text -and (Test-Path -LiteralPath $this.Tag.Text)) { $pick.SelectedPath = $this.Tag.Text }; if ($pick.ShowDialog() -eq 'OK') { $this.Tag.Text = $pick.SelectedPath; Update-Build } })
            [Windows.Controls.DockPanel]::SetDock($b, 'Right'); $d.Children.Add($b) | Out-Null; $d.Children.Add($box) | Out-Null; $s.Children.Add($d) | Out-Null
        } else { $s.Children.Add($box) | Out-Null }
    }
    if ($hint) { $s.Children.Add((New-Bit 'TextBlock' @{ Text = $hint; Style = $window.FindResource('Quiet'); FontSize = 12; Margin = '0,3,0,0' })) | Out-Null }
    $SettingsPanel.Children.Add($s) | Out-Null
    Set-Variable -Name $name -Value $box -Scope Script
}
Add-Row 'Game folder' 'GameDirBox' $null $GameDir 'The folder with game_scarlett_master.exe in it.' $true
Add-Row 'Console' 'ConsoleBox' @('series-s', 'series-x') $Console '' $false
Add-Row 'Resolution' 'ResolutionBox' @('1280x720', '1920x1080', '2560x1440', '3840x2160') $Resolution '' $false
Add-Row 'Frame cap' 'FrameRateBox' @('30', '45', '60', '90', '120') "$FrameRate" '' $false
Add-Row 'Switches' 'SwitchesBox' $null $Switches 'Extra settings for the build, like NAME=value;NAME=value.' $false
# Still called VodkaDir inside and in the settings file, so a folder saved by an older version keeps working.
Add-Row 'Build folder' 'VodkaDirBox' $null $VodkaDir 'The folder of the build you play with, like the one with vodka.exe or WingVIn.exe in it.' $true
Add-Row 'Shader cache folder' 'CacheDirBox' $null $CacheDir 'Where prepared shaders are kept.' $true
function Save-Settings {
    if ($NoShow) { return }   # a test never writes over somebody's settings
    [ordered]@{ VodkaDir = $VodkaDirBox.Text; GameDir = $GameDirBox.Text; CacheDir = $CacheDirBox.Text; Console = "$($ConsoleBox.SelectedItem)"
        Resolution = "$($ResolutionBox.SelectedItem)"; FrameRate = "$($FrameRateBox.SelectedItem)"; Switches = $SwitchesBox.Text } |
        ConvertTo-Json | Set-Content -LiteralPath $settingsPath -Encoding UTF8
}
$SaveButton.Add_Click({ Save-Settings; Update-Build; $SaveNote.Text = "Saved at $(Get-Date -Format 'h:mm tt')."; Update-CacheInfo })
$OpenQuotes.Add_Click({ if (-not $Seal) { Start-Process notepad.exe -ArgumentList "`"$(Join-Path $Assets 'quotes.txt')`"" } })

# ---------- counting shader files, off to the side so the window never freezes ----------
$script:count = [hashtable]::Synchronized(@{ Dir = ''; Files = -1; On = $true; Every = 1500 })
$counter = [PowerShell]::Create().AddScript({ param($c)
        while ($c.On) {
            $dir = $c.Dir; $n = 0
            try { if ($dir -and [IO.Directory]::Exists($dir)) { $n = [IO.Directory]::GetFiles($dir, '*', 'AllDirectories').Length } } catch { $n = -1 }
            if ($dir -and $c.Dir -eq $dir -and $n -ge 0) { $c.Files = $n }
            Start-Sleep -Milliseconds $c.Every
        } }).AddArgument($script:count)
$counter.BeginInvoke() | Out-Null
function Update-CacheInfo {
    $b = $script:build; $cache = if ($b -and $b.prepare.Count) { Get-BuildCache $b $CacheDirBox.Text } else { '' }
    $dir = if ($cache) { [IO.Path]::Combine($cache, 'shaders') } else { '' }
    if ($script:count.Dir -ne $dir) { $script:count.Files = -1; $script:count.Dir = $dir }
    $n = $script:count.Files
    $CacheWhere.Text = $dir
    if (-not $b -or -not $b.count) {
        $CacheCount.Text = $(if ($n -gt 0) { '{0:N0} shader files so far' -f $n } else { 'No shader files yet' })
        if ($script:state -eq 'idle') { $Detail.Text = $(if (-not $b) { $NoBuild } elseif ($b.own) { "Play opens $($b.name)'s own launcher. The settings in here don't apply to it." } else { "Plays with $($b.name)." }) }
        return
    }
    $CacheCount.Text = $(if ($n -lt 0) { 'Counting shader files...' } else { '{0:N0} shader files ready' -f $n })
    if ($script:state -eq 'idle' -and $n -ge 0) { $Detail.Text = $(if ($n -lt 1000) { 'No prepared shaders yet. Run Prepare Shaders first.' } else { '{0:N0} shader files ready' -f $n }) }
}

# ---------- the build ----------
# app\Builds.ps1 knows the builds. This finds out which one is in the picked folder and shows what goes with it.
$script:startedAt = Get-Date; $script:shown = $true; $LongLoad = 90; $script:steps = @()
function Update-Build {
    $b = $script:build = Get-Build $VodkaDirBox.Text
    $BuildNote.Text = Get-BuildNote $b $SwitchesBox.Text "$($FrameRateBox.SelectedItem)"
    # A folder box goes together with its Browse button. A drop-down list doesn't look any different when it's off, so it gets faded.
    $off = [bool]($b -and $b.own); $GameDirBox.Parent.IsEnabled = $CacheDirBox.Parent.IsEnabled = $SwitchesBox.IsEnabled = -not $off
    foreach ($x in $ConsoleBox, $ResolutionBox, $FrameRateBox) { $x.IsEnabled = -not $off; $x.Opacity = $(if ($off) { 0.45 } else { 1 }) }
    foreach ($r in $Nav.Children) { if ($r.Tag -eq 'Shaders') { $r.Visibility = $(if ($b -and -not $b.prepare.Count) { 'Collapsed' } else { 'Visible' }) } }
    $name = if ($b) { $b.name } else { 'VODKA' }
    $ShaderAbout.Text = $(if (-not $b -or $b.count) { 'Run this once before you play, and again after VODKA updates. It takes about ten minutes and makes the game stutter less.' } else { "Run this once before you play, and again after $name updates. It makes the game stutter less. $($b.shaderNote)".Trim() })
    $ShaderMore.Text = "$name opens its own window while it works. Leave that one alone. Hiding the loading screen is fine, the work keeps going."
    Update-CacheInfo
}
# What this launcher started. When that's nothing: the picked build, if it's open already.
function Get-Vodka { if ($script:proc) { Get-Started } else { $b = Get-Build $VodkaDirBox.Text; if ($b) { Get-Open $b } } }
function Stop-Vodka { Stop-Started }
# A build starts minimized to keep its text window out of the way, but the game window can start minimized too. This brings the game up, once.
function Show-Game([IntPtr]$h) {
    $script:shown = $true
    try {
        if (-not ('Native.Win' -as [type])) { Add-Type -Namespace Native -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h); [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h, int how);' }
        if ([Native.Win]::IsIconic($h)) { [void][Native.Win]::ShowWindowAsync($h, 9) }
    } catch { }   # the game still runs, it just stays on the taskbar
}
# Everything the launcher hands to a build, under the names that build uses. What the last start set goes away first.
$script:handed = @()
function Set-VodkaEnv {
    $b = Get-Build $VodkaDirBox.Text; foreach ($k in $script:handed) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }; $script:handed = @()
    if (-not $b -or $b.own) { return }
    if ($b.prefix -eq 'LARP') { Remove-Item Env:LARP_* -ErrorAction SilentlyContinue }
    $x = $b.prefix; $set = [ordered]@{ "${x}_GAME_DIR" = $GameDirBox.Text; "${x}_CACHE_DIR" = (Get-BuildCache $b $CacheDirBox.Text); "${x}_DATA_DIR" = (Get-BuildData $b); "${x}_RESOLUTION" = "$($ResolutionBox.SelectedItem)" }
    if (-not $b.rates.Count -or "$($FrameRateBox.SelectedItem)" -in $b.rates) { $set["${x}_FRAME_RATE"] = "$($FrameRateBox.SelectedItem)" }
    if ((Get-ModStore $b.Home).allOff) { $set["${x}_NO_MODS"] = '1' }
    $more = (Get-BuildSwitches $b $SwitchesBox.Text).Set; foreach ($k in $more.Keys) { $set[$k] = $more[$k] }
    foreach ($k in $set.Keys) { Set-Item "Env:$k" $set[$k] }; $script:handed = @($set.Keys)
}
function Test-Has([string]$dir, [string]$file) { $dir.Trim() -and (Test-Path -LiteralPath ([IO.Path]::Combine($dir.Trim(), $file))) }
function Test-Ready {
    Update-Build
    if (-not $script:build) { Show-Ask $NoBuild 'Open Settings' 'Not now' { Open-Page 'Settings' }; return $false }
    if (-not $script:build.own -and -not (Test-Has $GameDirBox.Text 'game_scarlett_master.exe')) { Show-Ask 'Pick your game folder in Settings first. It has to have game_scarlett_master.exe in it.' 'Open Settings' 'Not now' { Open-Page 'Settings' }; return $false }
    $true
}
function Open-Page([string]$name) { foreach ($r in $Nav.Children) { if ($r.Tag -eq $name) { $r.IsChecked = $true } } }
function Set-Idle([string]$text) {
    $script:state = 'idle'; Clear-Started; $Status.Text = $text; $Swelling.Text = "$($Words.meter)... 0%"; $Bar.Value = 0
    Set-PlayLook $false; $ShowLoading.Visibility = 'Collapsed'; Update-CacheInfo
}
# Starts the build and says so if Windows won't.
function Start-Ran([string]$with, [bool]$small, [string]$log = '') {
    $script:ran = $script:build
    try { Start-Program $script:ran $with $small $log (Get-LogHead); $true } catch { $why = $_.Exception.Message; Set-Idle 'Nothing was started.'; Show-Ask $why 'OK' 'Close' { }; $false }
}
function Start-Step { $with = $script:steps[0]; $script:steps = @($script:steps | Select-Object -Skip 1); Start-Ran $with $true }
function Start-Prepare {
    Save-Settings; Set-VodkaEnv; Update-CacheInfo
    $script:steps = @($script:build.prepare | ForEach-Object { Format-BuildArgs $_ $GameDirBox.Text $ConsoleBox.SelectedItem })
    if (-not (Start-Step)) { return }
    $script:state = 'preparing'; $script:startedAt = Get-Date; $script:grewAt = Get-Date; $script:had = $script:count.Files; $script:most = $script:had
    $Status.Text = $(if ($script:ran.count) { 'Preparing shaders. This takes about ten minutes.' } else { 'Preparing shaders.' }); $Detail.Text = ''; $ShaderNote.Text = ''
    Set-PlayLook $true; Show-Loading
}
function Start-Game {
    [void]@(Clear-PulledMods); Save-Settings; Set-VodkaEnv; $b = $script:build
    $extra = @(if ($Ed.bundled -and 'hook' -in $b.loads) { Start-BundledBefore $b.Home })
    # Without a title bar to follow, nobody knows which window is the game's, so none of them starts minimized.
    if (-not (Start-Ran (Format-BuildArgs @('run', '{exe}', '--execute', '--console', '{console}') $GameDirBox.Text $ConsoleBox.SelectedItem) $b.title $(if ($keepRuns) { New-RunLog $logDir } else { '' }))) { return }
    $script:state = 'loading'; $script:startedAt = Get-Date; $script:shown = $false; $script:said = $null; Clear-Help
    $Status.Text = $Words.starting; $Detail.Text = ''; $Swelling.Text = "$($Words.meter)... 0%"; $Bar.Value = 0
    Set-PlayLook $true
    if ($script:player) { Set-SheetMode $script:player 'press' }
    if ($Ed.bundled -and 'hook' -in $b.loads) { $extra += @(Start-BundledAfter $b.Home $script:proc.Id); if ($extra.Count) { $Detail.Text = $extra -join ' ' } }
}
# A build with its own launcher: open that, and leave the rest to it.
function Start-Own {
    Save-Settings; Set-VodkaEnv; if (-not (Start-Ran '' $false)) { return }
    $script:state = 'open'; $script:startedAt = Get-Date; Set-PlayLook $true; Show-Own
}
function Show-Own {
    $n = $script:ran.name; $Swelling.Text = "$n is open"; $Bar.Value = 0; $Status.Text = "$n is open. Start the game in its window."
    $Detail.Text = "$n uses its own settings. Console, resolution, frame cap, switches and the folders in here don't apply to it."
}
function OnPrepare {
    if ($script:state -ne 'idle' -or -not (Test-Ready) -or -not $script:build.prepare.Count) { return }
    if (Get-Vodka) { Show-Ask "$($script:build.name) is already running. Close it or let it finish, then try again." 'Try again' 'OK' { OnPrepare }; return }
    Start-Prepare
}
function OnPlay {
    if ($script:state -ne 'idle' -or -not (Test-Ready)) { return }
    $n = $script:build.name
    if ($script:build.own) { if (Get-Vodka) { Show-Ask "$n is open already. Use that window, or close it and try again." 'Try again' 'OK' { OnPlay } } else { Start-Own }; return }
    if (Get-Vodka) { Show-Ask "$n is still running from before. It might be preparing shaders. Stop it and start the game?" 'Stop it and play' 'Leave it' { Get-Vodka | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Milliseconds 300; Start-Game }; return }
    Start-Game
}
function OnExit {
    if ($script:state -eq 'idle') { $window.Close() }
    elseif ($script:state -eq 'preparing') { Show-Ask 'Stop preparing shaders? The finished ones are kept, so you can pick it up later.' 'Stop it' 'Keep going' { Stop-Vodka; Close-Loading; Set-Idle 'Shader prep stopped. Run it again any time.' } }
    elseif ($script:state -eq 'open') { Show-Ask "Close $($script:ran.name)? If the game is running, that closes too." 'Close it' 'Leave it open' { Stop-Vodka; Set-Idle "$($script:ran.name) is closed." } }
    else { Show-Ask $Words.ask $Words.askYes $Words.askNo { Stop-Vodka; Close-Session; Set-Idle $Words.stopped } }
}
function Format-Time([TimeSpan]$span) { '{0}:{1:00}' -f [Math]::Floor($span.TotalMinutes), $span.Seconds }
function OnPreparing {
    $n = [Math]::Max(0, $script:count.Files); $now = Get-Date
    if ($script:had -lt 0) { $script:had = $script:count.Files }
    if ($n -gt $script:most) { $script:most = $n; $script:grewAt = $now }
    if ($script:proc.HasExited) {
        $code = $script:proc.ExitCode; if ($code -eq 0 -and $script:steps.Count) { [void](Start-Step); return }
        if ($code -eq 0) { $text = 'Shaders are ready.'; $more = 'Done in {0}. Go play.' -f (Format-Time ($now - $script:startedAt)) }
        else { $text = 'Shader prep stopped early.'; $more = "$($script:ran.name) closed with code $code. The finished shaders are kept, so run it again and it picks up where it stopped." }
        Complete-Loading $text $more ($code -eq 0); Set-Idle $text; $ShaderNote.Text = "$text $more"; return
    }
    $quiet = $now - $script:grewAt
    # With a nearly full cache the file count says nothing, so the bar waits instead of guessing.
    $guess = if (-not $script:ran.count -or $script:had -ge $ShaderGoal * 0.9) { -1 } else { [Math]::Min(99, [int][Math]::Floor($n * 100 / $ShaderGoal)) }
    $line = '{0:N0} shader files ready, {1} so far.' -f $n, (Format-Time ($now - $script:startedAt))
    if (-not $script:ran.count) { $line = "Working for $(Format-Time ($now - $script:startedAt)). $($script:ran.name)'s own window shows how far it is." }
    elseif ($quiet.TotalSeconds -ge $QuietLimit) { $line += " Nothing new for $(Format-Time $quiet). Check the VODKA window if this keeps up." }
    $Swelling.Text = $(if ($guess -ge 0) { "Shaders, about $guess%" } else { 'Checking shaders' }); $Bar.Value = [Math]::Max(0, $guess); $Detail.Text = $line
    Update-Loading $guess $line
}
# The small line under the status. Windows gives no title for a hidden window, so then there's no frame rate to show, and 0 would be made up.
# The last one stays for a few seconds, since a single look can miss it too.
function Format-Speed([double]$gb) {
    if ($script:said -and ((Get-Date) - $script:said.At).TotalSeconds -lt 3) { "$($script:said.Text), $gb GB" }
    elseif ($script:state -eq 'playing') { "$gb GB. The frame rate shows again once the game's window does." } else { "$gb GB" }
}
# Every half a second. The game's title bar says "N fps X ms/frame N draws/frame".
function OnTick {
    if ($script:state -eq 'preparing') { OnPreparing }
    elseif ($script:state -eq 'open') { if (@(Get-Vodka).Count) { Show-Own } else { Set-Idle "$($script:ran.name) is closed."; if ($CloseAfter) { $window.Close() } } }
    elseif ($script:state -ne 'idle') {
        $all = @(Get-Vodka); $p = @($all | Where-Object MainWindowTitle -match '\d+ fps [\d.]+ ms/frame') + $all | Select-Object -First 1
        if (-not $p) { Complete-Run $(if ($script:proc -and $script:proc.HasExited) { $script:proc.ExitCode }) }
        else {
            $draws = 0; $fps = 0; $gb = [Math]::Round($p.PrivateMemorySize64 / 1GB, 1)
            if ($p.MainWindowTitle -match '(\d+) fps [\d.]+ ms/frame (\d+) draws') { $fps = [int]$matches[1]; $draws = [int]$matches[2]; $script:said = @{ At = Get-Date; Text = "$fps fps, $draws draws per frame" }; if (-not $script:shown) { Show-Game $p.MainWindowHandle } }
            if (-not $script:ran.title) {   # nothing to follow, so it only says that it's running
                $script:state = 'playing'; $Status.Text = "$($script:ran.name) is running."; $Detail.Text = "$gb GB. It doesn't say how far the game has loaded."; $Swelling.Text = 'Running'; $Bar.Value = 0
            } elseif ($draws -gt 1000 -or $script:state -eq 'playing') {   # more than 1,000 draws a frame means the world is in
                if ($script:state -ne 'playing') { $script:state = 'playing'; Set-PlayLook $true }
                $Status.Text = $Words.playing; $Detail.Text = Format-Speed $gb; $Swelling.Text = $Words.done; $Bar.Value = 100
            } else {
                # The load takes about a minute: 1.5% a second, held under 69% until the world is in.
                $secs = ((Get-Date) - $script:startedAt).TotalSeconds; $pct = [Math]::Min(68, [int]($secs * 1.5))
                # The first start after a VODKA update read its whole shader cache again. That took 8 minutes on the PC this was measured on.
                if ($secs -ge $LongLoad) { $Status.Text = $(if ($script:ran.count) { 'Still loading. The first start after an update can take about 10 minutes.' } else { 'Still loading. The first start can take a lot longer than the next ones.' }) }
                $Swelling.Text = "$($Words.meter)... $pct%"; $Bar.Value = $pct; $Detail.Text = Format-Speed $gb
            }
            if ($script:state -eq 'playing') { Step-Session $fps $gb }
        }
    } elseif ($script:pageNow -in 'Shaders', 'Play') { Update-CacheInfo }
    $SideState.Text = $(if ($script:state -eq 'idle') { '' } else { $Swelling.Text })
    if ($script:pageNow -eq 'Log') { Update-Log }
    if ($script:find) { Step-Finding }
}

# ---------- after the game ----------
# app\Runs.ps1 reads the log and knows the crashes. A test never writes to somebody's play time or logs.
$logDir = Join-Path $Root 'logs'; $timesPath = Join-Path $Root 'play-time.json'; $keepRuns = -not $NoShow
$script:help = $null; $script:session = $null; $script:lastRun = ''; $script:logSize = -1; $script:times = Read-Times $timesPath
function Get-LogHead {
    $b = $script:build; $ver = if ($Ed.version) { " $($Ed.version)" } else { '' }
    "$($Ed.windowTitle)$ver, $($b.name), $($ConsoleBox.SelectedItem), $($ResolutionBox.SelectedItem), frame cap $($FrameRateBox.SelectedItem), started $((Get-Date).ToString('yyyy-MM-dd HH:mm'))`r`n"
}
# The game is gone. A normal close goes back to ready, anything else gets looked up and explained.
function Complete-Run($code) {
    $b = $script:ran; Close-Session
    if ($code -eq 0) { Set-Idle $Words.stopped; if ($CloseAfter) { $window.Close() }; return }
    $on = @(try { if (-not (Get-ModStore $b.Home).allOff) { Get-Mods $b.Home | ForEach-Object Parts | Where-Object On | ForEach-Object Rel } } catch { })
    $script:help = Get-CrashHelp $b $code $(if ($keepRuns) { Read-LogEnd "$logDir\game.log" 512 } else { '' }) $GameDirBox.Text $on
    Set-Idle 'The game closed or crashed.'; Show-Help
}
function Show-Help {
    $h = $script:help; $text = $h.What + "`n`n" + (@($h.Try | ForEach-Object { "- $_" }) -join "`n")
    $LogHelpText.Text = $text; $LogHelp.Visibility = 'Visible'; $LogHelpLink.Visibility = $(if ($h.Link) { 'Visible' } else { 'Collapsed' })
    Show-Ask "The game crashed.`n`n$text" 'Show the log' 'Close' { Open-Page 'Log' }
}
function Clear-Help { $script:help = $null; $LogHelp.Visibility = 'Collapsed' }
$LogHelpLink.Add_Click({ if ($script:help) { Open-Link $script:help.Link } })

# Counted from when the world is in, about twice a second. A PC that went to sleep doesn't count as playing.
# 0.0 and 5.0, because with 0 and 5 PowerShell rounds the half seconds to whole ones.
function Step-Session([int]$fps, [double]$gb) {
    $now = Get-Date; if (-not $script:session) { $script:session = @{ At = $now; Secs = 0.0; Saved = 0.0; Fps = 0.0; N = 0; Gb = 0.0 } }
    $s = $script:session; $s.Secs += [Math]::Max(0.0, [Math]::Min(5.0, ($now - $s.At).TotalSeconds)); $s.At = $now; $s.Gb = [Math]::Max($s.Gb, $gb); if ($fps -gt 0) { $s.Fps += $fps; $s.N++ }
    if ($s.Secs - $s.Saved -ge 60) { Save-Session }   # so a PC that crashes with the game costs a minute at most
    Update-RunStats
}
function Save-Session {
    $s = $script:session; if (-not $s -or -not $keepRuns -or $s.Secs -le $s.Saved) { return }
    try { $script:times = Add-Time $timesPath ($s.Secs - $s.Saved) $s.Secs ($s.Saved -eq 0); $s.Saved = $s.Secs } catch { }   # a full disk never gets in the way of the game
}
function Close-Session {
    $s = $script:session; if ($s) { Save-Session; $script:lastRun = "Last time: $(Format-Long $s.Secs)$(if ($s.N) { ', {0:N0} fps on average' -f ($s.Fps / $s.N) })."; $script:session = $null }
    Update-RunStats
}
function Update-RunStats {
    $s = $script:session; $all = $script:times.seconds; $line = @()
    if ($s) {
        $RunClock.Text = Format-Clock $s.Secs; if ($s.N) { $line += '{0:N0} fps on average, {1} GB at most.' -f ($s.Fps / $s.N), $s.Gb }
        $all += $s.Secs - $s.Saved; if ($all -ge $s.Secs + 60) { $line += "$(Format-Long $all) in total." }
    } else { if ($all -ge 60) { $line += "You've played $(Format-Long $all)." }; if ($script:lastRun) { $line += $script:lastRun } }
    $RunClock.Visibility = $(if ($s) { 'Visible' } else { 'Collapsed' }); $RunStats.Text = $line -join ' '; $RunStats.Visibility = $(if ($line.Count) { 'Visible' } else { 'Collapsed' })
}

# ---------- log page ----------
# Only reads the file again when it has grown, and stays where you scrolled to.
function Update-Log {
    $file = "$logDir\game.log"; $size = if ([IO.File]::Exists($file)) { (New-Object IO.FileInfo $file).Length } else { 0 }
    $SaveLog.IsEnabled = $LogFolder.IsEnabled = $size -gt 0; $b = $script:build
    $LogAbout.Text = $(if ($b -and $b.own) { "$($b.name) starts the game by itself, so its log isn't in here. Look in its own launcher.$(if ($size) { ' This is the last game that this launcher started.' })" }
        elseif ($script:state -in 'loading', 'playing') { "What $($script:ran.name) says while the game is running." } elseif ($size) { 'What the last game said, from start to end.' } else { 'Nothing yet. Once you play, everything the build says shows up here.' })
    if ($size -eq $script:logSize) { return }
    $down = $script:logSize -lt 0 -or $LogText.VerticalOffset + $LogText.ViewportHeight -ge $LogText.ExtentHeight - 30; $at = $LogText.VerticalOffset
    $script:logSize = $size; $LogText.Text = Read-LogEnd $file 96; if ($down) { $LogText.ScrollToEnd() } else { $LogText.ScrollToVerticalOffset($at) }
}
# One text file for a bug report. Nothing gets uploaded, it's yours to send.
function Save-LogCopy([string]$to) {
    $h = $script:help; $on = @(try { $d = Get-ModDir; if ($d) { Get-Mods $d | ForEach-Object Parts | Where-Object On | ForEach-Object Rel } } catch { }); $w = [Environment]::OSVersion.Version
    $top = @("Windows $w", "Mods that are on: $(if ($on.Count) { $on -join ', ' } else { 'none' })"); if ($h) { $top += "What the launcher made of it: $($h.What) $(if ($h.Code) { "($($h.Code))" })" }
    [IO.File]::WriteAllText($to, (Hide-Names (($top -join "`r`n") + "`r`n`r`n" + (Read-LogEnd "$logDir\game.log" 8192))))
}
$SaveLog.Add_Click({
        $pick = New-Object Microsoft.Win32.SaveFileDialog; $pick.FileName = "$($Ed.title.ToLower())-log-$((Get-Date).ToString('yyyy-MM-dd')).txt"; $pick.Filter = 'Text (*.txt)|*.txt'; $pick.InitialDirectory = [Environment]::GetFolderPath('Desktop')
        if ($pick.ShowDialog($window)) { try { Save-LogCopy $pick.FileName; $LogNote.Text = 'Saved. Have a look at it before you send it to anyone.' } catch { $LogNote.Text = "That didn't work. $($_.Exception.GetBaseException().Message)" } }
    })
$LogFolder.Add_Click({ if ([IO.Directory]::Exists($logDir)) { Start-Process explorer.exe "`"$logDir`"" } })

# ---------- finding the game and the build ----------
# app\Finding.ps1 does the looking. An empty box gets filled in when there's only one to pick from. Nothing is saved until you press Save settings.
$script:find = $null
function Start-Find([string[]]$roots = (Get-FindRoots $Root)) {
    if ($script:find) { return }; $FindList.Children.Clear(); $FindNote.Text = 'Looking...'; $FindButton.IsEnabled = $false; $script:find = Start-Finding $roots
}
function Step-Finding {
    $f = $script:find; if (-not $f.Done) { $FindNote.Text = 'Looking... {0:N0} folders so far.' -f $f.Seen; return }
    $script:find = $null; $FindButton.IsEnabled = $true; $games = @($f.Games.ToArray() | Select-Object -Unique); $found = @(Get-FoundBuilds $f); $did = @()
    if ($games.Count -eq 1 -and -not (Test-Has $GameDirBox.Text $GameExe)) { $GameDirBox.Text = $games[0]; $did += 'your game' }
    if ($found.Count -eq 1 -and -not (Get-Build $VodkaDirBox.Text)) { $VodkaDirBox.Text = $found[0].Home; $did += $found[0].name }
    foreach ($g in $games) { if ($g -ne $GameDirBox.Text.Trim().TrimEnd('\')) { Add-Found 'Game' $g $GameDirBox } }
    foreach ($b in $found) { if ($b.Home -ne $VodkaDirBox.Text.Trim().TrimEnd('\')) { Add-Found $b.name $b.Home $VodkaDirBox } }
    $no = @(if (-not $games.Count) { 'your game' }; if (-not $found.Count) { 'a build' })
    $FindNote.Text = @(if ($did.Count) { "Found $($did -join ' and ') and filled it in below. Press Save settings to keep it." }; if ($FindList.Children.Count) { 'Pick from the list if you want another one.' }
        if ($no.Count) { "Couldn't find $($no -join ' or ')$(if ($f.Late) { ' in time' }). Use Browse and pick the folder yourself." }; if (-not $did.Count -and -not $FindList.Children.Count -and -not $no.Count) { 'What you have picked is all there is.' }) -join ' '
    Update-Build
}
function Add-Found([string]$what, [string]$path, $box) {
    $d = New-Bit 'DockPanel' @{ Margin = '0,8,0,0' }; $b = New-Bit 'Button' @{ Content = 'Use this'; Padding = '14,6'; Margin = '10,0,0,0'; Tag = @{ Box = $box; Path = $path; Row = $d } }
    $b.Add_Click({ $t = $this.Tag; $t.Box.Text = $t.Path; $FindList.Children.Remove($t.Row); $FindNote.Text = 'Filled in below. Press Save settings to keep it.'; Update-Build })
    [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$d.Children.Add($b); [void]$d.Children.Add((New-Bit 'TextBlock' @{ Text = "${what}: $path"; TextWrapping = 'Wrap'; VerticalAlignment = 'Center' })); [void]$FindList.Children.Add($d)
}
$FindButton.Add_Click({ Start-Find })
function Show-FirstStart {
    if ((Get-Build $VodkaDirBox.Text) -and (Test-Has $GameDirBox.Text $GameExe)) { return }
    Show-Ask 'First time here? I can look for your game and your build on this PC. It only reads the names of folders and files, and nothing leaves your PC.' 'Look for them' "I'll pick them myself" { Open-Page 'Settings'; Start-Find }
}

# ---------- straight into the game ----------
function Save-Shortcut([string]$folder) {
    $icon = Join-Path $Root 'shortcut.ico'
    try {
        $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create((New-Object Windows.Media.Imaging.TransformedBitmap $Logo.Source, (New-Object Windows.Media.ScaleTransform (128 / $Logo.Source.PixelWidth), (128 / $Logo.Source.PixelHeight)))))
        $m = New-Object IO.MemoryStream; $e.Save($m); Write-Icon $icon $m.ToArray() 128
    } catch { $icon = '' }   # then it gets the plain PowerShell icon
    $to = Join-Path $folder "Play $($Ed.windowTitle -replace ' Launcher$').lnk"; New-StartShortcut $to $SealScript $icon "Starts the game with $($Ed.windowTitle)"; $to
}
$MakeShortcut.Add_Click({ try { $to = Save-Shortcut ([Environment]::GetFolderPath('Desktop')); $ShortcutNote.Text = "There's a new shortcut on your desktop: $([IO.Path]::GetFileNameWithoutExtension($to)). If you move the launcher, make a new one." } catch { $ShortcutNote.Text = "That didn't work. $($_.Exception.GetBaseException().Message)" } })
function Copy-Line([string]$text, [string]$said) { try { [Windows.Clipboard]::SetText($text); $ShortcutNote.Text = $said } catch { $ShortcutNote.Text = "Another program is using the clipboard. Try again." } }
$SteamHelp.Add_Click({ $SteamBox.Visibility = $(if ($SteamBox.Visibility -eq 'Visible') { 'Collapsed' } else { 'Visible' }); $ShortcutNote.Text = '' })
$SteamExe.Add_Click({ Copy-Line $PowerShellExe 'Copied the program.' })
$SteamLine.Add_Click({ Copy-Line (Get-StartLine $SealScript $true) 'Copied the launch options.' })

# ---------- mods ----------
# app\Mods.ps1 does the file work. This is the page in front of it.
$script:adding = $null
# The folder mods go into. Nothing when there's no build, or when it keeps its mods to itself.
function Get-ModDir { $b = Get-Build $VodkaDirBox.Text; if ($b -and @($b.loads).Count) { $b.Home } }
function Get-NoMods { $b = Get-Build $VodkaDirBox.Text; if ($b) { "$($b.name) looks after its own mods. Add them in its own launcher." } else { $NoBuild } }
function Test-ModsFree {
    if (-not (Get-ModDir)) { $ModNote.Text = Get-NoMods; return $false }
    if ($script:state -ne 'idle' -or (Get-Vodka)) { $ModNote.Text = "Close the game and $((Get-Build $VodkaDirBox.Text).name) first. Mods can only change while they're closed."; return $false }
    $true
}
# Our own mods that got pulled leave when this page opens and before the game starts. If one can't be moved, the game still starts.
function Clear-PulledMods { $d = Get-ModDir; if ($d -and $script:state -eq 'idle' -and -not (Get-Vodka)) { try { Remove-PulledMods $d $script:pulled } catch { } } }
# Runs one change, says what happened, and shows the list as it is now.
function Invoke-ModChange([scriptblock]$change, [string]$said, [bool]$copy = $false) {
    if (-not (Test-ModsFree)) { return }
    try { $made = if ($copy) { Copy-Saves (Get-ModDir) }; & $change; $ModNote.Text = "$said$(if ($made) { ' Your saves were copied first.' })" } catch { $ModNote.Text = $_.Exception.Message }
    Update-Mods
}
function New-ModRow($mod, [bool]$allOff) {
    $row = New-Bit 'Border' @{ Background = $AllMods.Background; CornerRadius = '8'; Padding = '16,11'; Margin = '0,0,0,8' }; $d = New-Bit 'DockPanel' @{}
    $side = New-Bit 'StackPanel' @{ Orientation = 'Horizontal'; VerticalAlignment = 'Center'; Margin = '14,0,0,0' }; [Windows.Controls.DockPanel]::SetDock($side, 'Right')
    if ($mod.CanRemove) {
        $x = New-Bit 'Button' @{ Style = $window.FindResource('Link'); Content = 'Remove'; Tag = $mod; VerticalAlignment = 'Center' }
        $x.Add_Click({ if (Test-ModsFree) { $script:target = $this.Tag; $n = @(Get-Extras (Get-ModDir) $this.Tag).Count + $this.Tag.Parts.Count - 1
                    Show-Ask "Remove $($this.Tag.Name)$(if ($n) { " and the $n other file$(if ($n -gt 1) { 's' }) that came with it" })? It goes to the Recycle Bin." 'Remove it' 'Keep it' { Invoke-ModChange { Remove-Mod (Get-ModDir) $script:target } "$($script:target.Name) is in the Recycle Bin." } } })
        $side.Children.Add($x) | Out-Null
    }
    if ($mod.CanToggle) {
        $b = New-Bit 'Button' @{ Content = $(if ($mod.On) { 'On' } else { 'Off' }); Width = 74; Padding = '0,8'; Tag = $mod; IsEnabled = -not $allOff; ToolTip = $(if ($mod.On) { 'Click to turn it off' } else { 'Click to turn it on' }) }
        if ($mod.On) { $b.Style = $window.FindResource('Main') }
        $b.Add_Click({ $script:target = $this.Tag; Invoke-ModChange { Set-Mod (Get-ModDir) $script:target (-not $script:target.On) } "$($script:target.Name) is $(if ($script:target.On) { 'off' } else { 'on' })." (-not $script:target.On) })
        $side.Children.Add($b) | Out-Null
    }
    $s = New-Bit 'StackPanel' @{ VerticalAlignment = 'Center' }
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $mod.Name; FontSize = 16; FontWeight = 'SemiBold'; TextTrimming = 'CharacterEllipsis'; ToolTip = $mod.From.Replace('/', '\') })) | Out-Null
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $mod.What; Style = $window.FindResource('Quiet') })) | Out-Null
    if ($mod.Note) { $s.Children.Add((New-Bit 'TextBlock' @{ Text = $mod.Note; TextWrapping = 'Wrap'; FontSize = 13; Foreground = $Swelling.Foreground; Margin = '0,2,0,0' })) | Out-Null }
    $news = Get-ModNews (Get-ModDir) $mod
    if ($news) {
        $w = New-Bit 'WrapPanel' @{ Margin = '0,3,0,0' }; $w.Children.Add((New-Bit 'TextBlock' @{ Text = $news.Text; FontSize = 13; FontWeight = 'SemiBold'; Foreground = $Swelling.Foreground; Margin = '0,0,10,0'; VerticalAlignment = 'Center' })) | Out-Null
        $w.Children.Add((New-Link 'Get it' $news.Page)) | Out-Null; $s.Children.Add($w) | Out-Null
    }
    if (-not $mod.On) { $s.Opacity = 0.6 }
    $d.Children.Add($side) | Out-Null; $d.Children.Add($s) | Out-Null; $row.Child = $d; $row.Tag = $mod; $row
}
# One of the mods that come with the launcher (app\Bundled.ps1), before it's put in. After that it's in the list like any other.
function New-BoxRow($mod) {
    $row = New-Bit 'Border' @{ Background = $AllMods.Background; CornerRadius = '8'; Padding = '16,11'; Margin = '0,0,0,8'; Tag = $mod }; $d = New-Bit 'DockPanel' @{}
    $b = New-Bit 'Button' @{ Style = $window.FindResource('Main'); Content = $(if ($script:board -and $mod.Get) { 'Stop' } elseif ($mod.In) { 'Get them' } else { 'Put it in' }); Padding = '16,8'; Margin = '14,0,0,0'; VerticalAlignment = 'Center'; Tag = $mod }; [Windows.Controls.DockPanel]::SetDock($b, 'Right')
    $b.Add_Click({ Invoke-Bundled $this.Tag.id })
    $s = New-Bit 'StackPanel' @{ VerticalAlignment = 'Center' }
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $mod.name; FontSize = 16; FontWeight = 'SemiBold' })) | Out-Null
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = $mod.what; Style = $window.FindResource('Quiet') })) | Out-Null
    $s.Children.Add((New-Bit 'TextBlock' @{ Text = "It needs ViceHook, so that goes in with it."; TextWrapping = 'Wrap'; FontSize = 13; Foreground = $Swelling.Foreground; Margin = '0,2,0,0' })) | Out-Null
    $d.Children.Add($b) | Out-Null; $d.Children.Add($s) | Out-Null; $row.Child = $d; $row
}
function Update-Mods {
    $ModBox.Children.Clear(); $ModList.Children.Clear(); $dir = Get-ModDir; $GetVise.Visibility = 'Collapsed'; $script:mods = @()
    $AddMods.IsEnabled = $AllMods.IsEnabled = $ModsFolder.IsEnabled = [bool]$dir; $SaveCopies.IsEnabled = $dir -and (Get-SaveDir $dir); $ModUpdates.IsEnabled = $dir -and -not $script:modUpd.Jobs
    $b = Get-Build $VodkaDirBox.Text; $AllMods.Visibility = $(if ($b -and -not $b.prefix) { 'Collapsed' } else { 'Visible' })
    $ModAbout.Text = $(if (-not $b -or 'vise' -in $b.loads) { 'Drop a mod in here, or press Add mods. Zips, folders, .asi, .dll and .luau files all work.' } elseif ('native' -in $b.loads) { "Drop a mod in here, or press Add mods. $($b.name) loads .asi and .dll mods, also from a zip or a folder." } elseif ('dll' -in $b.loads) { "Drop a mod in here, or press Add mods. $($b.name) loads .dll mods from here, also out of a zip or a folder. Add any other kind in its own launcher." } else { "$($b.name) has its own place for mods." })
    if (-not $dir) { $AllMods.Content = 'Turn all mods off'; $ModNote.Text = Get-NoMods; return }
    $gone = @(Clear-PulledMods); if ($gone.Count) { $ModNote.Text = "$($gone -join ' and ') got pulled because someone who made part of it asked. It's in the Recycle Bin." }
    try { $script:mods = @(Get-Mods $dir); if ($Ed.bundled) { foreach ($m in $script:mods) { $m.Name = Get-BundledName $m } }; $off = (Get-ModStore $dir).allOff } catch { $ModNote.Text = "The mods couldn't be read. $($_.Exception.Message)"; return }
    $AllMods.Content = $(if ($off) { 'Turn mods back on' } else { 'Turn all mods off' }); $AllMods.Tag = $off
    if ('vise' -in $b.loads -and -not (Get-Loaders $dir).Vise) { $GetVise.Visibility = 'Visible' }
    $box = @(if ($Ed.bundled -and 'hook' -in $b.loads) { Clear-OldPacks; Clear-OldBoards $dir; Get-Bundled $dir }); if ($box.Count) { $ModBox.Children.Add((New-Bit 'TextBlock' @{ Text = 'Comes with this launcher'; FontSize = 15; Margin = '0,0,0,8' })) | Out-Null; foreach ($m in $box) { $ModBox.Children.Add((New-BoxRow $m)) | Out-Null } }
    $top = if ($off) { 'All mods are off, so the game starts clean. Turn them back on and everything goes back to how it was.' } elseif ((Get-BuildSwitches $b $SwitchesBox.Text).Set["$($b.prefix)_NO_MODS"] -eq '1') { "NO_MODS=1 is in your Switches, so $($b.name) skips everything in its mods folder." } elseif (-not $script:mods.Count) { 'No mods yet.' } else { '' }
    if ($top) { $ModList.Children.Add((New-Bit 'TextBlock' @{ Text = $top; FontSize = 15; TextWrapping = 'Wrap'; Margin = '0,0,0,12' })) | Out-Null }
    foreach ($m in $script:mods) { $ModList.Children.Add((New-ModRow $m $off)) | Out-Null }
}
function Clear-Adding {
    $a = $script:adding; $script:adding = $null
    if ($a -and [IO.Directory]::Exists($a.Stage)) { try { [IO.Directory]::Delete($a.Stage, $true) } catch { } }
}
# Reads everything first, then says where it would go and asks. Nothing is copied before the yes.
function OnAddMods([string[]]$paths) {
    $paths = @($paths | Where-Object { $_ }); if (-not $paths.Count -or -not (Test-ModsFree)) { return }
    Clear-Adding; $dir = Get-ModDir; $bad = @(); $plans = @(); $loose = @()
    $script:adding = @{ Stage = [IO.Path]::Combine([IO.Path]::GetTempPath(), "launcher-mods-$([Guid]::NewGuid().ToString('N'))"); Plans = @(); Said = '' }
    [Windows.Input.Mouse]::OverrideCursor = [Windows.Input.Cursors]::Wait
    try {
        $sources = foreach ($p in $paths) { try { $s = Read-ModSource $p $script:adding.Stage; if ($s.Files.Count -eq 1 -and $s.Files[0].From -eq $p) { $loose += $s } else { $s } } catch { $bad += "$([IO.Path]::GetFileName($p)): $($_.Exception.Message)" } }
        # Single files picked together belong together, like a mod and its settings file.
        if ($loose.Count) { $sources = @($sources) + [pscustomobject]@{ Name = $loose[0].Name; Files = @($loose | ForEach-Object { $_.Files[0] }) } }
        foreach ($s in $sources | Where-Object { $_ }) { try { $p = Get-ModPlan $dir $s; Assert-Loads $dir $p; $p | Add-Member Over @(Get-ModJobs $dir $p | Where-Object There).Count; $plans += $p } catch { $bad += "$($s.Name): $($_.Exception.Message)" } }
    } finally { [Windows.Input.Mouse]::OverrideCursor = $null }
    $ModNote.Text = $bad -join "`n"; $script:adding.Plans = $plans; $script:adding.Said = $ModNote.Text
    if (-not $plans.Count) { Clear-Adding; return }
    $text = foreach ($p in $plans) {
        $to = @($p.Files | ForEach-Object { if ($_.To -match '^(packages/[^/]+|mods/(?:scripts|stream)/[^/]+|[^/]+)/') { $matches[1].Replace('/', '\') } else { 'the build folder' } } | Select-Object -Unique)
        "Add $($p.Name)? $($p.Files.Count) file$(if ($p.Files.Count -ne 1) { 's go' } else { ' goes' }) into $($to -join ', ')."
        if ($p.Needs.Count) { "It needs $($p.Needs -join ' and ') to work, and you don't have that yet." }
        if ($p.Over) { "It replaces $($p.Over) file$(if ($p.Over -ne 1) { 's' }) you already have. The old ones go to the Recycle Bin." }
        if ($p.Skipped.Count) { "Not copied: $(@($p.Skipped | Select-Object -First 5) -join ', ')$(if ($p.Skipped.Count -gt 5) { " and $($p.Skipped.Count - 5) more" }). If the mod needs those, follow its own guide." }
    }
    Show-Ask ((@($text) + 'Only say yes if you trust where it came from.') -join "`n`n") 'Add' 'Cancel' {
        if (-not (Test-ModsFree)) { Clear-Adding; return }
        $dir = Get-ModDir; $said = @($script:adding.Said | Where-Object { $_ })
        try { $made = Copy-Saves $dir } catch { $ModNote.Text = $_.Exception.Message; Clear-Adding; return }
        foreach ($p in $script:adding.Plans) { try { Install-Mod $dir $p; $said += "$($p.Name) is in." } catch { $said += "$($p.Name): $($_.Exception.Message)" } }
        if ($made) { $said += 'Your saves were copied first.' }; Clear-Adding; $ModNote.Text = $said -join "`n"; Update-Mods
    }
}
$GetVise = New-Link 'Get VISE, the loader most script mods need' 'https://github.com/letilav0/VISE/releases/latest'
$ModLinks.Children.Add((New-Link 'Find mods on PortWatch' 'https://portwatch-vi.xyz/mods/')) | Out-Null; $ModLinks.Children.Add($GetVise) | Out-Null
$AddMods.Add_Click({
        if (-not (Test-ModsFree)) { return }
        $pick = New-Object Microsoft.Win32.OpenFileDialog; $pick.Multiselect = $true; $pick.Title = 'Pick mods to add'; $pick.Filter = 'Mods|*.zip;*.asi;*.dll;*.luau;*.lua;*.ini|All files|*.*'
        if ($pick.ShowDialog($window)) { OnAddMods $pick.FileNames }
    })
$ModsPage.Add_DragOver({ param($s, $e) $e.Effects = $(if ($e.Data.GetDataPresent('FileDrop')) { 'Copy' } else { 'None' }); $e.Handled = $true })
$ModsPage.Add_Drop({ param($s, $e) $e.Handled = $true; if ($Ask.Visibility -ne 'Visible') { OnAddMods ([string[]]$e.Data.GetData('FileDrop')) } })
$AllMods.Add_Click({ $script:turnOn = [bool]$this.Tag; Invoke-ModChange { Set-AllMods (Get-ModDir) $script:turnOn } $(if ($script:turnOn) { 'Mods are back on.' } else { '' }) $script:turnOn })
$ModUpdates.Add_Click({ Start-ModCheck })
$ModsFolder.Add_Click({ $d = Get-ModDir; if ($d) { $m = [IO.Path]::Combine($d, 'mods'); [void][IO.Directory]::CreateDirectory($m); Start-Process explorer.exe -ArgumentList "`"$m`"" } })
$SaveCopies.Add_Click({ $d = Get-ModDir; if ($d) { $m = [IO.Path]::Combine($d, 'save-copies'); if ([IO.Directory]::Exists($m)) { Start-Process explorer.exe -ArgumentList "`"$m`"" } else { $ModNote.Text = 'No copies yet. One gets made before a mod goes in or gets turned on.' } } })
$AskNo.Add_Click({ Clear-Adding })
# Files may have been changed in Explorer in the meantime.
$window.Add_Activated({ if ($script:pageNow -eq 'Mods' -and $Ask.Visibility -ne 'Visible') { Update-Mods } })

# ---------- shader loading screen: its own window, it never touches VODKA's ----------
$script:load = $null
function Show-Loading {
    if ($script:load -and $script:load.Done) { Close-Loading }
    if ($script:load) { $script:load.Window.Activate() | Out-Null; return }
    $w = Read-Xaml @"
<Window $ns Width="1120" Height="720" MinWidth="760" MinHeight="520" WindowStartupLocation="CenterScreen" Background="{{bg}}" Foreground="{{text}}" FontFamily="Segoe UI" FontSize="14" UseLayoutRounding="True">
    <Window.Resources>$styles</Window.Resources>
    <Grid><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <Grid ClipToBounds="True"><Image x:Name="Glow" Stretch="UniformToFill" Opacity="0.45"/><Image x:Name="ArtA" Stretch="Uniform" Margin="0,14"/><Image x:Name="ArtB" Stretch="Uniform" Margin="0,14" Opacity="0"/>
            <Button x:Name="Credit" Style="{StaticResource Credit}" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="16,0,0,14" Visibility="Collapsed"/></Grid>
        <Border Grid.Row="1" Background="{{side}}" Padding="26,18,26,20"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <StackPanel Margin="0,0,26,0"><DockPanel><TextBlock x:Name="Percent" DockPanel.Dock="Right" FontSize="20" FontWeight="SemiBold" Foreground="{{link}}" VerticalAlignment="Bottom"/><TextBlock x:Name="Big" FontSize="24" FontWeight="SemiBold" Text="Preparing shaders"/></DockPanel>
                <Grid Margin="0,10,0,8"><ProgressBar x:Name="LoadBar"/><Canvas x:Name="Lane" Height="12" ClipToBounds="True" Visibility="Collapsed"><Rectangle x:Name="Runner" Canvas.Left="-160" Width="160" Height="12" RadiusX="6" RadiusY="6" Fill="{{accent}}"/></Canvas></Grid>
                <TextBlock x:Name="Line" Style="{StaticResource Quiet}"/></StackPanel>
            <Button x:Name="Hide" Grid.Column="1" Content="Hide this" VerticalAlignment="Center"/></Grid></Border></Grid></Window>
"@
    $w.Title = "$($Ed.windowTitle): preparing shaders"; $w.Icon = $window.Icon
    $l = @{ Window = $w; Done = $false; Deck = (New-Deck $Ed.loading); Step = 0 }
    foreach ($n in 'Glow', 'ArtA', 'ArtB', 'Credit', 'Percent', 'Big', 'LoadBar', 'Lane', 'Runner', 'Line', 'Hide') { $l[$n] = $w.FindName($n) }
    $l.Front = $l.ArtA; $l.Back = $l.ArtB; $script:load = $l
    $l.Hide.Add_Click({ Close-Loading }); $l.Credit.Add_Click({ Open-Link $this.Tag })
    $w.Add_Closed({ $artTimer.Stop(); $script:load = $null; $ShowLoading.Visibility = $(if ($script:state -eq 'preparing') { 'Visible' } else { 'Collapsed' }) })
    if ($l.Deck.All.Count) { Show-LoadingArt $l.Deck.All[0] } else { $l.Glow.Source = $Beach.Source; $l.Glow.Opacity = 1 }
    $ShowLoading.Visibility = 'Collapsed'; $artTimer.Start()
    if ($NoShow) { $w.WindowStartupLocation = 'Manual'; $w.Left = -6000; $w.Top = 0; $w.ShowActivated = $false; $w.ShowInTaskbar = $false }
    $w.Show()
}
function Show-LoadingArt([string]$id) {
    $l = $script:load; $p = Get-Piece $id; $l.Back.Source = Get-Pic $p.file; $l.Glow.Source = Get-Pic $p.file 0 20
    Set-Fade $l.Back 1 $FadeMs; Set-Fade $l.Front 0 $FadeMs; $was = $l.Front; $l.Front = $l.Back; $l.Back = $was; $l.Now = $id; Set-Credit $l.Credit $p
}
function Update-Loading([int]$guess, [string]$line) {
    $l = $script:load; if (-not $l) { return }
    $l.Line.Text = $line
    if ($guess -ge 0) { $l.LoadBar.Value = $guess; $l.Percent.Text = "About $guess%"; $l.Lane.Visibility = 'Collapsed'; return }
    $l.Percent.Text = 'Working'; $l.LoadBar.Value = 0; $l.Lane.Visibility = 'Visible'; $l.Step = ($l.Step + 1) % 12
    $to = ($l.Lane.ActualWidth + 160) * $l.Step / 11 - 160; $ms = if ($l.Step) { 500 } else { 0 }
    $l.Runner.BeginAnimation([Windows.Controls.Canvas]::LeftProperty, (New-Object Windows.Media.Animation.DoubleAnimation ([double]$to), ([Windows.Duration][TimeSpan]::FromMilliseconds($ms))))
}
function Complete-Loading([string]$big, [string]$line, [bool]$ok) {
    $l = $script:load; if (-not $l) { return }
    $l.Done = $true; $l.Big.Text = $big; $l.Line.Text = $line; $l.Percent.Text = $(if ($ok) { '100%' } else { '' }); $l.Lane.Visibility = 'Collapsed'; if ($ok) { $l.LoadBar.Value = 100 }; $l.Hide.Content = 'Close'
}
function Close-Loading { if ($script:load) { $script:load.Window.Close() } }
$artTimer = New-Object Windows.Threading.DispatcherTimer; $artTimer.Interval = [TimeSpan]::FromSeconds(10)
$artTimer.Add_Tick({ $l = $script:load; if ($l -and $l.Window.WindowState -ne 'Minimized' -and $l.Deck.All.Count -gt 1) { Show-LoadingArt (Get-Next $l.Deck) } })

# ---------- extras ----------
if ($Ed.shifts) { . (Join-Path $Root 'app\Wild.ps1') }

# ---------- the rare one ----------
# One start in 200, Jason shows up with his apples. Never when Windows animations are off, or if the art was pulled.
$ScareOdds = 200
function Test-Scare([int]$roll) { [bool]($Ed.scare -and $Ed.scare -notin $script:pulled -and ($Jumpscare -or ($roll -eq 0 -and [Windows.SystemParameters]::ClientAreaAnimation))) }
function Show-Scare {
    try {
        $ScarePic.Source = Get-Pic (Get-Piece $Ed.scare).file
        $script:boom = New-Object Media.SoundPlayer (Open-Asset 'boom.wav'); $script:boom.Load()
        $z = New-Object Windows.Media.ScaleTransform 1, 1; $ScarePic.RenderTransform = $z
        $grow = New-Object Windows.Media.Animation.DoubleAnimation 1.0, 1.7, ([Windows.Duration][TimeSpan]::FromMilliseconds(600))
        $Scare.Visibility = 'Visible'; if (-not $NoShow) { $script:boom.Play() }
        foreach ($side in 'ScaleX', 'ScaleY') { $z.BeginAnimation([Windows.Media.ScaleTransform]::"${side}Property", $grow) }
        $scareTimer.Interval = [TimeSpan]::FromMilliseconds(600); $script:scareOn = $true; $scareTimer.Start()
    } catch { Hide-Scare }   # a joke that fails never gets in the way of the launcher
}
function Hide-Scare { $scareTimer.Stop(); $script:scareOn = $false; $Scare.Visibility = 'Collapsed'; $ScarePic.Source = $null }
$script:scareOn = $false
$scareTimer = New-Object Windows.Threading.DispatcherTimer; $scareTimer.Interval = [TimeSpan]::FromMilliseconds(900)
$scareTimer.Add_Tick({ if ($script:scareOn) { Hide-Scare } else { $scareTimer.Stop(); Show-Scare } })
if (Test-Scare (Get-Random -Maximum $ScareOdds)) { $window.Add_ContentRendered({ $scareTimer.Start() }) }

# ---------- go ----------
$PrepareButton.Add_Click({ OnPrepare }); $ShowLoading.Add_Click({ Show-Loading })
$PlayButton.Add_Click({ OnPlay }); $SheetPlay.Add_Click({ OnPlay }); $ExitButton.Add_Click({ OnExit })
$timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromMilliseconds(500); $timer.Add_Tick({ OnTick })
# Closing the launcher closes the game too, after asking. Shader prep is left to finish on its own.
$script:closeOk = $false
$window.Add_Closing({ param($s, $e)
        $playing = $script:state -in 'loading', 'playing'
        if ($playing -and -not $script:closeOk) { $e.Cancel = $true; Show-Ask 'The game is still running. Closing the launcher closes it too.' 'Close both' 'Keep playing' { $script:closeOk = $true; $window.Close() }; return }
        foreach ($x in $timer, $girlTimer, $readyTimer, $sideTimer, $sheetTimer, $quoteTimer, $updTimer, $scareTimer) { $x.Stop() }
        if ($script:find) { $script:find.On = $false }; if ($playing) { Close-Session }
        $script:count.On = $false; $script:state = 'idle'; Close-Loading; Clear-Adding; if ($Ed.bundled) { $boardTimer.Stop(); if ($script:board -and $script:board.Client) { $script:board.Client.CancelAsync() } }; if ($playing) { Stop-Vodka }
    })
Update-Build; Update-RunStats
$Nav.Children[0].IsChecked = $true
if ($Play) { $window.Add_ContentRendered({ OnPlay }) } elseif ($firstStart -and -not $NoShow) { $window.Add_ContentRendered({ Show-FirstStart }) }
$timer.Start(); $sideTimer.Start(); if ($girls.All.Count -gt 1) { $girlTimer.Start() }; if ($script:player) { $sheetTimer.Start() }; if ($lines.Count -gt 1) { $quoteTimer.Start() }
if (-not $NoShow) { $window.ShowDialog() | Out-Null }
