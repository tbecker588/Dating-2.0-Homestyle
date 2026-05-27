#!/usr/bin/env bash
set -euo pipefail

LAN_CIDR="192.168.178.0/24"
PORTS="8123,34001"

iptables -C INPUT -s "$LAN_CIDR" -p tcp -m multiport --dports "$PORTS" -j ACCEPT 2>/dev/null \
  || iptables -I INPUT 1 -s "$LAN_CIDR" -p tcp -m multiport --dports "$PORTS" -j ACCEPT

iptables -C INPUT -p tcp -m multiport --dports "$PORTS" -j DROP 2>/dev/null \
  || iptables -I INPUT 2 -p tcp -m multiport --dports "$PORTS" -j DROP