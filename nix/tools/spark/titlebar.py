"""Hide only Spark's Windows controls, not the toolbar below KWin's frame."""
import hashlib
import json
import struct
import sys
from pathlib import Path


def digest(data):
    return hashlib.sha256(data).hexdigest()


def integrity(data, size):
    return {
        'algorithm': 'SHA256', 'hash': digest(data), 'blockSize': size,
        'blocks': [digest(data[i:i + size]) for i in range(0, len(data), size)],
    }


path = Path(sys.argv[1])
archive = bytearray(path.read_bytes())
payload = 8 + struct.unpack_from('<I', archive, 4)[0]
length = struct.unpack_from('<I', archive, 12)[0]
header = bytes(archive[16:16 + length])
renderer = json.loads(header)['files']['dist']['files']['renderer']['files']
chunk = renderer['chunk__87266_d668a90a9f43a12a.js']
start = payload + int(chunk['offset'])
end = start + chunk['size']
source = bytes(archive[start:end])
marker = b'z-index: ${d.W.windowControlsWin}'
if source.count(marker) != 1:
    sys.exit('Unexpected Spark window controls')
index = source.index(marker)
position = source.rindex(b'display: flex;', index - 200, index)
patched = source[:position] + source[position:].replace(b'display: flex;', b'display: none;', 1)

# Both substitutions are length-preserving, leaving all ASAR offsets intact.
info = chunk['integrity']
size = info['blockSize']
if info != integrity(source, size):
    sys.exit('Unexpected Spark renderer digest')
old = json.dumps(info, separators=(',', ':')).encode()
new = json.dumps(integrity(patched, size), separators=(',', ':')).encode()
if header.count(old) != 1 or len(old) != len(new) or len(source) != len(patched):
    sys.exit('Unexpected ASAR layout')
archive[16:16 + length] = header.replace(old, new)
archive[start:end] = patched
path.write_bytes(archive)
