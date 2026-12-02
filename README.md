## PNETLab on Proxmox VE

<p>
<img src="https://img.shields.io/badge/PNETLab-4.2.10-2E86C1?style=for-the-badge" alt="PNETLab 4.2.10" />
<img src="https://img.shields.io/badge/Proxmox_VE-9.x-E57000?style=for-the-badge&logo=proxmox&logoColor=white" alt="Proxmox VE 9.x" />
<img src="https://img.shields.io/badge/Shell-Bash-4EAA25?style=for-the-badge&logo=gnu-bash&logoColor=white" alt="Shell Bash" />
<img src="https://img.shields.io/badge/Network-DHCP-8E44AD?style=for-the-badge" alt="Network DHCP" />
<img src="https://img.shields.io/badge/Backup-vzdump_%2B_zstd-F39C12?style=for-the-badge" alt="Backup vzdump + zstd" />
<img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License MIT" />
</p>

Automated setup for running **PNETLab 4.2.10** on **Proxmox VE** — from downloading the OVA, to creating the VM, to backing it up.

> VM uses **DHCP** for management. Check the dashboard IP via the VM console after boot.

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
gitclone https://github.com/anggrdwjy/Library-PNETLAB.git
cd Library-PNETLAB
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
wget -c -O PNET_4.2.10.ova "http://10.13.3.54/public/Lab-Setup/PNET%20Lab/PNET_4.2.10.ova"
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
| --- | --- |
| VMID | `7000` (auto-increment if taken) |
| Name | `vm-PNETLab` |
| Memory | `8192` MB (8 GB) |
| CPU | `1 socket / 4 cores / host` |
| Storage | `local` |
| Disk Format | `qcow2` |
| OS / Image | `PNET_4.2.10.ovf` |

### Default Network

| Interface | Model | Bridge | VLAN Tag | Purpose |
| --- | --- | --- | --- | --- |
| `net0` | `virtio` | `vmbr0` | `2374` | Management / Dashboard (DHCP by Default) |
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
| --- | --- | --- |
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
| --- | --- |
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
| --- | --- |
| `stop` | Stops VM, backs up, starts VM again. Most consistent. |
| `snapshot` | Live backup, no downtime (requires qcow2 / supported storage). |
| `suspend` | Suspends VM during backup. |

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `VMID XXXX VM-ID Registered` | The script auto-increments. Let it pick the next free VMID, or change `WANTED_VMID`. |
| `couldn't determine archive info` on restore | The `.vma.zst` file is incomplete or corrupted. Re-run the backup and check disk space on the storage. |
| `qm locked (create)` | A previous `qm` task is still running. Wait for it to finish or check `qm status <VMID>` / Proxmox Tasks log. |
| VM has no IP / dashboard unreachable | Open VM Console, confirm DHCP lease. Check `net0` bridge and VLAN `tag=2374` match your switch / Proxmox network. |
| OVA download fails | Check the URL in `setup-pnetlab.sh`, network access, and disk space in `/var/lib/vz/template/iso/pnetlab/`. |
| Backup fails — no space | Check `df -h` and `pvesm status`. Use another `STORAGE` or clean old backups in `/var/lib/vz/dump/`. |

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
