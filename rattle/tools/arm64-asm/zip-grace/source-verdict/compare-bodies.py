#!/usr/bin/env python3
"""Compare each captured MIR body payload to the source-verdict build's input."""
from hashlib import sha256
from pathlib import Path
import sys
import tarfile

archive = Path(sys.argv[1])
bazel_bin = Path(sys.argv[2])
output = Path(sys.argv[3])
patterns = [
    'library/*/*.rtb',
    'examples/zlib/*/*.rtb',
    'examples/zlib/variants/lean_zip/*.rtb',
    'third_party/*/*/*.rtb',
]

def bodies(items, header):
    found = {}
    raw = {}
    for name, content in items:
        assert name not in found, name
        line, newline, payload = content.partition(b'\n')
        assert newline and line == header, (name, line)
        assert payload, name
        found[name] = payload
        raw[name] = sha256(content).hexdigest()
    assert len(found) == 21, sorted(found)
    return found, raw

with tarfile.open(archive, 'r:gz') as obj:
    frozen, frozen_raw = bodies(
        ((item.name, obj.extractfile(item).read()) for item in obj if item.isfile()),
        b'rattle 178810e5606b0129 bodies',
    )
verdict, verdict_raw = bodies(
    ((path.name, path.read_bytes()) for pattern in patterns for path in sorted(bazel_bin.glob(pattern))),
    b'rattle 0e594926f02917ef bodies',
)
assert frozen.keys() == verdict.keys()
for name in frozen:
    assert frozen[name] == verdict[name], name
manifest = {
    'bodies.frozen.full.sha256': frozen_raw,
    'bodies.verdict.full.sha256': verdict_raw,
    'bodies.payload.sha256': {name: sha256(value).hexdigest() for name, value in frozen.items()},
}
for path, table in manifest.items():
    contents = ''.join(f'{table[name]}  {name}\n' for name in sorted(table)).encode()
    (output / path).write_bytes(contents)
    print(f'{sha256(contents).hexdigest()}  {path}')
print(f'{sha256(archive.read_bytes()).hexdigest()}  {archive.name}')
print('All 21 captured MIR body payloads matched the source-verdict build inputs byte for byte.')
