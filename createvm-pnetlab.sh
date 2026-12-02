#!/bin/bash

WANTED_VMID="7000"

if [ -z "$WANTED_VMID" ]; then
  VMID=$(pvesh get /cluster/nextid)
else
  VMID="$WANTED_VMID"
fi

while qm status "$VMID" >/dev/null 2>&1; do
  echo "VMID $VMID VM-ID Registered, Try $((VMID + 1))..."
  VMID=$((VMID + 1))
done

echo "Prepare Create VMID: $VMID"

qm importovf "$VMID" /var/lib/vz/template/iso/pnetlab/PNET_4.2.10.ovf local --format qcow2  		#path PNETLAB file /var/lib/vz/template/iso or your directory
qm set "$VMID" --memory 8192 --sockets 1 --cores 4 --cpu host --name vm-PNETLab     			      #edit memory and cpu example: 4 cpu --socket 1 --cores 4 --cpu host and 8GB ram --memory 8192
qm set "$VMID" --net0 virtio,bridge=vmbr0,firewall=1,tag=2374			    			                    #edit vlan tag=2374 (vlan 2374) by default --net0 for management or ip dashboard recommended DHCP only
qm set "$VMID" --net1 virtio,bridge=vmbr0,firewall=1,tag=2374			    			                    #edit external connectivity or cloud 1 in PNETLAB
qm set "$VMID" --net2 virtio,bridge=vmbr0,firewall=1,tag=13			    			                      #edit external connectivity or cloud 2 in PNETLAB
qm start "$VMID"

echo ""
echo "Finish, Your VMID: $VMID"
echo "Check Your IP Dashboard via VM Console"
echo ""
