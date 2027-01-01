# The launcher's look. Needs $Root, the launcher's folder.
# A finished launcher keeps its art, words and quotes encrypted in one file, assets.pack, and only opens it if nothing's been
# changed (see Vault.ps1). Unfinished ones, where $Seal is empty, read the loose assets folder.
$Assets = Join-Path $Root 'assets'; $script:vault = $null
if ($Seal) {
    . (Join-Path $Root 'app\Vault.ps1')
    $packFile = Join-Path $Root 'assets.pack'
    if (-not [IO.File]::Exists($packFile)) { throw 'Its art is missing. Unzip the launcher again.' }
    $script:vault = Open-Vault $packFile $Seal $SealKey $SealScript (Join-Path $Root 'app')
}
function Test-Asset([string]$file) { if ($script:vault) { $script:vault.Index.ContainsKey($file.Replace('\', '/')) } else { [IO.File]::Exists((Join-Path $Assets $file)) } }
function Open-Asset([string]$file) { if ($script:vault) { Read-Vault $script:vault $file } else { New-Object IO.MemoryStream (, [IO.File]::ReadAllBytes((Join-Path $Assets $file))) } }
function Read-Asset([string]$file) { (New-Object IO.StreamReader (Open-Asset $file), ([Text.Encoding]::UTF8)).ReadToEnd() }
$Ed = Read-Asset 'edition.json' | ConvertFrom-Json
$ns = 'xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"'

# Color names in double braces come from edition.json.
function Read-Xaml([string]$text) {
    foreach ($c in $Ed.color.PSObject.Properties) { $text = $text.Replace("{{$($c.Name)}}", $c.Value) }
    [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$text)))
}
function Get-Pic([string]$file, [int]$high = 0, [int]$wide = 0) {
    $b = New-Object Windows.Media.Imaging.BitmapImage
    $b.BeginInit(); $b.CacheOption = 'OnLoad'
    if ($high) { $b.DecodePixelHeight = $high }; if ($wide) { $b.DecodePixelWidth = $wide }
    $b.StreamSource = Open-Asset $file; $b.EndInit(); $b.Freeze(); $b
}
function New-Bit([string]$type, $props) { New-Object "Windows.Controls.$type" -Property $props }

$styles = @'
        <Style x:Key="Head" TargetType="TextBlock"><Setter Property="FontFamily" Value="Bahnschrift, Segoe UI"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="FontSize" Value="34"/><Setter Property="Foreground" Value="{{accent}}"/></Style>
        <Style x:Key="Quiet" TargetType="TextBlock"><Setter Property="Foreground" Value="{{muted}}"/><Setter Property="FontSize" Value="13"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
        <Style TargetType="ToolTip"><Setter Property="Background" Value="{{panel}}"/><Setter Property="Foreground" Value="{{text}}"/><Setter Property="BorderBrush" Value="{{line}}"/></Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="{{button}}"/><Setter Property="Foreground" Value="{{text}}"/><Setter Property="BorderBrush" Value="{{line}}"/>
            <Setter Property="Padding" Value="18,10"/><Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
                <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{accent}}"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{text}}"/></Trigger>
                    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.45"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style x:Key="Main" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="{{accent}}"/><Setter Property="Foreground" Value="{{onAccent}}"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="FontSize" Value="16"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
                <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{{accent}}" BorderThickness="2" CornerRadius="8" Padding="{TemplateBinding Padding}">
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{{accentHi}}"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{text}}"/></Trigger>
                    <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.55"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style x:Key="Picture" TargetType="Button">
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
                <Border x:Name="B" BorderBrush="{{accent}}" BorderThickness="3" CornerRadius="10" Background="{{accent}}"><ContentPresenter/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{accentHi}}"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{text}}"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style x:Key="Link" TargetType="Button">
            <Setter Property="Foreground" Value="{{link}}"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="13"/><Setter Property="HorizontalAlignment" Value="Left"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
                <Border Background="Transparent" Padding="0,3,16,3"><TextBlock x:Name="L" Text="{Binding Content, RelativeSource={RelativeSource TemplatedParent}}" TextWrapping="Wrap"/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="L" Property="TextDecorations" Value="Underline"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="L" Property="TextDecorations" Value="Underline"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style x:Key="Credit" TargetType="Button">
            <Setter Property="Foreground" Value="{{text}}"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
                <Border x:Name="B" Background="{{glass}}" CornerRadius="5" Padding="10,5"><ContentPresenter/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{{panel}}"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="Background" Value="{{panel}}"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style TargetType="ProgressBar">
            <Setter Property="Height" Value="12"/><Setter Property="Maximum" Value="100"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ProgressBar">
                <Grid><Border x:Name="PART_Track" Background="{{button}}" CornerRadius="6"/><Border x:Name="PART_Indicator" Background="{{accent}}" CornerRadius="6" HorizontalAlignment="Left"/></Grid></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style TargetType="TextBox"><Setter Property="Background" Value="{{panel}}"/><Setter Property="Foreground" Value="{{text}}"/><Setter Property="CaretBrush" Value="{{text}}"/><Setter Property="BorderBrush" Value="{{line}}"/><Setter Property="Padding" Value="8,6"/><Setter Property="VerticalContentAlignment" Value="Center"/></Style>
        <Style TargetType="ScrollBar"><Setter Property="Width" Value="10"/><Setter Property="Background" Value="Transparent"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Track x:Name="PART_Track" IsDirectionReversed="True"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="{{line}}" CornerRadius="5"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter>
            <Style.Triggers><Trigger Property="Orientation" Value="Horizontal"><Setter Property="Width" Value="Auto"/><Setter Property="Height" Value="10"/>
                <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar"><Track x:Name="PART_Track" Orientation="Horizontal"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="{{line}}" CornerRadius="5"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></ControlTemplate></Setter.Value></Setter></Trigger></Style.Triggers></Style>
        <Style TargetType="CheckBox"><Setter Property="Foreground" Value="{{text}}"/><Setter Property="VerticalContentAlignment" Value="Center"/></Style>
        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="{{text}}"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBoxItem"><Border x:Name="B" Background="{{panel}}" Padding="10,6"><ContentPresenter/></Border>
                <ControlTemplate.Triggers><Trigger Property="IsHighlighted" Value="True"><Setter TargetName="B" Property="Background" Value="{{line}}"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Foreground" Value="{{text}}"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox"><Grid>
                <ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                    <ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><Border Background="{{panel}}" BorderBrush="{{line}}" BorderThickness="1"><Path HorizontalAlignment="Right" Margin="0,0,12,0" VerticalAlignment="Center" Fill="{{muted}}" Data="M 0 0 L 4 4 L 8 0 Z"/></Border></ControlTemplate></ToggleButton.Template></ToggleButton>
                <ContentPresenter Content="{TemplateBinding SelectionBoxItem}" Margin="11,7,28,7" VerticalAlignment="Center" IsHitTestVisible="False"/>
                <Popup x:Name="PART_Popup" IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False"><Border Background="{{panel}}" BorderBrush="{{line}}" BorderThickness="1" MinWidth="{TemplateBinding ActualWidth}"><ScrollViewer MaxHeight="260"><ItemsPresenter/></ScrollViewer></Border></Popup>
            </Grid></ControlTemplate></Setter.Value></Setter>
        </Style>
        <Style x:Key="Nav" TargetType="RadioButton">
            <Setter Property="Foreground" Value="{{text}}"/><Setter Property="FontSize" Value="16"/><Setter Property="Cursor" Value="Hand"/><Setter Property="GroupName" Value="nav"/><Setter Property="ClickMode" Value="Press"/>
            <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
                <Border x:Name="B" Background="Transparent" BorderBrush="Transparent" BorderThickness="4,0,0,0" Padding="20,8"><ContentPresenter/></Border>
                <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{{button}}"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="Background" Value="{{button}}"/></Trigger>
                    <Trigger Property="IsChecked" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{{accent}}"/><Setter TargetName="B" Property="Background" Value="{{button}}"/><Setter Property="FontWeight" Value="SemiBold"/></Trigger>
                </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
        </Style>
'@
