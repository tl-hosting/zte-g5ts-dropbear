#!/bin/bash
set -euo pipefail
. versions.env
echo "$SHA  src/source.tar.bz2" | sha256sum -c -
echo 'e7245acc7fabdbee5b84b28ed613d2110b5d54d1b3eeb2be2fe5e2deda088d47  verification/release.gpg' | sha256sum -c -
status=$(gpgv --homedir "$PWD/verification" --keyring "$PWD/verification/release.gpg" --status-fd 1 "verification/dropbear-$VERSION.tar.bz2.asc" src/source.tar.bz2)
grep -F '[GNUPG:] VALIDSIG F7347EF2EE2E07A267628CA944931494F29C6773 ' <<< "$status"
