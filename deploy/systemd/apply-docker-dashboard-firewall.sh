#!/usr/bin/env bash
set -euo pipefail

LAN_CIDR="192.168.178.0/24"
PORTS="3001,19999"

iptables -C DOCKER-USER -s "$LAN_CIDR" -p tcp -m multiport --dports "$PORTS" -j RETURN 2>/dev/null \
  || iptables -I DOCKER-USER 1 -s "$LAN_CIDR" -p tcp -m multiport --dports "$PORTS" -j RETURN

iptables -C DOCKER-USER -p tcp -m multiport --dports "$PORTS" -j DROP 2>/dev/null \
  || iptables -I DOCKER-USER 2 -p tcp -m multiport --dports "$PORTS" -j DROP