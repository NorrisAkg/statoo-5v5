"""Reproduce HEAD + the explicitly owned files, preserving unrelated work."""
import hashlib
import io
import json
import pathlib
import shutil
import subprocess
import sys
import tarfile

out = pathlib.Path(__file__).resolve().parent
root = out.parents[2]
target = pathlib.Path(sys.argv[1]).resolve()
files = json.loads((out / 'owned-files.json').read_text())
if not target.exists():
    target.mkdir(parents=True)
    archive = subprocess.check_output(['git', 'archive', 'HEAD', 'mobile', 'web/tests/fixtures'], cwd=root)
    with tarfile.open(fileobj=io.BytesIO(archive)) as source:
        source.extractall(target, filter='data')
for name in files:
    destination = target / name
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(root / name, destination)
for name in ['package_config.json', 'package_graph.json', 'version']:
    source = root / 'mobile/.dart_tool' / name
    if source.exists():
        destination = target / 'mobile/.dart_tool' / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)
source = root / 'mobile/.dart_tool/lib/libsqlite3.so'
checksum = 'b17729184e5a2818055ecbddd5ed6642521bfe6e56aafa472330e483c0e2e0d2'
if source.exists() and hashlib.sha256(source.read_bytes()).hexdigest() == checksum:
    destination = target / 'mobile/.dart_tool/hooks_runner/shared/sqlite3/build/download-b1772918/libsqlite3.so'
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
manifest = {'base': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip(),
            'files': {name: hashlib.sha256((root / name).read_bytes()).hexdigest() for name in files}}
(target / 'source-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(target)
