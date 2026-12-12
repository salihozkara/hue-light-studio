param(
    [Parameter(Mandatory)][ValidateSet('Get','Set','SetPrayer','SetImsak','SetSunrise','SetSunset','RefreshPrayer','Disable','Enable','Delete','Skip','UndoSkip')][string]$Operation,
    [ValidatePattern('^(morning|evening|[a-f0-9]{32})$')][string]$RoutineId = 'morning',
    [string]$Title,
    [switch]$CreateRoutine,
    [switch]$RequireExisting,
    [ValidatePattern('^(?:[01][0-9]|2[0-3]):[0-5][0-9]$')][string]$At,
    [string]$Executable,
    [string]$Place,
    [ValidateRange(1,127)][int]$Days,
    [string]$Close,
    [string]$District,
    [string]$Expected,
    [ValidateSet('adhan','imsak','sun','dhuhr','asr','maghrib','isha')][string]$Prayer = 'adhan',
    [ValidateRange(1,100)][int]$Brightness,
    [ValidateRange(1,255)][int]$Effect,
    [ValidateRange(0,60)][int]$FadeMinutes
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$name = 'Hue Go - Daily Wake'
$offName = 'Hue Go - Daily Off'
$refreshName = 'Hue Go - Morning Refresh'
$source = 'HueGo.WindowsPanel'
$scheduler = New-Object -ComObject 'Schedule.Service'
$scheduler.Connect()
$folder = $scheduler.GetFolder('\')
if ($RoutineId -eq 'evening') {
    $name = 'Hue Go - Sunset On'
    $offName = 'Hue Go - Evening Off'
    $refreshName = 'Hue Go - Sunset Refresh'
    $source = 'HueGo.Evening'
}
function Get-OwnedTask([string]$taskName) {
    try { $registered = $folder.GetTask($taskName) }
    catch { if ($_.Exception.HResult -eq -2147024894) { return }; throw }
    if ($registered.Definition.RegistrationInfo.Source -ne $source) {
        throw "A different task already uses the name '$taskName'."
    }
    return $registered
}
$mutex = [Threading.Mutex]::new($false, 'Local\HueGo.WindowsPanel.Alarm')
try { $locked = $mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked = $true }
if (!$locked) { throw 'Alarm scheduler busy.' }
try {
if ($RoutineId -notin 'morning','evening') {
    try { $folder = $scheduler.GetFolder('\Hue Go Routines') }
    catch {
        if (!$CreateRoutine -or $_.Exception.HResult -notin -2147024894,-2147024893) { throw }
        $folder = $folder.CreateFolder('Hue Go Routines')
    }
    $name = "$RoutineId-on"
    $offName = "$RoutineId-off"
    $refreshName = "$RoutineId-refresh"
}
$task = Get-OwnedTask $name
$offTask = Get-OwnedTask $offName
$refreshTask = Get-OwnedTask $refreshName
if ($CreateRoutine -and ($task -or $offTask -or $refreshTask)) { throw 'Routine already exists.' }
if ($RequireExisting -and !$task) { throw 'Routine not found.' }
$wasEnabled = !$task -or $task.Enabled
$label = if ($Title) { 'Hue Go: ' + $Title }
         elseif ($task) { $task.Definition.RegistrationInfo.Description }
         else { 'Turn on the paired Hue Go over Bluetooth every morning.' }
$wakeOptions = ''
if ($task -and $task.Definition.Actions.Item(1).Arguments -match '(?:^| )--wake( --(?:fade-minutes|brightness|effect) \d+)$') {
    $wakeOptions = $Matches[1]
}

$stored = if ($task -and ([string]$task.Definition.Data).StartsWith('{')) { $task.Definition.Data | ConvertFrom-Json }
$mode = if ($stored) { $stored.mode }
        elseif ($task -and $task.Definition.Data -in 'adhan','imsak','sun','dhuhr','asr','maghrib','isha','sunrise','sunset','fixed') { $task.Definition.Data }
        elseif ($RoutineId -eq 'evening') { 'sunset' } else { 'fixed' }
$oldMode = $mode
$savedPlace = if ($task) { $task.Definition.RegistrationInfo.Documentation }
$locationHint = $stored.hint
if (!$stored -and $RoutineId -eq 'evening' -and $task -and $task.Definition.RegistrationInfo.Description -match '\(([^()]+/[^()]+)\)$') { $locationHint = $Matches[1] }
if ($RoutineId -eq 'evening' -and $mode -eq 'sunset' -and !$savedPlace -and $task -and $Operation -in 'Enable','RefreshPrayer','Skip','UndoSkip') {
    $savedPlace = (Get-Content -Raw -LiteralPath (Join-Path $env:HUE_GO_DATA_DIR 'evening-location.txt')).Trim()
}
if ($Operation -eq 'RefreshPrayer' -and ($mode -eq 'fixed' -or !$task.Enabled)) { $Operation = 'Get' }
if ($Operation -in 'Set','SetPrayer','SetImsak','SetSunrise','SetSunset','RefreshPrayer','Enable','Skip','UndoSkip') {
    if (!(Test-Path -LiteralPath $Executable -PathType Leaf)) { throw 'Missing desktop executable.' }
    if ($Operation -eq 'Set') { $mode = 'fixed' }
    if ($Operation -eq 'SetPrayer') { $mode = $Prayer }
    if ($Operation -eq 'SetImsak') { $mode = 'imsak' }
    if ($Operation -eq 'SetSunrise') { $mode = 'sunrise' }
    if ($Operation -eq 'SetSunset') { $mode = 'sunset' }
    $reuse = $Operation -in 'RefreshPrayer','Enable','Skip','UndoSkip'
    $savedPlace = if ($mode -eq 'fixed') { '' } elseif ($reuse) { $savedPlace } else { $Place }
    if ($mode -ne 'sunset' -or $District) { $locationHint = $null }
    if ($mode -eq 'fixed' -and $reuse) { $At = ([datetime]$task.Definition.Triggers.Item(1).StartBoundary).ToString('HH:mm') }
    if (!$PSBoundParameters.ContainsKey('Days')) { $Days = if ($stored) { $stored.days } else { 127 } }
    $oldClose = if ($stored) { $stored.close } elseif ($oldMode -eq 'sunset') { 'at:23:00' } else { 'after:60' }
    if (!$Close) { $Close = if ($task) { $oldClose } elseif ($mode -eq 'sunset') { 'at:23:00' } else { 'after:60' } }
    if (!$District -and $stored -and ($reuse -or ($savedPlace -and $savedPlace -eq $task.Definition.RegistrationInfo.Documentation))) { $District = $stored.district }
    $now = [datetime]::Now
    $skip = $null
    if ($stored.skip -is [string] -and $stored.skip -and ([datetime]$stored.skip).Date -ge $now.Date) { $skip = ([datetime]$stored.skip).ToString('yyyy-MM-ddTHH:mm') }
    if ($skip -and !$reuse) {
        $sameTime = ($mode -eq $oldMode) -and ($savedPlace -eq [string]$task.Definition.RegistrationInfo.Documentation)
        if ($mode -eq 'fixed') { $sameTime = $sameTime -and $At -eq ([datetime]$skip).ToString('HH:mm') }
        if (!$sameTime -or !($Days -band (1 -shl [int]([datetime]$skip).DayOfWeek))) { $skip = $null }
    }
    if ($Operation -eq 'Skip') {
        if (!$task.Enabled -or !$Expected -or $task.NextRunTime -le $now -or $task.NextRunTime.ToString('yyyy-MM-ddTHH:mm') -ne $Expected -or ($skip -and ([datetime]$skip) -gt $now)) { throw 'Routine occurrence changed.' }
        $skip = $Expected
    } elseif ($Operation -eq 'UndoSkip') {
        if (!$skip -or $skip -ne $Expected -or ([datetime]$skip) -le $now) { throw 'Routine occurrence changed.' }
        $skip = $null
    }
    $config = [ordered]@{ mode=$mode; days=$Days; close=$Close; skip=$skip; district=$District; hint=$locationHint }
    $inputPlan = @{mode=$mode; days=$Days; close=$Close; skip=$skip; at=$At; place=$savedPlace}
    if ($task -and $task.Enabled -and $offTask -and $offTask.Enabled -and $offTask.NextRunTime -gt $now -and $offTask.NextRunTime -lt $task.NextRunTime) {
        $pending = $offTask.NextRunTime
        if ($Close -eq $oldClose) { $inputPlan.pending = $pending.ToString('s') }
        elseif ($oldClose -like 'after:*') { $inputPlan.activeStart = $pending.AddMinutes(-[int]$oldClose.Substring(6)).ToString('s') }
        elseif ($task.LastRunTime -ge $now.AddDays(-1)) { $inputPlan.activeStart = $task.LastRunTime.ToString('s') }
    }
    # Skipping an opening can expose yesterday's close that shared its clock time.
    if ($Operation -eq 'Skip' -and $Close -eq ('at:' + $Expected.Substring(11))) {
        $previousClose = ([datetime]$Expected).AddDays(-1)
        if ($task.LastRunTime.Date -eq $previousClose.Date -and $task.LastRunTime -ge $previousClose) {
            $inputPlan.pending = $Expected
        }
    }
    if ($Operation -in 'Skip','UndoSkip' -and $mode -ne 'fixed') {
        $known = @(foreach ($t in $task.Definition.Triggers) {
            if ($t.Type -eq 1) { ([datetime]$t.StartBoundary).ToString('s') }
        })
        if ($Operation -eq 'UndoSkip') { $known += ([datetime]$Expected).ToString('s') }
        $inputPlan.known = $known
    }
    # Windows PowerShell can return early when a GUI-subsystem executable is piped.
    $start = [Diagnostics.ProcessStartInfo]::new($Executable, '--plan')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::Start($start)
    try {
        $output = $process.StandardOutput.ReadToEndAsync()
        $errors = $process.StandardError.ReadToEndAsync()
        $json = [Text.Encoding]::UTF8.GetBytes(($inputPlan | ConvertTo-Json -Compress))
        $process.StandardInput.BaseStream.Write($json, 0, $json.Length)
        $process.StandardInput.Close()
        if (!$process.WaitForExit(30000)) { $process.Kill(); throw 'Calendar request timed out.' }
        if ($process.ExitCode -ne 0) { throw $errors.Result.Trim() }
        $plan = $output.Result | ConvertFrom-Json
    } finally { $process.Dispose() }
    $definition = $scheduler.NewTask(0)
    $definition.Data = $config | ConvertTo-Json -Compress
    $definition.RegistrationInfo.Documentation = [string]$savedPlace
    $definition.RegistrationInfo.Source = $source
    $definition.RegistrationInfo.Description = $label
    $definition.Principal.UserId = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $definition.Principal.LogonType = 3 # Interactive token, including a locked session.
    $definition.Principal.RunLevel = 0
    $settings = $definition.Settings
    $settings.Enabled = !$RequireExisting -or $wasEnabled -or $Operation -eq 'Enable'
    $routineEnabled = $settings.Enabled
    $settings.AllowDemandStart = $true
    $settings.WakeToRun = $true
    $settings.StartWhenAvailable = $false
    $settings.DisallowStartIfOnBatteries = $false
    $settings.StopIfGoingOnBatteries = $false
    $settings.RunOnlyIfNetworkAvailable = $false
    $settings.RunOnlyIfIdle = $false
    $settings.MultipleInstances = 2 # Ignore a new start while already running.
    $settings.ExecutionTimeLimit = 'PT5M'
    function Set-Triggers($entries) {
        $definition.Triggers.Clear()
        foreach ($entry in $entries) {
            if ($entry.days) {
                $trigger = $definition.Triggers.Create(3)
                $trigger.DaysOfWeek = $entry.days
                $trigger.WeeksInterval = 1
            } else { $trigger = $definition.Triggers.Create(1) }
            $trigger.StartBoundary = ([datetime]$entry.at).ToString('s')
            $trigger.Enabled = $true
        }
    }
    Set-Triggers $plan.wake
    $action = $definition.Actions.Create(0)
    $action.Path = $Executable
    if ($PSBoundParameters.ContainsKey('Brightness')) { $wakeOptions = " --brightness $Brightness" }
    elseif ($PSBoundParameters.ContainsKey('Effect')) { $wakeOptions = " --effect $Effect" }
    elseif ($PSBoundParameters.ContainsKey('FadeMinutes')) {
        $wakeOptions = if ($FadeMinutes) { " --fade-minutes $FadeMinutes" } else { '' }
    }
    $action.Arguments = "--routine-id $RoutineId --wake" + $wakeOptions
    $action.WorkingDirectory = Split-Path -Parent $Executable
    $wakeXml = $definition.XmlText
    $userId = $definition.Principal.UserId
    $action.Arguments = "--routine-id $RoutineId --off $Close"
    Set-Triggers $plan.off
    $settings.Enabled = $routineEnabled -and $plan.off.Count -gt 0
    $definition.RegistrationInfo.Description = 'Turn off the paired Hue Go.'
    $offXml = $definition.XmlText
    $changes = [ordered]@{}
    if ($offTask -or $plan.off.Count) { $changes[$offName] = $offXml }
    $changes[$name] = $wakeXml
    if ($mode -ne 'fixed' -or $refreshTask) {
        $definition.Triggers.Clear()
        $daily = $definition.Triggers.Create(2)
        $daily.DaysInterval = 1
        $daily.StartBoundary = [datetime]::Today.AddHours(12).ToString('yyyy-MM-ddTHH:mm:ss')
        $daily.Enabled = $true
        $settings.WakeToRun = $false
        $settings.StartWhenAvailable = $true
        $settings.Enabled = $routineEnabled -and $mode -ne 'fixed'
        $action.Arguments = '--refresh'
        if ($RoutineId -ne 'morning') { $action.Arguments += " --routine-id $RoutineId" }
        $definition.RegistrationInfo.Description = 'Update upcoming morning times.'
        $changes[$refreshName] = $definition.XmlText
    }
    $undo = [ordered]@{}
    if ($Operation -in 'Skip','UndoSkip' -and ([datetime]$Expected) -le [datetime]::Now) { throw 'Routine occurrence changed.' }
    try {
        foreach ($key in $changes.Keys) {
            $xml = $changes[$key]
            $old = Get-OwnedTask $key
            $oldXml = if ($old) { $old.Xml }
            $registered = $folder.RegisterTask($key, $xml, 6, $userId, $null, 3)
            $undo[$key] = $oldXml
            if ($key -eq $name) { $task = $registered }
            if ($key -eq $offName) { $offTask = $registered }
        }
    } catch {
        foreach ($key in $undo.Keys) {
            if ($undo[$key]) { $null = $folder.RegisterTask($key, $undo[$key], 6, $userId, $null, 3) }
            else { $folder.DeleteTask($key, 0) }
        }
        throw
    }
} elseif ($Operation -eq 'Delete') {
    $undo = @{}
    try {
        foreach ($entry in @($refreshTask, $offTask, $task)) {
            if (!$entry) { continue }
            $xml = $entry.Xml
            $userId = $entry.Definition.Principal.UserId
            $folder.DeleteTask($entry.Name, 0)
            $undo[$entry.Name] = $xml
        }
    } catch {
        foreach ($key in $undo.Keys) { $null = $folder.RegisterTask($key, $undo[$key], 6, $userId, $null, 3) }
        throw
    }
    $task = $null
} elseif ($Operation -eq 'Disable') {
    $disabled = @()
    try {
        foreach ($entry in @($refreshTask, $offTask, $task)) {
            if ($entry -and $entry.Enabled) { $entry.Enabled = $false; $disabled += $entry }
        }
    } catch {
        foreach ($entry in $disabled) { $entry.Enabled = $true }
        throw
    }
}

if (!$task) {
    [pscustomobject]@{ enabled = $false; time = $null; next = $null; fadeMinutes = 0 } | ConvertTo-Json -Compress
} else {
    $next = if ($task.Enabled) { $task.NextRunTime.ToString('dd.MM.yyyy HH:mm') }
    [pscustomobject]@{
        enabled = $task.Enabled
        mode = $mode
        place = $savedPlace
        time = if ($task.Enabled -and $mode -ne 'fixed') { $task.NextRunTime.ToString('HH:mm') }
               else { ([datetime]$task.Definition.Triggers.Item(1).StartBoundary).ToString('HH:mm') }
        next = $next
        fadeMinutes = if ($wakeOptions -match '^ --fade-minutes (\d+)$') { [int]$Matches[1] } else { 0 }
        offTime = if ($offTask -and $offTask.Enabled) {
            $offTask.NextRunTime.ToString('HH:mm')
        }
    } | ConvertTo-Json -Compress
}
} finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
