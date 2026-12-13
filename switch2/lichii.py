"""Run a local SD package in Lichii using fresh, isolated emulator state."""
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
import zipfile

out = Path(__file__).resolve().parent / 'out'
launcher = Path(sys.argv[1]).resolve()
package = Path((out / 'package-path').read_text())
root = Path(tempfile.mkdtemp(prefix='lichii-', dir=package.parent))
env = os.environ.copy()
for key in ('DATA', 'CONFIG', 'CACHE'):
    path = root / key.lower()
    path.mkdir()
    env[f'XDG_{key}_HOME'] = str(path)
sd = root / 'data/eden/sdmc'
with zipfile.ZipFile(package) as archive:
    archive.extractall(sd)
app = sd / 'switch/tftf'
(app / 'emulator-test').touch()
expected = (out / 'boot.log').read_text().split('\n', 2)[2]
print('Lichii test directory', root, flush=True)
with (root / 'launcher.log').open('w') as log:
    proc = subprocess.Popen([launcher, '-g', app / 'scene.nro'], env=env,
                            stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        deadline = time.monotonic() + 45
        while not (app / 'result.txt').exists():
            if proc.poll() is not None or time.monotonic() >= deadline:
                raise SystemExit('No completed render. Inspect the isolated logs.')
            time.sleep(0.2)
        if not (app / 'guest.rgba').is_file() or (app / 'guest.rgba').stat().st_size != 1280*720*4:
            raise SystemExit('Missing guest frame ' + (app / 'draw.log').read_text())
        if (app / 'guest.rgba').read_bytes() != (out / 'host.rgba').read_bytes():
            raise SystemExit('Guest and host frame pixels differ')
        header, body = (app / 'startup.log').read_text().split('\n', 1)
        if header != 'scene=1 objects=215 scripts=413 callbacks=193 cues=21' or body != expected:
            raise SystemExit('Guest startup differs from host\n' + header + '\n' + body)
        print(header, body, 'Guest RGBA output matches host', sep='\n')
        if (app / 'render.ok').is_file():
            print('Guest title frame submitted')
        else:
            print('Frame presentation unavailable:', (app / 'draw.log').read_text())
            if '--require-display' in sys.argv:
                raise SystemExit(1)
    finally:
        if proc.poll() is None:
            os.killpg(proc.pid, signal.SIGTERM)
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                os.killpg(proc.pid, signal.SIGKILL)
                proc.wait()
