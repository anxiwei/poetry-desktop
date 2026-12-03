#!/usr/bin/env python3
"""Render the actual desktop view in representative moods for local visual QA."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
APP = Path(os.environ.get('POETRY_APP_PATH', ROOT / 'work/诗在桌面.app'))
EXECUTABLE = APP / 'Contents/MacOS/PoetryDesktop'
OUTPUT = ROOT / 'outputs/氛围预览'
OUTPUT.mkdir(parents=True, exist_ok=True)
cases = [
    ('空山', 'wangwei-zhongnan'), ('烟雨', 'corpus-f4d0de34094354d1a6'),
    ('月色', 'wangwei-shanju'), ('秋声', 'dumu-shanxing'),
    ('霁雪', 'liuzongyuan-jiangxue'), ('春和', 'dufu-jueju'),
    ('江远', 'libai-baidi'), ('暮色', 'libai-songyou'),
]
for name, poem_id in cases:
    subprocess.run([str(EXECUTABLE), '--render', str(OUTPUT / f'{name}.png'), '--poem', poem_id], check=True)
subprocess.run([str(EXECUTABLE), '--render', str(OUTPUT / '月色-偏下.png'), '--poem', 'wangwei-shanju', '--position', 'lower'], check=True)
subprocess.run([str(EXECUTABLE), '--render', str(OUTPUT / '烟雨-竖屏.png'), '--poem', 'corpus-f4d0de34094354d1a6', '--width', '1000', '--height', '1600'], check=True)
subprocess.run([str(EXECUTABLE), '--render', str(OUTPUT / '手动朱砂.png'), '--poem', 'wangwei-shanju', '--theme', 'vermilion'], check=True)

# A contact sheet only combines renderings; the app never uses this image.
subprocess.run(['xcrun', 'swift', '-module-cache-path', str(ROOT / 'work/ModuleCache'),
                str(ROOT / 'Scripts/contact_sheet.swift'), str(OUTPUT)], check=True)
