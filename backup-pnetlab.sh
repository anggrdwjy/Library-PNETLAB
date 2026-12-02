#!/bin/bash

# ./backup-pnetlab.sh (VM-ID)

VMID="${1:-0000}"
STORAGE="${2:-local}"     # path target storage local / local-lvm
MODE="stop"			          # mode stop / snapshot / suspend

echo ""
echo "Backup VMID: $VMID"
echo "Storage: $STORAGE"
echo "Mode: $MODE (VM backup)"
echo ""

qm status "$VMID" || { echo "VMID $VMID no match"; exit 1; }

qm config "$VMID" | grep "^name:"

vzdump "$VMID" \
  --storage "$STORAGE" \
  --mode "$MODE" \
  --compress zstd \
  --notes "Backup PNETLab VMID $VMID - $(date '+%Y-%m-%d %H:%M')"

echo ""
echo "All Done"
echo "Check Backup File: ls -lh /var/lib/vz/dump/ | grep $VMID" "
echo ""
