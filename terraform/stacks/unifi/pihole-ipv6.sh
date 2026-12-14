#!/usr/bin/env bash
set -euo pipefail

# The service address and the management address share blueb's SSH host key.
[[ $PIHOLE_V6 =~ ^[0-9a-f:]+$ && $ROUTER_V6 =~ ^[0-9a-f:]+$ ]]
ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=10.10.10.199 \
  -o ConnectTimeout=8 awlsring@10.10.10.10 bash -se -- "$PIHOLE_V6" "$ROUTER_V6" <<'REMOTE'
set -eu
test "$(hostname -s)" = blueb
profile=$(nmcli -g GENERAL.CON-UUID device show eth0)
test -n "$profile"
# Avoid cycling the connection or dropping the secondary IPv4 service address.
sudo -n nmcli connection modify uuid "$profile" +ipv6.addresses "$1/64" \
  +ipv6.routes "::/0 $2 1024 from=$1/128"
if ! ip -6 addr show dev eth0 | grep -Fq "inet6 $1/64 "; then
  sudo -n ip -6 addr add "$1/64" dev eth0
  sleep 2
fi
sudo -n ip -6 route replace default from "$1/128" via "$2" dev eth0 metric 1024
REMOTE

expected=$(dig @10.10.10.10 code.us-drig-1.drigs.org A +short +tries=1 +time=3)
[[ -n $expected ]]
actual=$(dig @"$PIHOLE_V6" code.us-drig-1.drigs.org A +short +tries=1 +time=3)
[[ $expected == "$actual" ]]
