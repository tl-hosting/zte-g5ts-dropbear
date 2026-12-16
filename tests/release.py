"""Rebuild from the allowlisted source archive with a verified offline source cache."""
from pathlib import Path
import subprocess, tarfile, tempfile, shutil, sys
root = Path.cwd()
base = 'zte-g5ts-dropbear-' + sys.argv[1]
dist = root / 'dist'
with tempfile.TemporaryDirectory(dir=dist) as temp:
    with tarfile.open(dist / (base+'-source.tar.gz')) as bundle:
        for entry in bundle:
            assert entry.isfile() and entry.name.startswith(base+'/')
            assert not entry.name.endswith(('.log','.key','.pem','.pub','.kbx'))
        bundle.extractall(temp, filter='data')
    project = Path(temp) / base
    (project / 'src').mkdir()
    shutil.copyfile(root/'src/source.tar.bz2', project/'src/source.tar.bz2')
    for test in ('scripts/build.sh','scripts/package.sh','tests/lifecycle','scripts/source.sh'):
        subprocess.run(['bash', test], cwd=project, check=True)
    for artifact in (project/'dist').glob('*.tar.gz'):
        assert artifact.read_bytes() == (dist/artifact.name).read_bytes(), artifact
        print('Reproducible',artifact.name)
