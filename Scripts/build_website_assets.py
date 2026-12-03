#!/usr/bin/env python3
"""Use real app renderings and source metadata for the introduction website."""
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'site-poetry-desktop/dist/assets'
APP = ROOT / 'outputs/诗在桌面.app/Contents/MacOS/PoetryDesktop'
poems = json.loads((ROOT / 'Resources/poems.json').read_text())
specs = [
    ('mountain', '空山', '断崖、疏枝与山间留白', '辛弃疾', '我见青山多妩媚', '#7b8e80'),
    ('rain', '烟雨', '窗檐听雨，庭院渐渐安静', '姜夔', '数峰清苦', '#70898b'),
    ('moon', '月色', '一轮明月，一片平静江岸', '晏几道', '当时明月在', '#233f4c'),
    ('autumn', '秋声', '疏林与石径，落叶轻轻落下', '张炎', '只有一枝梧叶', '#b58c62'),
    ('snow', '霁雪', '大幅雪野，几笔枯枝', '叶梦得', '山蹊小路归来晚', '#a2b4b7'),
    ('spring', '春和', '垂柳、花枝和初生的绿意', '万俟咏', '见梨花初带夜月', '#91a58b'),
    ('river', '江远', '江湾渐远，行舟从容', '贺铸', '留取木兰舟少住', '#78a39d'),
    ('dusk', '暮色', '夕照古亭，几行归鸟', '万俟咏', '片片随、流水斜阳去', '#c49073'),
]
DEST.mkdir(parents=True, exist_ok=True)
scenes = []
for slug, name, description, author, needle, color in specs:
    poem = next(p for p in poems if p['author'] == author and needle in p['quote'])
    image = DEST / f'scene-{slug}.png'
    subprocess.run([str(APP), '--render', str(image), '--poem', poem['id'], '--font', 'brush', '--weight', 'medium'], check=True)
    scenes.append(dict(id=slug, name=name, description=description, color=color, image=f'assets/{image.name}',
                       quote=poem['quote'].replace('\n', ''), author=author, title=poem['title']))
(DEST / 'scenes.json').write_text(json.dumps(scenes, ensure_ascii=False, indent=2) + '\n')
shutil.copyfile(ROOT / 'outputs/字重预览/宋体-medium.png', DEST / 'hero-desktop.png')
shutil.copyfile(ROOT / 'Resources/CORPUS-LICENSE.txt', DEST / 'corpus-license.txt')
print(f'Prepared {len(scenes)} actual app scenes and download assets')
