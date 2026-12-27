Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
Add-Type -Namespace N -Name U -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);
'@

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="PC Inspector" Width="1280" Height="820" MinWidth="850" MinHeight="620"
        WindowStartupLocation="CenterScreen" Background="#0B1020" FontFamily="Segoe UI" UseLayoutRounding="True">
  <Window.Resources>
    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#A7B4CC"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,0,7"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="B" Background="Transparent" CornerRadius="10" Padding="15,13">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="B" Property="Background" Value="#222A3A"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="B" Property="Background" Value="#2457A6"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="228"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Background="#111A2D" Padding="18">
      <StackPanel>
        <Border Background="#172642" CornerRadius="14" Padding="14" Margin="0,4,0,28">
          <StackPanel>
            <TextBlock Text="PC" Foreground="#65A6FF" FontSize="13" FontWeight="Bold"/>
            <TextBlock Text="INSPECTOR" Foreground="White" FontSize="20" FontWeight="Bold"/>
            <TextBlock Text="SYSTEM MONITOR" Foreground="#8194B5" FontSize="10" Margin="0,5,0,0"/>
          </StackPanel>
        </Border>
        <RadioButton x:Name="cpu" Style="{StaticResource Nav}" Content="Процессор" IsChecked="True"/>
        <RadioButton x:Name="gpu" Style="{StaticResource Nav}" Content="Видеокарта"/>
        <RadioButton x:Name="ram" Style="{StaticResource Nav}" Content="Память"/>
        <RadioButton x:Name="disk" Style="{StaticResource Nav}" Content="Диски"/>
      </StackPanel>
    </Border>
    <Grid Grid.Column="1" Margin="22,18,22,18">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/>
      </Grid.RowDefinitions>
      <Border Grid.Row="0" Background="#111A2D" CornerRadius="16" Padding="20" Margin="0,0,0,16" BorderBrush="#202E49" BorderThickness="1">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <StackPanel>
            <TextBlock x:Name="pageTitle" Text="Процессор" Foreground="White" FontSize="25" FontWeight="Bold"/>
            <TextBlock Text="Подробная информация о комплектующих и мониторинг в реальном времени" Foreground="#8494B0" FontSize="12" Margin="0,6,0,0"/>
          </StackPanel>
          <StackPanel Grid.Column="1" HorizontalAlignment="Right" VerticalAlignment="Center">
            <Button x:Name="benchmarkBtn" Content="▶  Запустить бенчмарк" Padding="18,11" Foreground="White" Background="#2864C7" BorderThickness="0" FontWeight="SemiBold" Cursor="Hand"/>
            <TextBlock x:Name="benchmarkStatus" Text="Тестирование производительности" Foreground="#8494B0" FontSize="10" HorizontalAlignment="Right" Margin="0,7,0,0"/>
          </StackPanel>
        </Grid>
      </Border>
      <ScrollViewer x:Name="scroll" Grid.Row="1" VerticalScrollBarVisibility="Auto">
        <Grid>
          <WrapPanel x:Name="p_cpu"/>
          <WrapPanel x:Name="p_gpu" Visibility="Collapsed"/>
          <WrapPanel x:Name="p_ram" Visibility="Collapsed"/>
          <WrapPanel x:Name="p_disk" Visibility="Collapsed"/>
        </Grid>
      </ScrollViewer>
    </Grid>
  </Grid>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$sync = [hashtable]::Synchronized(@{ Queue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'; Tab = 'cpu' })

foreach ($name in 'cpu','gpu','ram','disk') {
    $win.FindName($name).Add_Checked({
        foreach ($n in 'cpu','gpu','ram','disk') {
            $win.FindName("p_$n").Visibility = if ($n -eq $this.Name) { 'Visible' } else { 'Collapsed' }
        }
        $win.FindName('scroll').ScrollToTop()
        $titles = @{ cpu = 'Процессор'; gpu = 'Видеокарта'; ram = 'Оперативная память'; disk = 'Накопители' }
        $win.FindName('pageTitle').Text = $titles[$this.Name]
        $sync.Tab = $this.Name
    })
}

$cards = @{}
function New-Text($text, $color, $size) {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $text; $t.Foreground = $color; $t.FontSize = $size; $t.TextWrapping = 'Wrap'
    $t
}
function Set-Card($m) {
    $key = "$($m.Tab)|$($m.Title)"
    if ($m.Tab -eq 'benchmark') {
        $m.Tab = $sync.Tab
        $key = "$($m.Tab)|$($m.Title)"
        $c = $cards[$key]
        if ($c) {
            foreach ($old in @($c.Rows.Keys)) { $c.Rows[$old].Text = '' }
        }
    }
    if ($m.Tab -eq 'benchmark_done') {
        $win.Dispatcher.Invoke([action]{
            $win.FindName('benchmarkBtn').IsEnabled = $true
            $win.FindName('benchmarkBtn').Content = '▶  Запустить бенчмарк'
            $win.FindName('benchmarkStatus').Text = 'Тест завершён · результаты добавлены на текущую вкладку'
        })
        return
    }
    $c = $cards[$key]
    if (-not $c) {
        $box = New-Object Windows.Controls.Border
        $box.Width = 455; $box.Margin = '0,0,14,14'; $box.Padding = '22'; $box.CornerRadius = 15
        $box.Background = '#111A2D'; $box.BorderBrush = '#24334F'; $box.BorderThickness = 1
        $box.VerticalAlignment = 'Top'
        $stack = New-Object Windows.Controls.StackPanel
        $head = New-Text $m.Title '#FFFFFF' 16
        $head.FontWeight = 'SemiBold'; $head.Margin = '0,0,0,12'
        [void]$stack.Children.Add($head)
        $bar = $null
        if ($null -ne $m.Percent) {
            $bar = New-Object Windows.Controls.ProgressBar
            $bar.Height = 8; $bar.Margin = '0,0,0,12'; $bar.BorderThickness = 0
            $bar.Foreground = '#55A0FF'; $bar.Background = '#263652'
            [void]$stack.Children.Add($bar)
        }
        $box.Child = $stack
        [void]$win.FindName("p_$($m.Tab)").Children.Add($box)
        $c = @{ Stack = $stack; Rows = @{}; Bar = $bar }
        $cards[$key] = $c
    }
    if ($c.Bar) { $c.Bar.Value = [double]$m.Percent }
    foreach ($k in $m.Data.Keys) {
        $v = "$($m.Data[$k])"
        if (-not $v) { $v = '—' }
        if (-not $c.Rows[$k]) {
            $row = New-Object Windows.Controls.DockPanel
            $row.Margin = '0,4,0,4'
            $label = New-Text $k '#91A3C1' 12
            $label.Width = 150; $label.Margin = '0,0,8,0'
            $c.Rows[$k] = New-Text '' '#E8EFFB' 13
            [void]$row.Children.Add($label)
            [void]$row.Children.Add($c.Rows[$k])
            [void]$c.Stack.Children.Add($row)
        }
        $c.Rows[$k].Text = $v
        $c.Rows[$k].Foreground = switch -Wildcard ($v) { '✔*' {'#4ADE80'} '⚠*' {'#FBBF24'} '✖*' {'#F87171'} default {'#E7EAF2'} }
    }
}

# Сбор данных идёт в отдельном потоке, поэтому окно не подвисает
$worker = {
    param($sync)
    function Send($tab, $title, $data, $pct) { $sync.Queue.Enqueue(@{ Tab = $tab; Title = $title; Data = $data; Percent = $pct }) }
    function Fail($tab, $err) { Send $tab 'Не удалось прочитать' @{ 'Ошибка' = $err.Exception.Message } }
    function GB($b) { '{0:N1} ГБ' -f ($b / 1GB) }

    function Live($tab) {
        switch ($tab) {
            'cpu' {
                $p = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'"
                Send cpu 'Сейчас' ([ordered]@{
                    'Частота' = "$([int]($cpu.MaxClockSpeed * $p.PercentProcessorPerformance / 100)) МГц"
                    'Загрузка' = "$($p.PercentProcessorTime) %"
                }) $p.PercentProcessorTime
            }
            'ram' {
                $os = Get-CimInstance Win32_OperatingSystem
                $all = $os.TotalVisibleMemorySize * 1KB; $free = $os.FreePhysicalMemory * 1KB
                Send ram 'Сейчас' ([ordered]@{ 'Доступно системе' = GB $all; 'Занято' = GB ($all - $free); 'Свободно' = GB $free }) (100 * ($all - $free) / $all)
            }
            'gpu' {
                if ($smi) {
                    $q = 'temperature.gpu,utilization.gpu,clocks.gr,clocks.mem,clocks.max.gr,clocks.max.mem,memory.used,memory.total,fan.speed,power.draw,vbios_version,pcie.link.gen.current,pcie.link.width.current,name'
                    $n = 0
                    foreach ($line in & $smi "--query-gpu=$q" '--format=csv,noheader,nounits') {
                        $v = ($line -replace '\[[^\]]*\]', '—') -split ',\s*'
                        $n++
                        Send gpu "Датчики NVIDIA $n" ([ordered]@{
                            'Видеокарта' = $v[13]
                            'Температура' = "$($v[0]) °C"
                            'Загрузка' = "$($v[1]) %"
                            'Частота ядра' = "$($v[2]) МГц (макс. $($v[4]))"
                            'Частота памяти' = "$($v[3]) МГц (макс. $($v[5]))"
                            'Занято памяти' = "$($v[6]) из $($v[7]) МБ"
                            'Вентилятор' = "$($v[8]) %"
                            'Потребление' = "$($v[9]) Вт"
                            'VBIOS' = $v[10]
                            'PCIe сейчас' = "Gen $($v[11]) x$($v[12])"
                        }) ($v[1] -as [double])
                    }
                } else {
                    $u = (Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -Filter "Name LIKE '%engtype_3D'" |
                        Measure-Object UtilizationPercentage -Sum).Sum
                    $u = [Math]::Min(100, [double]$u)
                    Send gpu 'Сейчас' @{ 'Загрузка 3D' = "$u %" } $u
                }
            }
        }
    }

    $cpu = @(Get-CimInstance Win32_Processor)[0]
    $smi = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source

    try {
        Live cpu
        Add-Type -Namespace N -Name K -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);'
        $isa = [ordered]@{ 'MMX' = 3; 'SSE' = 6; 'SSE2' = 10; 'SSE3' = 13; 'SSSE3' = 36; 'SSE4.1' = 37; 'SSE4.2' = 38; 'AVX' = 39; 'AVX2' = 40; 'AVX-512' = 41 }
        $found = $isa.Keys | Where-Object { [N.K]::IsProcessorFeaturePresent($isa[$_]) }
        Send cpu 'Процессор' ([ordered]@{
            'Название' = "$($cpu.Name)".Trim()
            'Производитель' = $cpu.Manufacturer
            'Сокет' = $cpu.SocketDesignation
            'Семейство, модель' = $cpu.Caption
            'ID процессора' = $cpu.ProcessorId
            'Ядра / потоки' = "$($cpu.NumberOfCores) / $($cpu.NumberOfLogicalProcessors)"
            'Базовая частота' = "$($cpu.MaxClockSpeed) МГц"
             'Шина' = if ($cpu.ExtClock) { "$($cpu.ExtClock) МГц" } else { '—' }
            'Макс. частота по BIOS' = if ($cpu.MaxClockSpeed) { "$($cpu.MaxClockSpeed) МГц" } else { '—' }
            'Виртуализация' = if ($cpu.VirtualizationFirmwareEnabled) { 'Включена в BIOS/UEFI' } else { 'Не подтверждена системой' }
            'Разрядность ОС/CPU' = "$($cpu.AddressWidth) бит"
            'Инструкции'  = $found -join ', '
        })
        $cache = @(Get-CimInstance Win32_CacheMemory)
        $l1 = ($cache | Where-Object Level -eq 3 | Measure-Object InstalledSize -Sum).Sum
        $l2 = ($cache | Where-Object Level -eq 4 | Measure-Object InstalledSize -Sum).Sum
        $l3 = ($cache | Where-Object Level -eq 5 | Measure-Object InstalledSize -Sum).Sum
        Send cpu 'Кэш процессора' ([ordered]@{
            'L1 (данные CIM)' = if ($l1) { "$l1 КБ" } else { 'Нет данных от BIOS/Windows' }
            'L2 (данные CIM)' = if ($l2) { "$l2 КБ" } elseif ($cpu.L2CacheSize) { "$($cpu.L2CacheSize) КБ" } else { '—' }
            'L3 (данные CIM)' = if ($l3) { "$l3 КБ" } elseif ($cpu.L3CacheSize) { "$($cpu.L3CacheSize) КБ" } else { '—' }
        })
    } catch { Fail cpu $_ }

    try {
        Live ram
        $mods = @(Get-CimInstance Win32_PhysicalMemory)
        $slots = (Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum
        $types = @{ 18 = 'DDR'; 19 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 29 = 'LPDDR3'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
        Send ram 'Всего' ([ordered]@{
            'Установлено' = GB ($mods | Measure-Object Capacity -Sum).Sum
            'Тип' = $types[[int]$mods[0].SMBIOSMemoryType]
            'Модулей / слотов' = "$($mods.Count) / $slots"
        })
        $i = 0
        foreach ($r in $mods) {
            $i++
            Send ram "Модуль $i ($($r.DeviceLocator))" ([ordered]@{
                'Производитель' = $r.Manufacturer
                'Модель' = "$($r.PartNumber)".Trim()
                'Объём' = GB $r.Capacity
                 'Банк' = $r.BankLabel
                'Форм-фактор' = $r.FormFactor
                'Расположение' = $r.DeviceLocator
                'Паспортная частота'  = "$($r.Speed) МТ/с"
                'Текущая частота' = "$($r.ConfiguredClockSpeed) МТ/с (в CPU-Z: $($r.ConfiguredClockSpeed / 2) МГц)"
                'Напряжение' = $(if ($r.ConfiguredVoltage) { "$($r.ConfiguredVoltage / 1000) В" })
                'Разрядность' = "$($r.DataWidth) бит"
                'Серийный номер' = $r.SerialNumber
            })
        }
    } catch { Fail ram $_ }

    try {
        Live gpu
        $reg = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue
        $i = 0
        foreach ($g in Get-CimInstance Win32_VideoController) {
            $i++
            $mem = ($reg | Where-Object DriverDesc -eq $g.Name | Select-Object -First 1).'HardwareInformation.qwMemorySize'
            if (-not $mem) { $mem = $g.AdapterRAM }
            Send gpu "Адаптер $i" ([ordered]@{
                'Название' = $g.Name
                'Производитель' = $g.AdapterCompatibility
                'Графический чип' = $g.VideoProcessor
                'Видеопамять' = GB $mem
                'Версия драйвера' = $g.DriverVersion
                'Дата драйвера' = $(if ($g.DriverDate) { $g.DriverDate.ToString('dd.MM.yyyy') })
                'Экран' = "$($g.CurrentHorizontalResolution) × $($g.CurrentVerticalResolution), $($g.CurrentRefreshRate) Гц"
                'Глубина цвета' = "$($g.CurrentBitsPerPixel) бит"
                'ID устройства' = $g.PNPDeviceID
            })
        }
    } catch { Fail gpu $_ }

    try {
        $smart = @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_ATAPISmartData -ErrorAction SilentlyContinue)
        $drives = @(Get-CimInstance Win32_DiskDrive)
        $names = @{ 5 = 'Переназначенные секторы'; 9 = 'Часы работы'; 12 = 'Включений'; 197 = 'Нестабильные секторы'; 198 = 'Неисправимые секторы' }
        foreach ($d in Get-PhysicalDisk | Sort-Object { [int]$_.DeviceId }) {
            $rc = $d | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
            $health = switch ("$($d.HealthStatus)") { 'Healthy' {'✔ Хорошее'} 'Warning' {'⚠ Тревога'} 'Unhealthy' {'✖ Плохое'} default {'Неизвестно'} }
            $data = [ordered]@{
                'Состояние' = $health
                 'Тип' = "$($d.MediaType), $($d.BusType)"
                'Модель' = $d.FriendlyName
                'Номер устройства' = $d.DeviceId
                'Состояние доступа' = "$($d.OperationalStatus -join ', ')"
                'Объём'  = GB $d.Size
                'Прошивка' = $d.FirmwareVersion
                'Серийный номер' = "$($d.SerialNumber)".Trim()
                'Температура' = $(if ($rc.Temperature) { "$($rc.Temperature) °C" })
            }
            if ("$($d.MediaType)" -eq 'SSD' -and $null -ne $rc.Wear) { $data['Остаток ресурса'] = "$(100 - $rc.Wear) %" }
            if ($rc.PowerOnHours) { $data['Часы работы'] = $rc.PowerOnHours }
            $pnp = ($drives | Where-Object Index -eq $d.DeviceId).PNPDeviceID
            $s = $smart | Where-Object { $pnp -and $_.InstanceName -like "$pnp*" } | Select-Object -First 1
            if ($s) {
                $b = [byte[]]$s.VendorSpecific
                for ($o = 2; $o -lt 362; $o += 12) {
                    $id = [int]$b[$o]
                    if ($names[$id]) {
                        $raw = [BitConverter]::ToUInt32($b, $o + 5)
                        $data[$names[$id]] = $raw
                        if ($id -in 5, 197, 198 -and $raw -gt 0 -and $data['Состояние'] -notlike '✖*') { $data['Состояние'] = '⚠ Тревога' }
                    }
                }
            }
            Send disk "$($d.DeviceId): $($d.FriendlyName)" $data
        }
        foreach ($v in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') {
            if ($v.Size) {
                Send disk "Том $($v.DeviceID) $($v.VolumeName)" ([ordered]@{ 'Файловая система' = $v.FileSystem; 'Всего' = GB $v.Size; 'Свободно' = GB $v.FreeSpace }) (100 * ($v.Size - $v.FreeSpace) / $v.Size)
            }
        }
    } catch { Fail disk $_ }

    # Обновляются только данные открытой вкладки
    while ($true) {
        try { Live $sync.Tab } catch {}
        Start-Sleep -Milliseconds 1500
    }
}

$ps = [powershell]::Create().AddScript($worker.ToString()).AddArgument($sync)
[void]$ps.BeginInvoke()

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(200)
$timer.Add_Tick({ $m = $null; while ($sync.Queue.TryDequeue([ref]$m)) { try { Set-Card $m } catch { if (-not $sync.Warned) { $sync.Warned = $true; [void][Windows.MessageBox]::Show("$_") } } } })
$timer.Start()


# Встроенный экспресс-бенчмарк. Тестовый файл создаётся во временной папке и удаляется.
$win.FindName('benchmarkBtn').Add_Click({
    $btn = $win.FindName('benchmarkBtn')
    $status = $win.FindName('benchmarkStatus')
    $btn.IsEnabled = $false
    $btn.Content = '⏳  Выполняется тест...'
    $status.Text = 'Не закрывайте приложение во время тестирования'
    $bench = {
        param($sync)
        $result = [ordered]@{}
        try {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $loops = 0
            $until = [DateTime]::UtcNow.AddSeconds(3)
            while ([DateTime]::UtcNow -lt $until) {
                for ($i = 1; $i -le 25000; $i++) { $null = [Math]::Sqrt(($i * 1.00013) + 17) }
                $loops += 25000
            }
            $sw.Stop()
            $result['CPU — вычисления'] = ('{0:N0} операций/с' -f ($loops / $sw.Elapsed.TotalSeconds))

            $count = 8MB
            $buffer = New-Object byte[] $count
            $rng = [Random]::new(42)
            $sw.Restart()
            for ($i = 0; $i -lt 6; $i++) { $rng.NextBytes($buffer); $null = $buffer[($i * 997) % $count] }
            $sw.Stop()
            $result['ОЗУ — генерация/доступ'] = ('{0:N0} МБ/с (оценка)' -f ((48 / [Math]::Max($sw.Elapsed.TotalSeconds, 0.001))))

            $temp = Join-Path $env:TEMP ("PCInspector_Bench_{0}.tmp" -f [Guid]::NewGuid().ToString('N'))
            try {
                $block = New-Object byte[] (4MB)
                $rng.NextBytes($block)
                $fs = [IO.File]::Open($temp, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
                $sw.Restart()
                for ($i = 0; $i -lt 16; $i++) { $fs.Write($block, 0, $block.Length) }
                $fs.Flush($true); $fs.Dispose()
                $sw.Stop()
                $write = 64 / [Math]::Max($sw.Elapsed.TotalSeconds, 0.001)

                $fs = [IO.File]::OpenRead($temp)
                $readBuffer = New-Object byte[] (1MB)
                $sw.Restart()
                while ($fs.Read($readBuffer, 0, $readBuffer.Length) -gt 0) {}
                $fs.Dispose()
                $sw.Stop()
                $read = 64 / [Math]::Max($sw.Elapsed.TotalSeconds, 0.001)
                $result['Диск — последовательная запись'] = ('{0:N0} МБ/с' -f $write)
                $result['Диск — последовательное чтение'] = ('{0:N0} МБ/с' -f $read)
            } finally {
                if (Test-Path $temp) { Remove-Item $temp -Force -ErrorAction SilentlyContinue }
            }
            $result['GPU — 3D-тест'] = 'Не запускался: универсальный GPU-тест требует отдельного графического движка'
            $result['Примечание'] = 'Экспресс-тест, результаты зависят от фоновой нагрузки, энергоплана и охлаждения.'
        } catch {
            $result['Ошибка бенчмарка'] = $_.Exception.Message
        }
        $sync.Queue.Enqueue(@{ Tab = 'benchmark'; Title = 'Результаты бенчмарка'; Data = $result; Percent = $null })
        $sync.Queue.Enqueue(@{ Tab = 'benchmark_done'; Title = ''; Data = @{}; Percent = $null })
    }
    $bp = [powershell]::Create().AddScript($bench.ToString()).AddArgument($sync)
    [void]$bp.BeginInvoke()
    $script:benchPowerShell = $bp
})

$win.Add_SourceInitialized({
    $dark = 1
    [void][N.U]::DwmSetWindowAttribute((New-Object Windows.Interop.WindowInteropHelper $win).Handle, 20, [ref]$dark, 4)
})
[void][N.U]::ShowWindow([N.U]::GetConsoleWindow(), 0)
[void]$win.ShowDialog()
$timer.Stop()
$ps.Stop()
$ps.Dispose()
