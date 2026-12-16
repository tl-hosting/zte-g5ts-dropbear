import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

with tempfile.TemporaryDirectory(dir='dist') as tmp, tarfile.open(sys.argv[1]) as archive:
    root = Path(tmp)
    entries = archive.getmembers()
    assert len(entries) == len({e.name for e in entries})
    for e in entries:
        assert e.isfile() or e.isdir()
        assert e.uid == e.gid == 0 and not e.mode & 0o7022
        assert not e.name.startswith('/') and '..' not in Path(e.name).parts
    archive.extractall(root, filter='data')
    def run(*cmd):
        return subprocess.run(cmd, cwd=root, capture_output=True, text=True)
    for tool in (['sha256sum'], ['busybox', 'sha256sum']):
        assert run(*tool, '-c', 'SHA256SUMS').returncode == 0
    for script in ('install', 'rollback', 'update'):
        assert run('sh', f'scripts/{script}.sh', '--apply').returncode == 2
    binary = root / 'etc/g5ts-ssh/bin/dropbearmulti'
    assert binary.read_bytes() == Path('dist/dynamic').read_bytes()
    binary.write_bytes(b'synthetic corruption')
    for shell in (['sh'], ['busybox', 'ash']):
        result = run(*shell, 'scripts/install.sh', '--preview')
        assert result.returncode != 0 and 'dropbearmulti: FAILED' in result.stdout + result.stderr
        assert 'Vorschau ohne Änderungen' not in result.stdout
    print('Archive, permissions, preview locks and corruption tests OK')
