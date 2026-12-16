# v1.0.0-rc.1 · LAN SSH for the ZTE G5TS

First release candidate for the B09 firmware and the default IPv4 LAN.
Requires authorized administrative access and an independent recovery path.
Read the README and test the preview before making changes.

- Dropbear 2026.95 for ARM64, public-key authentication and classic SCP.
- Separate staging, trial and boot enablement. No automatic reboot.
- Firewall integration, binary update and rollback previews.

One device passed boot and LAN login tests. SSH was unreachable from one
external IPv6 host. IPv4 used CLAT. A firewall lock prevented continuous
verification during reload, and the firmware accumulated a duplicate NAT rule.
The complete RC installation, update and removal were tested only in simulation.
See the README for limits.

Use the installation tarball for device preview and the separate source
tarball for rebuilding. Verify each against its matching SHA-256 file from
a trusted channel. GitHub-generated archives have different checksums.
