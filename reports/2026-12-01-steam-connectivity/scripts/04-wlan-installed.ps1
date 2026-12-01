$ErrorActionPreference = 'SilentlyContinue'
Write-Output "=== WLAN INTERFACE / CONNECTED SSID ==="
netsh wlan show interfaces
Write-Output ""
Write-Output "=== WLAN PROFILES ==="
netsh wlan show profiles
Write-Output ""
Write-Output "=== INSTALLED PROGRAMS (32+64) matching keywords ==="
$keys = @(
  'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
Get-ItemProperty $keys |
  Where-Object { $_.DisplayName -match 'vpn|clash|verge|steam|proxy|openvpn|wireguard|anyconnect|easyconnect|san?gf?or|forti|proxy|netscaler|citrix|global' } |
  Select-Object DisplayName, DisplayVersion, Publisher, InstallLocation |
  Sort-Object DisplayName | Format-Table -AutoSize | Out-String -Width 300
