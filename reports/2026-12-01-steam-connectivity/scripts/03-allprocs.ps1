$ErrorActionPreference = 'SilentlyContinue'
Write-Output "=== ALL PROCESSES (name, pid, path) ==="
Get-Process | Select-Object Id, ProcessName, Path, Description |
    Sort-Object ProcessName | Format-Table -AutoSize | Out-String -Width 300
