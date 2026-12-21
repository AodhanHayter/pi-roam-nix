"""Select and validate one immutable manifest for every job in a workflow run."""

import argparse
import base64
import json
import re
import subprocess
from pathlib import Path

FEED = 'https://dl.earendil.com/pi-roam/stable/manifest.json'


def validate(raw):
    manifest = json.loads(raw)
    if manifest['format'] != 2 or not re.fullmatch(r'[0-9]{12}', manifest['build']):
        raise ValueError('Unexpected manifest format or build number')
    pieces = manifest['pieces']
    for system in ('linux-x64', 'linux-arm64', 'darwin-arm64'):
        if system not in pieces['node'] or system not in pieces['piEnv']:
            raise ValueError(f'Missing runtime for {system}')
    for piece in [pieces['pi-roam'], *pieces['node'].values(), *pieces['piEnv'].values()]:
        if not re.fullmatch(r'[a-zA-Z0-9._+-]+\.tar\.gz', piece['file']):
            raise ValueError('Invalid archive name')
        if not re.fullmatch(r'[a-f0-9]{64}', piece['sha256']):
            raise ValueError('Invalid SHA-256')
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--latest', action='store_true', help='check the stable feed')
    args = parser.parse_args()
    raw = Path('sources.json').read_bytes()
    current = validate(raw)
    chosen = current
    if args.latest:
        candidate = subprocess.check_output([
            'curl', '-fsSL', '--retry', '3', '--max-time', '30',
            '--max-filesize', '131072', FEED,
        ])
        latest = validate(candidate)
        if latest['build'] > current['build']:
            raw, chosen = candidate, latest
        elif latest['build'] == current['build'] and latest != current:
            raise ValueError('Upstream changed an existing build. Review the manifest manually.')
    print('build=' + chosen['build'])
    print('updated=' + str(chosen != current).lower())
    print('manifest=' + base64.b64encode(raw).decode('ascii'))


if __name__ == '__main__':
    main()
