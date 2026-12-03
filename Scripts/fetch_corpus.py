#!/usr/bin/env python3
"""Fetch public, MIT-licensed corpus data without executing remote code."""
import concurrent.futures
import hashlib
import json
import subprocess
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / 'work/corpus'
BASE = 'https://cdn.jsdelivr.net/gh/chinese-poetry/chinese-poetry@master/'
FILES = {f'songci-{i}.json': f'宋词/ci.song.{i}.json' for i in range(0, 22000, 1000)}
FILES.update({
    'songci-300.json': '宋词/宋词三百首.json',
    'tang-300.json': '全唐诗/唐诗三百首.json',
    'nalan.json': '纳兰性德/纳兰性德诗集.json',
    'CORPUS-LICENSE.txt': 'LICENSE',
})

def fetch(item):
    name, source = item
    destination = CACHE / name
    if not destination.exists():
        temporary = destination.with_suffix('.download')
        result = subprocess.run(['/usr/bin/curl', '--fail', '--location', '--connect-timeout', '5', '--max-time', '20',
                                 '--silent', '--show-error', BASE + quote(source, safe='/'), '--output', str(temporary)],
                                capture_output=True, text=True)
        if result.returncode:
            temporary.unlink(missing_ok=True)
            return {'file': name, 'error': result.stderr.strip()}
        temporary.replace(destination)
    data = destination.read_bytes()
    try:
        count = len(json.loads(data)) if name.endswith('.json') else None
    except Exception as error:
        return {'file': name, 'error': str(error)}
    return {'file': name, 'source': source,
            'url': 'https://github.com/chinese-poetry/chinese-poetry/blob/master/' + quote(source, safe='/'),
            'sha256': hashlib.sha256(data).hexdigest(), 'bytes': len(data), 'records': count}

CACHE.mkdir(parents=True, exist_ok=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=5) as executor:
    manifest = list(executor.map(fetch, FILES.items()))
(CACHE / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2))
for item in manifest:
    print(item['file'], item.get('records'), item.get('error', 'OK'), flush=True)
raise SystemExit(1 if any('error' in item for item in manifest) else 0)
