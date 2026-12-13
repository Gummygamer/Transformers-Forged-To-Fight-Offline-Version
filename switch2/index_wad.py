"""Build the native resource directory from the existing offline server WAD."""
import json
from pathlib import Path
import struct
import sys
import zipfile


def string(value):
    raw = value.encode()
    return struct.pack('<H', len(raw)) + raw


def build(root, destination):
    manifest = json.loads((root / 'manifest.json').read_bytes())['result']['build'][0]
    wad, = manifest['manifest']
    path = root / 'toc.wad'
    if path.stat().st_size != wad['size'] or manifest['cl'] != '822754':
        raise ValueError('Wrong archive size or game build')
    offsets = {b['name']: b['offset'] for b in wad['bundles']}
    entries = {}
    with zipfile.ZipFile(path) as z, path.open('rb') as src:
        def entry(name):
            info = z.getinfo(name)
            if info.compress_type != zipfile.ZIP_STORED:
                raise ValueError('WAD must contain uncompressed entries')
            src.seek(info.header_offset + 26)
            n, extra = struct.unpack('<HH', src.read(4))
            return src.tell() + n + extra, info.file_size, info.CRC

        for toc in wad['tocs']:
            bundles = json.loads(z.read(toc['name']))['bundles']
            for name, bundle in bundles.items():
                address = entry(bundle['file'])
                if address[0] != offsets[name.lower()]:
                    raise ValueError('Manifest and WAD disagree on ' + name)
                src.seek(address[0])
                if src.read(8) != b'UnityFS\0':
                    raise ValueError('Invalid UnityFS header')
                for key, asset in bundle['paths'].items():
                    entries[key.lower()] = (address, asset)
        for info in z.infolist():
            if info.filename.lower().endswith(('.jpg', '.png')):
                entries[info.filename.lower()] = (entry(info.filename), '')
    with destination.open('wb') as dst:
        dst.write(struct.pack('<4sII', b'WAD1', wad['size'], len(entries)))
        for key, (address, asset) in sorted(entries.items()):
            dst.write(string(key) + string(asset) + struct.pack('<III', *address))
    print(f'Indexed {len(entries)} local resource paths')


if __name__ == '__main__':
    build(Path(sys.argv[1]), Path(sys.argv[2]))
