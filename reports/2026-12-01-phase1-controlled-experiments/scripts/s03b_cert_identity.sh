#!/usr/bin/env bash
# s03b_cert_identity.sh -- Phase 1: identify who is actually answering on each edge.
#
# The HTTP response headers already separate the edges (AkamaiGHost vs nginx), but
# the certificate is a stronger identifier: it shows the CA, the served names and
# the validity window, and a substituted certificate would be visible here.
#
# Usage: ./s03b_cert_identity.sh <outdir>
set -u

OUT="${1:-evidence/phase1}"
D="$OUT/03-tls"
mkdir -p "$D"
F="$D/cert_identity.txt"
: > "$F"

echo "########## captured $(date '+%Y-%m-%d %H:%M:%S %Z') ##########" >> "$F"

for ip in 23.57.64.115 184.29.46.119 23.1.17.37 184.29.46.118; do
  echo "" >> "$F"
  echo "================ $ip ================" >> "$F"
  timeout 30 openssl s_client -connect "$ip:443" -servername store.steampowered.com \
      -showcerts </dev/null 2>>"$F" > /tmp/s03b_cert.$$ 
  if grep -q 'BEGIN CERTIFICATE' /tmp/s03b_cert.$$ 2>/dev/null; then
    awk '/BEGIN CERTIFICATE/,/END CERTIFICATE/' /tmp/s03b_cert.$$ | \
      openssl x509 -noout -subject -issuer -dates -ext subjectAltName 2>&1 >> "$F"
  else
    echo "no certificate received" >> "$F"
  fi
  rm -f /tmp/s03b_cert.$$
done

echo "" >> "$F"
echo "########## HTTP Server header per edge (HEAD /) ##########" >> "$F"
for ip in 23.57.64.115 184.29.46.119 23.1.17.37 184.29.46.118; do
  echo "-- $ip" >> "$F"
  curl -sSI -k --max-time 12 --resolve "store.steampowered.com:443:$ip" \
    "https://store.steampowered.com/" 2>&1 | head -6 >> "$F"
done

echo "wrote $F"
cat "$F"
