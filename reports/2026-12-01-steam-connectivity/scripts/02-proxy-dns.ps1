$ErrorActionPreference = 'SilentlyContinue'
Write-Output "=== WINHTTP PROXY ==="
netsh winhttp show proxy
Write-Output ""
Write-Output "=== WinINET (HKCU) ==="
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' |
    Select-Object ProxyEnable, ProxyServer, ProxyOverride, AutoConfigURL, AutoDetect |
    Format-List
Write-Output ""
Write-Output "=== ENV PROXIES (process scope) ==="
Get-ChildItem Env: | Where-Object { $_.Name -match 'proxy|PROXY' } |
    Format-Table -AutoSize | Out-String -Width 250
Write-Output ""
Write-Output "=== WINSOCK LSP CATALOG / NAMESPACE PROVIDERS ==="
netsh winsock show catalog
Write-Output ""
Write-Output "=== TCP GLOBAL PARAMETERS ==="
netsh int tcp show global
Write-Output ""
Write-Output "=== DNS CLIENT SERVERS PER INTERFACE ==="
Get-DnsClientServerAddress | Format-Table -AutoSize | Out-String -Width 250
Write-Output ""
Write-Output "=== NRPT (name resolution policy) ==="
Get-DnsClientNrptRule | Format-List
Write-Output ""
Write-Output "=== HOSTS FILE (non-comment) ==="
Get-Content "$env:SystemRoot\System32\drivers\etc\hosts" | Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() -ne '' }
