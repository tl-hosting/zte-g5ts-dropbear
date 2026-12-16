#!/bin/bash
set -euo pipefail
. versions.env
mkdir -p dist
base="zte-g5ts-dropbear-$RELEASE"
files=(
 .dockerignore .gitignore Dockerfile README.md README.de.md LICENSE SECURITY.md RELEASE.md .github/workflows/ci.yml versions.env
 docs/build.sha256 docs/plan.md patches/interface.sed
 router/etc/config/g5ts_ssh router/etc/init.d/g5ts_ssh
 router/etc/g5ts-ssh/{check-firewall,firewall,fw3-include,launch}
 scripts/{archive.py,build.sh,common.sh,install.sh,package.sh,rollback.sh,source.sh,update.sh,verify-source.sh,verify.sh}
 tests/{archive.py,check,guard.sh,installed.sha256,interface,lifecycle,release.py,reordered,run,simulate,update}
 verification/{release.gpg,dropbear-key-2015.asc,dropbear-"$VERSION".tar.bz2.asc}
)
for f in "${files[@]}"; do
    [[ -f $f && ! -L $f && "$(realpath "$f")" == "$PWD/$f" ]] || exit 1
done
if grep -aEl -- 'BEGIN ([A-Z0-9 ]+ )?PRIVATE KEY|[/]home/[^/]+/|gh[pousr]_[A-Za-z0-9]{30,}|github[_]pat_|AKIA[A-Z0-9]{16}' "${files[@]}"; then
    echo 'Sensitive content suspected' >&2
    exit 1
fi
tar --format=gnu --owner=0 --group=0 --mtime=@0 --mode='u=rwX,go=rX' \
    --transform="s,^,$base/," -cf - "${files[@]}" | gzip -n > "dist/$base-source.tar.gz"
cd dist
sha256sum "$base-source.tar.gz" > "$base-source.tar.gz.sha256"
sha256sum -c "$base-source.tar.gz.sha256"
