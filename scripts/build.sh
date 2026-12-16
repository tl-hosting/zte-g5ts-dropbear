#!/bin/bash
set -euo pipefail
. versions.env
mkdir -p src dist
test -f src/source.tar.bz2 || curl -fsSL "https://matt.ucc.asn.au/dropbear/releases/dropbear-$VERSION.tar.bz2" -o src/source.tar.bz2
bash scripts/verify-source.sh
for mode in dynamic static; do
 bzip2 -dc src/source.tar.bz2 | docker run --rm -i --network none --cap-drop ALL --read-only --tmpfs /tmp:exec -w /tmp "$IMAGE" sh -ec '
 tar xf -
 cd dropbear-*
 sed -i "$2" src/netio.c
 grep -q "Required SO_BINDTODEVICE failed" src/netio.c
 cat > localoptions.h <<END
#define DEFAULT_ROOT_PATH "/etc/g5ts-ssh/bin:/usr/sbin:/usr/bin:/sbin:/bin"
#define DROPBEAR_SVR_PASSWORD_AUTH 0
#define DROPBEAR_SVR_LOCALTCPFWD 0
#define DROPBEAR_SVR_REMOTETCPFWD 0
#define DROPBEAR_SVR_LOCALSTREAMFWD 0
#define DROPBEAR_SVR_REMOTESTREAMFWD 0
#define DROPBEAR_SVR_AGENTFWD 0
#define DROPBEAR_SFTPSERVER 0
END
 opt=
 if [ "$1" = static ]; then opt=--enable-static; fi
 export SOURCE_DATE_EPOCH=1796774400 LC_ALL=C
 ./configure --host=aarch64-linux-gnu --disable-zlib --enable-bundled-libtom $opt >log 2>&1 || { tail -30 log >&2; exit 1; }
 make -j4 PROGRAMS="dropbear dropbearkey scp" MULTI=1 >log 2>&1 || { tail -20 log >&2; exit 1; }
 aarch64-linux-gnu-strip dropbearmulti
 cat dropbearmulti
 ' sh "$mode" "$(cat patches/interface.sed)" > dist/"$mode".tmp
 mv dist/"$mode".tmp dist/"$mode"
done
