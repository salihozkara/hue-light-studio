# Read the task adapter against in-memory stand-ins. No system scheduler access.
$ErrorActionPreference = 'Stop'
$target = (Get-Process -Id $PID).Path
$runner = Join-Path $PSScriptRoot '../../engine/platform/windows/list.ps1'
$source = 'HueGo.WindowsPanel'
$now = [datetime]::Now.AddDays(1)
$action = [pscustomobject]@{Path=$target; Arguments='--routine-id morning --wake --fade-minutes 20'}
$trigger = [pscustomobject]@{StartBoundary=$now.ToString('s'); Type=1; Enabled=$true}
$actions=[pscustomobject]@{Count=1}
$actions | Add-Member ScriptMethod Item {return $action}
$triggers = [Collections.ArrayList]@($null,$trigger)
$definition = [pscustomobject]@{
    Data='{"mode":"fixed","days":127,"close":"after:60"}'
    RegistrationInfo=[pscustomobject]@{Source=$source; Description='Hue Go: Test'; Documentation=''}
    Actions=$actions; Triggers=$triggers
}
$wake=[pscustomobject]@{Definition=$definition; Enabled=$true; NextRunTime=$now}
$folder=[pscustomobject]@{}
$folder | Add-Member ScriptMethod GetTask {
    param($name)
    if($name -eq 'Hue Go - Daily Wake'){return $wake}
    if($name -eq 'Hue Go - Daily Off'){return $off}
}
$folder | Add-Member ScriptMethod GetTasks {return @()}
$service=[pscustomobject]@{}
$service | Add-Member ScriptMethod Connect {}
$service | Add-Member ScriptMethod GetFolder {return $folder}
function New-Object {
    param([string]$ComObject)
    if ($ComObject -ne 'Schedule.Service') {throw 'Unexpected service'}
    return $service
}
function Test-Status([string]$expected){
    $json=& $runner -Executable $target
    $result=($json | ConvertFrom-Json)[0]
    if ($result.health -ne $expected -or $result.light -ne 'fade-minutes' -or $result.value -ne 20 -or $result.upcoming.Count -ne 1) {
        throw "Expected $expected. Received $json"
    }
    if ($json.Contains($target)) {throw 'Exposed an executable path'}
}
$off=$null
Test-Status 'missing'
$off=$wake
Test-Status 'current'
$action.Path=$PSCommandPath
Test-Status 'other'
$action.Path=Join-Path $PSScriptRoot 'absent-runner.exe'
Test-Status 'missing'
$action.Path='unrecognized'
Test-Status 'unknown'
