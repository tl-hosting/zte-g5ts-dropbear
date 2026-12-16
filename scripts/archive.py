"""Build the preview from an explicit list. Never traverse the staging tree."""
import gzip
import hashlib
import io
from pathlib import Path
import sys
import tarfile

version, release = sys.argv[1:]
files = {
    "licenses/integration.txt": ("LICENSE", 0o644),
    "README.de.md": ("README.de.md", 0o644),
    "scripts/update.sh": ("scripts/update.sh", 0o700),
    'scripts/common.sh': ('scripts/common.sh', 0o600),
    'etc/g5ts-ssh/firewall': ('router/etc/g5ts-ssh/firewall', 0o700),
    'etc/g5ts-ssh/fw3-include': ('router/etc/g5ts-ssh/fw3-include', 0o700),
    'README.md': ('README.md', 0o644),
    'plan.md': ('docs/plan.md', 0o644),
    'versions.env': ('versions.env', 0o644),
    'interface.sed': ('patches/interface.sed', 0o644),
    'scripts/install.sh': ('scripts/install.sh', 0o700),
    'scripts/rollback.sh': ('scripts/rollback.sh', 0o700),
    'etc/g5ts-ssh/bin/dropbearmulti': ('dist/dynamic', 0o755),
    'etc/config/g5ts_ssh': ('router/etc/config/g5ts_ssh', 0o600),
    'etc/init.d/g5ts_ssh': ('router/etc/init.d/g5ts_ssh', 0o755),
    'etc/g5ts-ssh/launch': ('router/etc/g5ts-ssh/launch', 0o700),
    'etc/g5ts-ssh/check-firewall': ('router/etc/g5ts-ssh/check-firewall', 0o700),
}
with tarfile.open('src/source.tar.bz2', 'r:bz2') as source_archive:
    license_entry = source_archive.getmember(f'dropbear-{version}/LICENSE')
    if not license_entry.isfile() or not license_entry.size:
        raise ValueError('Missing regular upstream license')
    with source_archive.extractfile(license_entry) as license_file:
        data = {'LICENSE': (license_file.read(), 0o644)}
    for library in ('libtomcrypt', 'libtommath'):
        entry = source_archive.getmember(f'dropbear-{version}/{library}/LICENSE')
        if not entry.isfile() or not entry.size:
            raise ValueError(library)
        with source_archive.extractfile(entry) as license_file:
            data[f'licenses/{library}.txt'] = (license_file.read(), 0o644)
for name, (source, mode) in files.items():
    path = Path(source)
    if not path.is_file() or any(p.is_symlink() for p in (path, *path.parents)):
        raise ValueError(source)
    data[name] = (path.read_bytes(), mode)
manifest = ''.join(f'{hashlib.sha256(content).hexdigest()}  {name}\n'
                   for name, (content, _) in sorted(data.items()))
data['SHA256SUMS'] = (manifest.encode(), 0o644)
dirs = {str(p) for name in data for p in Path(name).parents if str(p) != '.'}
out = Path(f'dist/g5ts-dropbear-{version}-{release}.tar.gz')
with gzip.GzipFile(str(out), 'wb', mtime=0) as stream:
    with tarfile.open(fileobj=stream, mode='w') as archive:
        for name in sorted(dirs):
            entry = tarfile.TarInfo(name)
            entry.type = tarfile.DIRTYPE
            entry.mode = 0o700 if name in ('etc/g5ts-ssh', 'scripts') else 0o755
            archive.addfile(entry)
        for name, (content, mode) in sorted(data.items()):
            entry = tarfile.TarInfo(name)
            entry.mode = mode
            entry.size = len(content)
            archive.addfile(entry, io.BytesIO(content))
