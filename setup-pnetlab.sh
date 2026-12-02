#!/bin/bash

mkdir -p /var/lib/vz/template/iso/pnetlab
cd /var/lib/vz/template/iso/pnetlab
wget -c -O PNET_4.2.10.ova "https://repository.anggardawijaya.web.id/public/Lab-Setup/PNET%20Lab/PNET_4.2.10.ova"      # Path PNETLAB Download
tar xvf PNET_4.2.10.ova

echo ""
echo "All Done"
echo "Check PNETLab File: ls -l /var/lib/vz/template/iso/pnetlab"
echo ""
