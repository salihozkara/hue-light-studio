param([Parameter(Mandatory)][string]$Executable)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$s = New-Object -ComObject Schedule.Service
$s.Connect()
$root = $s.GetFolder('\')
function Find-Task($folder,$name){
    try { return $folder.GetTask($name) }
    catch { if ($_.Exception.HResult -eq -2147024894) { return }; throw }
}
function Get-TargetStatus($task,$source){
    if (!$task) { return 'missing' }
    if ($task.Definition.RegistrationInfo.Source -ne $source -or $task.Definition.Actions.Count -ne 1) {return 'unknown'}
    $target = [Environment]::ExpandEnvironmentVariables([string]$task.Definition.Actions.Item(1).Path).Trim('"')
    if ($target -notmatch '^[a-zA-Z]:[\\/]') {return 'unknown'}
    if (!(Test-Path -LiteralPath $target -PathType Leaf)) {return 'missing'}
    if ($target -ne $Executable) {return 'other'}
    return 'current'
}
function Get-Starts($task){
    if (!$task.Enabled) { return }
    $now = [datetime]::Now
    $limit = $now.AddDays(7)
    foreach ($trigger in $task.Definition.Triggers) {
        if (!$trigger.Enabled) {continue}
        $at = [datetime]$trigger.StartBoundary
        if ($trigger.Type -eq 1 -and $at -gt $now -and $at -le $limit) { $at.ToString('s') }
        if ($trigger.Type -eq 3 -and $trigger.WeeksInterval -eq 1) {
            for ($i=0; $i -le 7; $i++){
                $date=$now.Date.AddDays($i).Add($at.TimeOfDay)
                if ($date -ge $at -and $date -gt $now -and $date -le $limit -and ($trigger.DaysOfWeek -band (1 -shl [int]$date.DayOfWeek))) { $date.ToString('s') }
            }
        }
    }
}
function Read-Routine($task,$id,$name,$source){
    if (!$task -or $task.Definition.RegistrationInfo.Source -ne $source){return}
    $definition=$task.Definition
    $info=$definition.RegistrationInfo
    if($info.Description -like 'Hue Go: *'){$name=$info.Description.Substring(8)}
    $mode=[string]$definition.Data
    $conf=$null
    if($mode.StartsWith('{')){$conf=$mode | ConvertFrom-Json;$mode=$conf.mode}
    if(!$mode){$mode=if($id -eq 'evening'){'sunset'}else{'fixed'}}
    $place=[string]$info.Documentation
    if(!$place -and $id -eq 'evening' -and $mode -eq 'sunset'){
        $path=Join-Path $env:HUE_GO_DATA_DIR 'evening-location.txt'
        if(Test-Path -LiteralPath $path){$place=(Get-Content -Raw -LiteralPath $path).Trim()}
    }
    $hint=$conf.hint
    if(!$hint -and $info.Description -match '\(([^()]+/[^()]+)\)$'){$hint=$Matches[1]}
    $light='last';$value=0
    if($definition.Actions.Item(1).Arguments -match '(?:^| )--wake --(brightness|effect|fade-minutes) ([0-9]+)$'){$light=$Matches[1];$value=[int]$Matches[2]}
    $next=$null
    if($task.Enabled -and $task.NextRunTime.Year -gt 2000){$next=$task.NextRunTime.ToString('yyyy-MM-ddTHH:mm')}
    $time=([datetime]$definition.Triggers.Item(1).StartBoundary).ToString('HH:mm')
    $skip=$null
    if($conf.skip -is [string] -and $conf.skip -and ([datetime]$conf.skip) -gt [datetime]::Now){$skip=[string]$conf.skip}
    $close=if($conf){$conf.close}elseif($mode -eq 'sunset'){'at:23:00'}else{'after:60'}
    $folder=$root
    if ($id -eq 'morning') { $offName='Hue Go - Daily Off'; $refreshName='Hue Go - Morning Refresh' }
    elseif ($id -eq 'evening') { $offName='Hue Go - Evening Off'; $refreshName='Hue Go - Sunset Refresh' }
    else { $folder=$custom; $offName="$id-off"; $refreshName="$id-refresh" }
    $off=Find-Task $folder $offName
    $nextOff=$null
    if ($off -and $off.Enabled -and $off.Definition.RegistrationInfo.Source -eq $source -and $off.NextRunTime.Year -gt 2000) { $nextOff=$off.NextRunTime.ToString('s') }
    $status=@(
        Get-TargetStatus $task $source
        if ($task.Enabled -and $close -ne 'manual' -and $off -and !$off.Enabled) { 'unknown' }
        if ($close -ne 'manual' -or ($off -and $off.Enabled)) { Get-TargetStatus $off $source }
        if ($mode -ne 'fixed') { Get-TargetStatus (Find-Task $folder $refreshName) $source }
    )
    $health=if ($status -contains 'missing') {'missing'} elseif ($status -contains 'unknown') {'unknown'} elseif ($status -contains 'other') {'other'} else {'current'}
    [pscustomobject]@{health=$health;nextOff=$nextOff;upcoming=@(Get-Starts $task | Sort-Object -Unique)
       id=$id;name=$name;enabled=[bool]$task.Enabled;mode=$mode;place=$place;time=$time;
       district=[string]$conf.district;hint=[string]$hint;light=$light;value=$value;next=$next;skip=$skip;
       days=if($conf){[int]$conf.days}else{127};close=$close}
}
$rows=@(
    Read-Routine (Find-Task $root 'Hue Go - Daily Wake') 'morning' 'Morning routine' 'HueGo.WindowsPanel'
    Read-Routine (Find-Task $root 'Hue Go - Sunset On') 'evening' 'Evening routine' 'HueGo.Evening'
    $custom=$null
    try{$custom=$s.GetFolder('\Hue Go Routines')}catch{if($_.Exception.HResult -notin -2147024894,-2147024893){throw}}
    if($custom){foreach($task in $custom.GetTasks(0)){if($task.Name -match '^([a-f0-9]{32})-on$'){
        Read-Routine $task $Matches[1] 'Routine' 'HueGo.WindowsPanel'
    }}}
)
ConvertTo-Json -InputObject @($rows | Sort-Object @{Expression={!$_.enabled}},next,name) -Compress
