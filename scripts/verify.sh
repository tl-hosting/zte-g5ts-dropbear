#!/bin/bash
set -euo pipefail
bash scripts/verify-source.sh
sha256sum -c docs/build.sha256
for f in dist/dynamic dist/static; do
 readelf -h "$f" | grep AArch64
done
readelf -l dist/dynamic | grep '/lib/ld-linux-aarch64.so.1'
readelf -V dist/dynamic | awk '/Name: GLIBC_/ {split($3,v,/[_.]/); if(v[2]!=2 || v[3]>31) exit 1; n++} END{if(!n)exit 1}'
readelf -d dist/dynamic | grep NEEDED
if readelf -l dist/static | grep INTERP; then exit 1; fi
for f in router/etc/init.d/* router/etc/g5ts-ssh/* scripts/common.sh scripts/install.sh scripts/rollback.sh scripts/update.sh tests/check; do sh -n "$f"; done
