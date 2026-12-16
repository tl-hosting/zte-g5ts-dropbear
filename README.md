# ZTE G5TS Dropbear · 1.0.0-rc.1

[Deutsch](README.de.md)

Run Dropbear 2026.95 on the G5TS writable overlay. This independent project
requires existing, authorized administrator access. It does not provide
firmware or a way to acquire root privileges.

**Release candidate.** Test an independent recovery path first. A firmware
upgrade or factory reset may erase the overlay. Keep the original management
session available until a fresh SSH login works after reboot.

## Tested configuration

| Component | One test device |
|---|---|
| Hardware | G5TSHW_1.0.0, ARM64 |
| Firmware | BD_MEDDEG5TSV1.0.0B09 |
| Module | BD_MEDDEG5TSV1.0.0B12 |
| Runtime | Linux 5.4.154, glibc 2.31, procd, UCI, fw3 |
| Listener | br-lan, 192.168.0.1:22, IPv4 only |

Other firmware, LAN addresses, bridge mode and other devices are untested.
The service grants root access with an Ed25519 public key. Password login,
port forwarding and SFTP are disabled. Use classic SCP with scp -O.

## What was verified

The installed binary survived a reboot with the same host key. LAN login,
rejection of unknown keys, bidirectional SCP and the rollback preview worked.
Both INPUT rules were first after reload and a new SSH session succeeded.
The xtables lock blocked one of 80 checks, leaving 7.16 seconds between
successful checks. The firmware reported firewall errors and the number of
identical CLAT masquerade rules rose from four to five. Avoid repeated reloads.
One external IPv6 connection timed out without incrementing the DROP counter.
No dedicated public IPv4 target was identified under CLAT. Continuous
filtering and native IPv4 WAN isolation remain unverified.

The full RC package was tested in the lab. Only the earlier installation
and selected checks ran on hardware. Update and full removal are lab-only.

## Build from source

Use Linux x86-64, Docker, Bash, GNU tar, bzip2, curl, gpgv, binutils,
Python 3.12+, BusyBox, flock and OpenSSH clients. Building the toolchain and
fetching the upstream source require network access.

```sh
docker build --platform linux/amd64 -t g5ts-dropbear-toolchain:bullseye - < Dockerfile
bash scripts/build.sh
bash scripts/package.sh
bash tests/run
bash tests/lifecycle
bash scripts/source.sh
. versions.env
python3 tests/release.py "$RELEASE"
```

QEMU login tests use two disposable identities in a network-isolated
container. No router is needed. The base image and source are pinned.
APT packages can change. Binary hash mismatches stop packaging.

## Device preview

Verify the archive against an independently trusted checksum. Extract it
into an empty private directory on tmpfs, never over the root filesystem.
Keep your private key off the router. Validate the public key locally and
provide it separately on the device as a root-owned file with mode 0600.

```sh
sh scripts/install.sh --preview /absolute/path/admin.pub
```

Review the German operations guide (docs/plan.md in source, plan.md in the
installation archive) before any writes. Staging writes files and firewall
configuration. Trial starts the service. Verify the host fingerprint
independently, then check a second LAN login and firewall rules before
enabling startup. Reboot is a separate decision. Keep the matching package
for recovery. Use sh scripts/update.sh --preview or sh scripts/rollback.sh
--preview to inspect an existing installation. Never post keys, configuration
exports or device logs in issues.

## Provenance and license

The integration is MIT-licensed (LICENSE in source, licenses/integration.txt
in the installation archive). Dropbear, LibTomCrypt and LibTomMath retain
their own terms, included in the installation archive. The OpenPGP signature
covers the [upstream source](https://matt.ucc.asn.au/dropbear/releases/).
Local changes enforce interface binding, set the command path and disable
unneeded features. See versions.env and patches/interface.sed.
