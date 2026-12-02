## PNETLab on Proxmox VE

<p align="center">
  <img src="https://img.shields.io/badge/PNETLab-4.2.10-2E86C1?style=for-the-badge" alt="PNETLab 4.2.10" />
  <img src="https://img.shields.io/badge/Proxmox_VE-9.x-E57000?style=for-the-badge&logo=proxmox&logoColor=white" alt="Proxmox VE 9.x" />
  <img src="https://img.shields.io/badge/Shell-Bash-4EAA25?style=for-the-badge&logo=gnu-bash&logoColor=white" alt="Shell Bash" />
  <img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License MIT" />
</p>

Automated setup for running **PNETLab 4.2.10** on **Proxmox VE** — from downloading the OVA, to creating the VM, to backing it up.

> VM uses **DHCP** for management. Check the dashboard IP via the VM console after boot.


## Table of Contents

- [Quick Start](#quick-start)
- [Troubleshooting](#troubleshooting)
- [Integrate Domain Using Cloudflare Tunnel to PNETLAB](#integrate-domain-using-cloudflare-tunnel-to-pnetlab)
- [Troubleshoot Integration Domain to PNETLAB](#troubleshoot-integration-domain-to-pnetlab)
- [Update Repository PNETLAB](#update-repository-pnetlab)
- [Install iShare2](#install-ishare2)

  
## Workflow

```
1. setup-pnetlab.sh    -> Download + extract PNETLab OVA
2. createvm-pnetlab.sh -> Import OVA + create + start VM
3. backup-pnetlab.sh   -> Backup VM with vzdump (stop mode, zstd)
```

## Requirements

- Proxmox VE host (tested on Proxmox VE 9.x)
- Root / `root@pam` access via SSH or Proxmox shell
- Internet / network access to the OVA source
- Enough storage on `local` (or your target storage) for the VM disk + backups
- `qm`, `vzdump`, `pvesh`, `wget`, `tar` (included by default on Proxmox VE)

## Repository Structure

```text
.
├── setup-pnetlab.sh      # 1. Download and extract PNETLab OVA
├── createvm-pnetlab.sh   # 2. Import OVA and create PNETLab VM
├── backup-pnetlab.sh     # 3. Backup PNETLab VM
└── README.md
```

## Quick Start

```bash
chmod +x setup-pnetlab.sh createvm-pnetlab.sh backup-pnetlab.sh

# 1. Setup
./setup-pnetlab.sh

# 2. Create VM
./createvm-pnetlab.sh

# 3. Backup VM (replace 7000 with your VMID)
./backup-pnetlab.sh 7000
```

## 1. Setup PNETLab — `setup-pnetlab.sh`

Downloads the PNETLab OVA and extracts it to the Proxmox template directory.

### What it does

1. Creates directory `/var/lib/vz/template/iso/pnetlab`
2. Downloads `PNET_4.2.10.ova` with resume support (`wget -c`)
3. Extracts the OVA with `tar xvf` to get `.ovf`, `.vmdk`, and `.mf` files

### Usage

```bash
./setup-pnetlab.sh
```

### Verify

```bash
ls -lh /var/lib/vz/template/iso/pnetlab/
# Expected:
# PNET_4.2.10.ova
# PNET_4.2.10.ovf
# PNET_4.2.10-disk001.vmdk
# ...
```

### Configuration

Edit the download URL inside `setup-pnetlab.sh` if your OVA is hosted elsewhere:

```bash
wget -c -O PNET_4.2.10.ova "https://repository.anggardawijaya.web.id/public/Lab-Setup/PNET%20Lab/PNET_4.2.10.ova"
```

> The default URL in this script points to a local / internal server. Replace it with your own OVA URL if needed.

 

## 2. Create PNETLab VM — `createvm-pnetlab.sh`

Imports the extracted OVF and creates a ready-to-use PNETLab VM.

### What it does

1. Picks a VMID — starts from `WANTED_VMID="7000"`, auto-increments if already taken. If `WANTED_VMID` is empty, it uses `pvesh get /cluster/nextid`.
2. Imports the OVF: `qm importovf <VMID> .../PNET_4.2.10.ovf local --format qcow2`
3. Applies hardware profile: **8 GB RAM, 1 socket / 4 cores, CPU `host`**, name `vm-PNETLab`
4. Attaches 3 network interfaces (see table below)
5. Starts the VM

### Usage

```bash
./createvm-pnetlab.sh
```

Example output:

```text
Prepare Create VMID: 7000
Finish, Your VMID: 7000
Check Your IP Dashboard via VM Console
```

### Default VM Spec

| Setting | Value |
|  ---- | ----  |
| VMID | `7000` (auto-increment if taken) |
| Name | `vm-PNETLab` |
| Memory | `8192` MB (8 GB) |
| CPU | `1 socket / 4 cores / host` |
| Storage | `local` |
| Disk Format | `qcow2` |
| OS / Image | `PNET_4.2.10.ovf` |

### Default Network

| Interface | Model | Bridge | VLAN Tag | Purpose |
| ---  | ---  | ---  | ---  | ---  |
| `net0` | `virtio` | `vmbr0` | `2374` | Management / Dashboard (DHCP) |
| `net1` | `virtio` | `vmbr0` | `2374` | External / Cloud 1 in PNETLab |
| `net2` | `virtio` | `vmbr0` | `13` | External / Cloud 2 in PNETLab |

All interfaces have `firewall=1`.

### Get the Dashboard IP

PNETLab does **not** use a static IP in this setup. After the VM boots:

1. Open the VM in Proxmox UI → **Console**
2. Wait for boot to finish
3. Note the DHCP IP shown on the console / login screen
4. Open `http://<VM-IP>` in your browser

### Configuration

Edit these lines in `createvm-pnetlab.sh` to match your environment:

```bash
WANTED_VMID="7000"

qm set "$VMID" --memory 8192 --sockets 1 --cores 4 --cpu host --name vm-PNETLab
qm set "$VMID" --net0 virtio,bridge=vmbr0,firewall=1,tag=2374
qm set "$VMID" --net1 virtio,bridge=vmbr0,firewall=1,tag=2374
qm set "$VMID" --net2 virtio,bridge=vmbr0,firewall=1,tag=13
```

> Change `bridge`, `tag`, `memory`, and `cores` to match your Proxmox network and host resources. Do not reuse `net0` for Cloud interfaces — PNETLab expects separate interfaces for management and Cloud.

 

## 3. Backup PNETLab VM — `backup-pnetlab.sh`

Backs up the PNETLab VM with `vzdump` using `stop` mode and `zstd` compression.

### Usage

```bash
./backup-pnetlab.sh <VMID> [STORAGE]
```

| Argument | Default | Description |
|  --- | ----  | ----  |
| `VMID` | `0000` | VMID to back up |
| `STORAGE` | `local` | Proxmox storage for backup (`local`, `local-lvm`, etc.) |

Examples:

```bash
# Backup VM 7000 to local storage
./backup-pnetlab.sh 7000

# Backup VM 7000 to local-lvm storage
./backup-pnetlab.sh 7000 local-lvm
```

### What it does

1. Validates the VM exists with `qm status <VMID>`
2. Shows the VM name with `qm config <VMID> | grep "^name:"`
3. Runs:

```bash
vzdump <VMID> \
  --storage <STORAGE> \
  --mode stop \
  --compress zstd \
  --notes "Backup PNETLab VMID <VMID> - YYYY-MM-DD HH:MM"
```

### Backup Details

| Setting | Value |
|  ---- | ----  |
| Mode | `stop` (VM is stopped during backup for consistency) |
| Compression | `zstd` |
| Output | `/var/lib/vz/dump/vzdump-qemu-<VMID>-*.vma.zst` |
| Notes | `Backup PNETLab VMID <VMID> - <timestamp>` |

### Verify Backup

```bash
ls -lh /var/lib/vz/dump/ | grep 7000
```

### Restore (Optional)

To restore a backup to a **new VMID** (e.g. restore `7004` backup to `8000`):

```bash
# List backups
ls -lh /var/lib/vz/dump/vzdump-qemu-7004-*.vma.zst

# Restore to a new VMID
qmrestore /var/lib/vz/dump/vzdump-qemu-7004-2026_12_02-10_45_31.vma.zst 8000
```

> If `qmrestore` reports the VMID already exists, use a free VMID in the `8000-8999` range or delete / move the conflicting VM first. After restore, check the new IP via the VM console — the VM still uses DHCP.

### Configuration

Edit the defaults in `backup-pnetlab.sh` if needed:

```bash
VMID="${1:-0000}"
STORAGE="${2:-local}"  # local / local-lvm
MODE="stop"             # stop / snapshot / suspend
```

| Mode | Behavior |
| ----  | ----  |
| `stop` | Stops VM, backs up, starts VM again. Most consistent. |
| `snapshot` | Live backup, no downtime (requires qcow2 / supported storage). |
| `suspend` | Suspends VM during backup. |

 

## Troubleshooting

| Problem | Fix |
| ----  | ----  |
| `VMID XXXX VM-ID Registered` | The script auto-increments. Let it pick the next free VMID, or change `WANTED_VMID`. |
| `couldn't determine archive info` on restore | The `.vma.zst` file is incomplete or corrupted. Re-run the backup and check disk space on the storage. |
| `qm locked (create)` | A previous `qm` task is still running. Wait for it to finish or check `qm status <VMID>` / Proxmox Tasks log. |
| VM has no IP / dashboard unreachable | Open VM Console, confirm DHCP lease. Check `net0` bridge and VLAN `tag=2374` match your switch / Proxmox network. |
| OVA download fails | Check the URL in `setup-pnetlab.sh`, network access, and disk space in `/var/lib/vz/template/iso/pnetlab/`. |
| Backup fails — no space | Check `df -h` and `pvesm status`. Use another `STORAGE` or clean old backups in `/var/lib/vz/dump/`. |

## Integrate Domain Using Cloudflare Tunnel to PNETLAB

Expose the PNETLab dashboard via a custom domain without port forwarding or a public IP, using Cloudflare Tunnel (`cloudflared`).

`cloudflared` runs **inside the PNETLab VM** and forwards your domain to `http://localhost:80`. Because it uses `localhost`, the tunnel keeps working even when the VM IP changes via DHCP.

### Prerequisites

- A domain already added to Cloudflare (nameservers pointed to Cloudflare)
- A Cloudflare account with access to **Zero Trust**
- PNETLab VM running and accessible via SSH / Console
- PNETLab dashboard working via direct IP (`http://<VM-IP>`)

### 1. Install `cloudflared` in the PNETLab VM

SSH into the PNETLab VM as `root`:

```bash
apt update
apt install -y curl

curl -L --output cloudflared.deb https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
dpkg -i cloudflared.deb

cloudflared --version
```

### 2. Create the Tunnel

#### Option A: From Cloudflare Dashboard (Recommended)

1. Open **Cloudflare Dashboard** -> **Zero Trust** -> **Networks** -> **Tunnels**.
2. Click **Create a tunnel** -> choose **Cloudflared** -> name it `pnetlab` -> **Save**.
3. Copy the install command / token shown for Debian.
4. Run it inside the PNETLab VM. Example:

```bash
cloudflared service install <YOUR_TUNNEL_TOKEN>
```

#### Option B: From CLI

```bash
cloudflared tunnel login
cloudflared tunnel create pnetlab

# Replace pnetlab.example.com with your real domain
cloudflared tunnel route dns pnetlab pnetlab.example.com
```

### 3. Configure the Tunnel to PNETLab

If you used **Option A**, the tunnel is already linked to your account. If you used **Option B**, create the config file:

File: `/etc/cloudflared/config.yml`

```yaml
tunnel: <YOUR_TUNNEL_ID>
credentials-file: /etc/cloudflared/<YOUR_TUNNEL_ID>.json

ingress:
  # Replace pnetlab.example.com with your real domain
  - hostname: pnetlab.example.com
    service: http://localhost:80
  - service: http_status:404
```

> Use `http://localhost:80` when `cloudflared` runs inside the PNETLab VM. If you run `cloudflared` on the Proxmox host or another machine instead, use `http://<VM-IP>:80` and update the IP every time the VM DHCP lease changes.

### 4. Run the Tunnel as a Service

```bash
# If you used Option A, the service is already installed. Otherwise:
cloudflared service install

systemctl enable cloudflared
systemctl start cloudflared
systemctl status cloudflared
```

Or run it manually for testing:

```bash
cloudflared tunnel run pnetlab
```

Check in **Zero Trust -> Tunnels** that the tunnel status is **Healthy**.

### 5. Test the Domain

1. Open `https://pnetlab.example.com` in your browser (replace with your domain).
2. If you see an old / cached page, do a hard refresh (`Ctrl + Shift + R` / `Cmd + Shift + R`) or clear the browser cache.
3. Confirm the PNETLab login / dashboard loads.

### Notes

- **SSL:** In **Cloudflare Dashboard -> SSL/TLS**, set **Flexible** if PNETLab still runs on plain HTTP port `80` (default). Use **Full** only if you enabled HTTPS inside PNETLab.
- **DHCP:** No need to update the tunnel when the VM IP changes, as long as `cloudflared` runs inside the VM and points to `localhost`.
- **SSH (Optional):** If you also want SSH via the tunnel, add a second ingress entry, for example `ssh.example.com` -> `ssh://localhost:22`, and connect with `cloudflared access ssh`.
- **If the dashboard is blank / API fails via domain** even though the tunnel is Healthy, apply the fix in the next section: **Troubleshoot Integration Domain to PNETLAB**.
 

## Troubleshoot Integration Domain to PNETLAB

If PNETLab works via direct IP but fails when accessed through a custom domain or Cloudflare Tunnel (blank page, dashboard not loading, or API check failing), the cause is the response check in `app.js`.

Proxies / tunnels can normalize or drop `statusText`, so `response.statusText == 'OK'` fails even when the request actually succeeded with `status == '200'`. Relaxing the check to only verify the status code fixes it.

### 1. Edit app.js

SSH into the PNETLab VM and open the file:

```bash
nano /opt/unetlab/html/store/public/main/js/angularjs/app.js
```

Back up the file first (recommended):

```bash
cp /opt/unetlab/html/store/public/main/js/angularjs/app.js /opt/unetlab/html/store/public/main/js/angularjs/app.js.bak
```

### 2. Change the Problematic Line

Find this line:

```js
// Before
if (response.status == '200' && response.statusText == 'OK')
```

Change it to:

```js
// After
if (response.status == '200')
```

Save the file in `nano` with `Ctrl + O`, `Enter`, then `Ctrl + X`.

Verify the change:

```bash
grep -n "response.status" /opt/unetlab/html/store/public/main/js/angularjs/app.js
```

### 3. Clear Cache and Reboot VM

1. Clear your browser cache, or do a hard refresh (`Ctrl + Shift + R` / `Cmd + Shift + R`).
2. Reboot the PNETLab VM so the change takes effect:

```bash
# From the Proxmox host, replace 7000 with your VMID
qm reboot 7000
```

Or from the Proxmox UI: select the VM -> **Reboot**.

3. Re-open PNETLab via your domain / Cloudflare Tunnel URL and confirm the dashboard loads.

> If you use Cloudflare Tunnel, also confirm the tunnel points to the current DHCP IP of the PNETLab VM (or to `http://<VM-IP>`).

 

## Update Repository PNETLAB

The old UNETLAB, PNETLAB, and i-share repositories can break `apt update`. Disable them before updating, so the system only uses the active Ubuntu / Debian repositories.

All commands below run **inside the PNETLab VM** as `root`.

### 1. Edit Repository Files

#### Disable Repo UNETLAB

File: `/etc/apt/sources.list.d/unetlab.list`

```bash
nano /etc/apt/sources.list.d/unetlab.list
```

Comment out the line (add `#` at the start):

```text
#deb [arch=amd64] http://www.unetlab.com/apt xenial rrlabs
```

#### Disable Repo PNETLAB & iShare

File: `/etc/apt/sources.list`

```bash
nano /etc/apt/sources.list
```

Comment out both lines:

```text
#deb [trusted=yes] http://repo.pnetlab.com ./
#deb [trusted=yes] http://i-share.top/repo ./
```

Save each file in `nano` with `Ctrl + O`, `Enter`, then `Ctrl + X`.

### 2. Update

```bash
apt update && apt full-upgrade
```

Wait until the upgrade finishes, then reboot if the kernel or core packages were updated:

```bash
reboot
```

## Install iShare2

iShare2 is a CLI tool to search and download QEMU images directly into PNETLab.

All commands below run **inside the PNETLab VM** as `root`.

### 1. Setup and Clone from GitHub

```bash
git clone https://github.com/ishare2-org/ishare2-cli.git

cp ishare2-cli/ishare2 /usr/sbin/ishare2
chmod +x /usr/sbin/ishare2

mkdir -p /opt/ishare2/cli/lib
cp ishare2-cli/lib/*.sh /opt/ishare2/cli/lib/
```

### 2. First Setup

```bash
ishare2
```

Follow the on-screen prompts to complete the first setup.

### 3. Download Image

List all available images:

```bash
ishare search all
```

Search for a specific QEMU image:

```bash
ishare search qemu
```

Download an image by its QEMU ID (replace `<qemu-id>` with the ID from the search result):

```bash
ishare pull qemu <qemu-id>
```

Example:

```bash
ishare search qemu
ishare pull qemu 123
```

### 4. Check Your QEMU in PNETLab Dashboard

1. Open the PNETLab dashboard in your browser.
2. Go to the image / template list.
3. Confirm the downloaded QEMU image appears and is ready to use in a lab.


## Notes

- All scripts must be run as `root` on the Proxmox VE host.
- The VM name `vm-PNETLab` is set by `createvm-pnetlab.sh`. Change it if you run multiple PNETLab VMs.
- Network VLANs (`2374` and `13`) are examples from the author's lab. Adjust them to your environment before creating the VM.

## Support

- [:octocat: Follow me on GitHub](https://github.com/anggrdwjy)
- [🔔 Subscribe me on Youtube](https://www.youtube.com/@anggarda.wijaya)

## Bug Report

Please open an issue on GitHub with as much information as possible if you found a bug.

- Your Virtual Private Server, MikroTik, Proxmox and Fail2ban Version
- All the logs and message outputted
- etc

## License

This project is licensed under the **MIT License** — it is free to use, modify, and distribute, including for commercial purposes, as long as you include the copyright notice and this license.

See the full file at [`LICENSE`](LICENSE).
