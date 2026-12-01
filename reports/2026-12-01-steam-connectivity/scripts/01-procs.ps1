$ErrorActionPreference = 'SilentlyContinue'
$pat = 'vpn|clash|v2ray|xray|sing-box|singbox|trojan|shadowsocks|ss-local|wireguard|openvpn|softether|easyconnect|sangfor|forti|anyconnect|pulse|globalprotect|tailscale|zerotier|tun2socks|nekoray|verge|mihomo|surge|quantumult|netch|stunnel|frpc|gost|hysteria|steam|proxy'
Get-Process | Where-Object { $_.ProcessName -match $pat } |
    Select-Object Id, ProcessName, @{n='Path';e={$_.Path}}, StartTime |
    Sort-Object ProcessName | Format-Table -AutoSize | Out-String -Width 300
