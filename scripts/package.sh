#!/bin/bash
set -eu
. versions.env
bash scripts/verify.sh
sh tests/guard.sh
python3 scripts/archive.py "$VERSION" "$RELEASE"
name=g5ts-dropbear-$VERSION-$RELEASE.tar.gz
python3 tests/archive.py "dist/$name"
cd dist
sha256sum "$name" > "$name.sha256"
sha256sum -c "$name.sha256"
set -o pipefail
tar -xOf "$name" LICENSE | cmp - <(tar -xOf ../src/source.tar.bz2 "dropbear-$VERSION/LICENSE")
