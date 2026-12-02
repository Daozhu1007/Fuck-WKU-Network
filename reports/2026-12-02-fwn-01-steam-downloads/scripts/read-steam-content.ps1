[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [datetime]$Start,

    [datetime]$End = (Get-Date),

    [Parameter(Mandatory)]
    [ValidateRange(1, 2147483647)]
    [int]$AppId
)

$ErrorActionPreference = 'Stop'
if ($End -lt $Start) { throw 'End must be on or after Start.' }

$steamRoot = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam').SteamPath
$log = Join-Path $steamRoot 'logs\content_log.txt'
$first = $Start.ToString('yyyy-MM-dd HH:mm:ss')
$last = $End.ToString('yyyy-MM-dd HH:mm:ss')

# Match complete fields or a numeric prefix. Steam CDN request URLs can contain auth keys.
$safeFields = @(
    'Current download rate: \d+(?:\.\d+)? Mbps$'
    'Got \d+ download sources and \d+ caching proxies via ContentServerDirectoryService::BYieldingGetServersForSteamPipe \(CellID \d+ / Launcher \d+\)$'
    "Created download interface of type '[a-zA-Z]+' \(\d+\) to host [a-zA-Z0-9.-]+ \([a-zA-Z0-9.-]+\)$"
    'stats: \((?:CDN|Invalid|SteamCache), \d+\) [a-zA-Z0-9.-]*: \d+ Bytes, \d+ sec \(\d+(?:\.\d+)? Mbps\)'
    'HTTP \(CDN,\d+\) - [a-zA-Z0-9.-]+ \((?:\d{1,3}\.){3}\d{1,3}:\d+ / (?:\d{1,3}\.){3}\d{1,3}:\d+, host: [a-zA-Z0-9.-]+\): Closing connection$'
    "AppID $AppId update started : download \d+/\d+"
    "AppID $AppId (?:state changed|App update changed) : [a-zA-Z, ]+$"
    "AppID $AppId update canceled : (?:Disabled|Priority|Shader Priority) \(Suspended\)$"
)

$linePattern = '^\[([0-9-]{10} [0-9:]{8})\] (' + ($safeFields -join '|') + ')'
Get-Content -LiteralPath $log | ForEach-Object {
    $entry = [regex]::Match($_, $linePattern)
    if ($entry.Success -and
        [string]::CompareOrdinal($entry.Groups[1].Value, $first) -ge 0 -and
        [string]::CompareOrdinal($entry.Groups[1].Value, $last) -le 0) {
        $entry.Value
    }
}
