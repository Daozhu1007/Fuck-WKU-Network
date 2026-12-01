#!/usr/bin/env bash
OUT="{{ARCHIVE_ROOT}}/evidence/07-throughput"
mkdir -p "$OUT"
F="$OUT/parallel.txt"
: > "$F"

single() {
  local url="$1" label="$2"
  curl -sS -o /dev/null --max-time 20 -r 0-15000000 \
    -w "$label single http=%{http_code} bytes=%{size_download} speed_Bps=%{speed_download} ip=%{remote_ip}\n" "$url" >> "$F" 2>&1
}

parallel4() {
  local url="$1" label="$2"
  local start=$(date +%s%N)
  for i in 1 2 3 4; do
    curl -sS -o /dev/null --max-time 20 -r 0-15000000 \
      -w "$label par$i http=%{http_code} bytes=%{size_download} speed_Bps=%{speed_download}\n" "$url" >> "$F" 2>&1 &
  done
  wait
  local end=$(date +%s%N)
  echo "$label parallel-wall=$(echo "scale=2; ($end-$start)/1000000000" | bc)s" >> "$F"
}

echo "########## Chinese CDN: Aliyun mirror (Beijing/Zhejiang) ##########" >> "$F"
single "http://mirrors.aliyun.com/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso" "aliyun"
parallel4 "http://mirrors.aliyun.com/ubuntu-releases/22.04/ubuntu-22.04.5-desktop-amd64.iso" "aliyun"

echo "" >> "$F"
echo "########## US control: cachefly ##########" >> "$F"
single "http://cachefly.cachefly.net/10mb.test" "cachefly"
parallel4 "http://cachefly.cachefly.net/10mb.test" "cachefly"

echo "" >> "$F"
echo "########## Steam CDN nodes used by this client (eccdnx) ##########" >> "$F"
single "https://st.dl.eccdnx.com/" "eccdnx-root"

echo "done"
cat "$F"
