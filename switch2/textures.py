"""Decode the original title layers into local engine textures."""
import struct
import sys
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

from PIL import Image

with ZipFile(sys.argv[1]) as apk:
    for name, dest in [('title_background', 'background'), ('TFF_logo_EN', 'logo')]:
        image = Image.open(BytesIO(apk.read(f'assets/ui/titles/{name}.png')))
        rgba = image.convert('RGBA')
        Path(f'out/{dest}.rgba').write_bytes(struct.pack('<II', *image.size) + rgba.tobytes())
