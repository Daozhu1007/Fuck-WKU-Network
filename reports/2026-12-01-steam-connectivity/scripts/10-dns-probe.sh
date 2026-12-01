#!/usr/bin/env bash
# Steam DNS + connectivity probe (read-only)
OUT="{{ARCHIVE_ROOT}}/evidence/03-connectivity"
mkdir -p "$OUT"

DOMAINS=(
  store.steampowered.com
  steamcommunity.com
  api.steampowered.com
  login.steampowered.com
  help.steampowered.com
  store.akamai.steamstatic.com
  cdn.akamai.steamstatic.com
  cdn.cloudflare.steamstatic.com
  media.steampowered.com
  cdn.steamstatic.com
  client-update.akamai.steamstatic.com
  cmp2-hkg1.steamserver.net
  alibaba.cdn.steampowered.com
  st.dl.eccdnx.com
)

{
echo "#################### DNS via system resolver (nslookup) ####################"
for d in "${DOMAINS[@]}"; do
  echo "--- $d ---"
  nslookup "$d" 2>&1 | sed -n '1,20p'
done
} > "$OUT/dns_nslookup.txt" 2>&1

{
echo "#################### DNS via campus DNS {{CAMPUS_DNS}} ####################"
for d in "${DOMAINS[@]}"; do
  echo "--- $d ---"
  nslookup "$d" {{CAMPUS_DNS}} 2>&1 | tail -8
done
} > "$OUT/dns_campus.txt" 2>&1

{
echo "#################### DNS via public DNS 223.5.5.5 ####################"
for d in "${DOMAINS[@]}"; do
  echo "--- $d ---"
  nslookup "$d" 223.5.5.5 2>&1 | tail -8
done
} > "$OUT/dns_public.txt" 2>&1

{
echo "#################### DNS via public DNS 8.8.8.8 ####################"
for d in "${DOMAINS[@]}"; do
  echo "--- $d ---"
  nslookup "$d" 8.8.8.8 2>&1 | tail -8
done
} > "$OUT/dns_google.txt" 2>&1

echo "DNS probes done"
