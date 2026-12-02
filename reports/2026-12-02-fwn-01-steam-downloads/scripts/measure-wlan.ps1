[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$Phase,

    [string]$Adapter = 'WLAN',

    [ValidateRange(2, 30)]
    [int]$Intervals = 6,

    [ValidateRange(2, 30)]
    [int]$IntervalSeconds = 10
)

$ErrorActionPreference = 'Stop'

function Confirm-WkuConnection {
    $profile = Get-NetConnectionProfile -InterfaceAlias $Adapter
    if ($profile.Name -notmatch '^WKU-VPN( \d+)?$') {
        throw "The selected adapter must be connected to WKU-VPN."
    }
}

Confirm-WkuConnection
$received = (Get-NetAdapterStatistics -Name $Adapter).ReceivedBytes
$clock = [System.Diagnostics.Stopwatch]::StartNew()
$beijingOffset = [TimeSpan]::FromHours(8)

for ($i = 0; $i -le $Intervals; $i++) {
    if ($i -gt 0) {
        $received = (Get-NetAdapterStatistics -Name $Adapter).ReceivedBytes
    }
    [pscustomobject]@{
        phase          = $Phase
        time_beijing   = [DateTimeOffset]::UtcNow.ToOffset($beijingOffset).ToString('o')
        elapsed_s      = [math]::Round($clock.Elapsed.TotalSeconds, 3)
        received_bytes = $received
    }

    $untilNext = [int](1000 * ($i + 1) * $IntervalSeconds - $clock.ElapsedMilliseconds)
    if ($i -lt $Intervals -and $untilNext -gt 0) {
        Start-Sleep -Milliseconds $untilNext
    }
}

Confirm-WkuConnection
