#!/usr/bin/env bash
# s03_tls_detail.sh -- Phase 1: who terminates TLS on 184.29.46.118:443?
#
# The Phase 0 archive contains a 9-14 ms TCP handshake to a host whose ICMP path
# shows a 195-365 ms physical RTT, and a TLS handshake that then takes 6.6-9.7 s.
# A sub-10 ms TCP handshake to a trans-Pacific destination is physically impossible,
# so either the SYN is answered close by or the path is not the one traceroute shows.
# This script captures the certificate chain, ALPN, cipher and TLS timing so the
# responder can be identified from what it presents, not from what the path claims.
#
# Usage: ./s03_tls_detail.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/03-tls"
mkdir -p "$D"
F="$D/tls_detail.txt"
: > "$F"

vprobe() {
  local ip="$1" sni="$2"
  echo "================ curl -v https://$sni/ -> $ip  $(date '+%H:%M:%S') ================" >> "$F"
  timeout 30 curl -v -k --http1.1 --max-time 25 --resolve "$sni:443:$ip" -o /dev/null \
    "https://$sni/" >> "$F" 2>&1
  echo "" >> "$F"
}

vprobe 184.29.46.118 store.steampowered.com
vprobe 184.29.46.119 store.steampowered.com
vprobe 23.57.64.115  store.steampowered.com

echo "########## openssl s_client chain, 184.29.46.118 ##########" >> "$F"
timeout 30 openssl s_client -connect 184.29.46.118:443 -servername store.steampowered.com \
    -showcerts -brief </dev/null >> "$F" 2>&1
echo "" >> "$F"
echo "########## openssl s_client chain, 184.29.46.119 (control) ##########" >> "$F"
timeout 30 openssl s_client -connect 184.29.46.119:443 -servername store.steampowered.com \
    -showcerts -brief </dev/null >> "$F" 2>&1
echo "" >> "$F"
echo "########## openssl s_client chain, 23.57.64.115 (control) ##########" >> "$F"
timeout 30 openssl s_client -connect 23.57.64.115:443 -servername store.steampowered.com \
    -showcerts -brief </dev/null >> "$F" 2>&1

echo "wrote $F"
