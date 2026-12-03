#!/usr/bin/env python3
"""Build a reproducible offline reading library from attributed source texts."""
import collections
import difflib
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / 'work/corpus'
RESOURCES = ROOT / 'Resources'

# Limit prolific writers so a shuffle is not dominated by one or two authors.
AUTHORS = '''苏轼 辛弃疾 周邦彦 姜夔 吴文英 张炎 蒋捷 王沂孙 史达祖 晏几道 秦观
柳永 晏殊 张先 欧阳修 贺铸 黄庭坚 陈与义 李清照 朱敦儒 张孝祥 陆游 陈亮 刘克庄
刘辰翁 周密 王梦窗 刘过 叶梦得 张元干 张抡 朱淑真 李之仪 吕本中 韩元吉 李纲
程垓 高观国 陈允平 吴潜 方岳 赵长卿 李彭老 李莱老 王之道 吴潜 袁去华 刘一止
岳珂 向子諲 张矩 陈人杰 邓剡 刘仙伦 魏了翁 黄机 葛长庚 汪元量 黄升 赵以夫
吴泳 周紫芝 史浩 韩淲 张辑 黄公度 李曾伯 王奕 彭元逊 戴复古 许棐 严仁 杜安世
谢逸 万俟咏 毛滂 吕渭老 仲殊 晁补之 晁冲之 晁端礼 赵鼎 赵令畤 舒亶 王观
张镃 赵汝茪 李邴 曹组 卢祖皋 王安石 苏辙 王安中 黄裳 秦湛 范仲淹 宋祁 潘阆
寇准 林逋 司马光 钱惟演 蔡伸 李甲 张昪 赵崇 江开 刘镇 刘埙 仇远 张榘'''.split()
AUTHOR_SET = set(AUTHORS)
MAX_PER_AUTHOR = 45

# These are editorial choices, matched against the source. They never create text.
PREFERRED = [
    ('姜夔', '数峰清苦，商略黄昏雨。'),
    ('姜夔', '流不尽，许多愁'),
    ('吴文英', '何处合成愁？离人心上秋。'),
    ('张炎', '只有一枝梧叶，不知多少秋声'),
    ('张炎', '空山身欲老，徂岁腊还残'),
    ('蒋捷', '悲欢离合总无情，一任阶前、点滴到天明。'),
    ('蒋捷', '流光容易把人抛，红了樱桃，绿了芭蕉。'),
    ('周邦彦', '故乡遥，何日去'),
    ('周邦彦', '水面清圆，一一风荷举'),
    ('王沂孙', '想佩环、月夜归来'),
    ('史达祖', '做冷欺花，将烟困柳，千里偷催春暮。'),
    ('陈与义', '杏花疏影里，吹笛到天明'),
    ('朱敦儒', '诗万首，酒千觞。几曾着眼看侯王。'),
    ('张孝祥', '应念岭海经年，孤光自照，肝肺皆冰雪。'),
    ('晏几道', '当时明月在，曾照彩云归'),
    ('晏几道', '梦入江南烟水路，行尽江南，不与离人遇。'),
    ('秦观', '自在飞花轻似梦，无边丝雨细如愁。'),
    ('秦观', '韶华不为少年留，恨悠悠，几时休。'),
    ('张先', '沙上并禽池上暝，云破月来花弄影。'),
    ('李清照', '枕上诗书闲处好，门前风景雨来佳。'),
    ('苏轼', '一蓑烟雨任平生'),
    ('苏轼', '此心安处是吾乡'),
    ('苏轼', '小舟从此逝，江海寄余生'),
    ('苏轼', '人间有味是清欢'),
    ('辛弃疾', '一松一竹真朋友，山鸟山花好弟兄。'),
    ('辛弃疾', '我见青山多妩媚，料青山、见我应如是。'),
    ('叶梦得', '不恨此花飞尽，恨西园、落红难缀'),
    ('刘过', '欲买桂花同载酒，终不似、少年游。'),
    ('纳兰性德', '一往情深深几许？深山夕照深秋雨。'),
    ('纳兰性德', '我是人间惆怅客，知君何事泪纵横。'),
    ('纳兰性德', '山一程，水一程，身向榆关那畔行。'),
]

FAMILIAR_OPENINGS = '''明月几时有 十年生死两茫茫 大江东去 莫听穿林打叶声 东风夜放花千树
明月别枝惊鹊 醉里挑灯看剑 郁孤台下清江水 少年不识愁滋味 茅檐低小 千古江山
伫倚危楼风细细 寒蝉凄切 纤云弄巧 昨夜雨疏风骤 常记溪亭日暮 薄雾浓云愁永昼
红藕香残玉簟秋 寻寻觅觅 一曲新词酒一杯 春花秋月何时了 无言独上西楼
山一程水一程 塞下秋来风景异 怒发冲冠 花褪残红青杏小 对潇潇暮雨洒江天'''.split()

BAD_TEXT = re.compile(r'[□■�◆◇○〇]|[A-Za-z0-9]|缺[字文]|此下原缺|原文缺|阙[字文]|（|\(|\[|按：')
CEREMONIAL = re.compile(r'圣寿|万寿|祝寿|寿筵|寿觞|寿星|寿酒|椿龄|皇图|郊祀|宗祀|圣德|皇恩|睿化|祀事|荐享|庆诞|诞辰|天子万年')
IMAGES = '山水云月风雨雪霜露烟柳花竹松江湖溪泉海潮舟帆星天雁鸥鹤梅荷桂兰菊莲苔枫庭窗灯酒茶琴梦秋春暮晚夜晓落日黄昏清影斜阳微凉流水归去闲愁故人相思浮生人间岁月江南青山明月东风'.split()
IMAGE_PHRASES = ['清风','明月','青山','江南','流水','归去','故人','相思','浮生','人间','岁月','黄昏','斜阳','落花','扁舟','烟雨','一笑','闲云','清欢','白云','春风','秋声','夜雨','万里']

def norm(text):
    return re.sub(r'[^\u3400-\u9fff]', '', text)

def paragraphs(record):
    return [str(p).strip().replace('　', '').replace(' ', '') for p in record.get('paragraphs', record.get('para', [])) if str(p).strip()]

def score_quote(text):
    chars = norm(text)
    score = sum(chars.count(c) * 1.2 for c in '山水云月风雨雪烟花竹松江湖溪泉海潮舟帆星雁梅荷桂菊苔庭窗灯酒茶琴梦秋春暮晚夜晓')
    score += sum(chars.count(word) * 2.5 for word in IMAGE_PHRASES)
    score += max(0, 6 - abs(len(chars) - 16) * 0.35)
    if len(chars) < 10: score -= 15
    if len(chars) > 28: score -= (len(chars) - 28) * 1.7
    if CEREMONIAL.search(text): score -= 30
    return score

def join_refrains(sentences):
    phrases = [norm(sentence) for sentence in sentences]
    join_after = set()
    for index in range(1, len(sentences)):
        refrain = phrases[index]
        if not (2 <= len(refrain) <= 4 and phrases[index - 1].endswith(refrain)):
            continue
        if phrases[index - 1] == refrain and sentences[index - 1].endswith('。'):
            join_after.add(index - 1)
        if index + 1 < len(sentences) and sentences[index].endswith('。'):
            join_after.add(index)

    # In the 3/7/3 opening of 忆秦娥 and its variants, the first two lines read together.
    if 2 in join_after and [len(phrase) for phrase in phrases[:3]] == [3, 7, 3] and sentences[0].endswith('。'):
        join_after.add(0)

    units = []
    pending = ''
    for index, sentence in enumerate(sentences):
        if index in join_after:
            pending += sentence[:-1] + '，'
        else:
            units.append(pending + sentence)
            pending = ''
    return units

def best_quote(sentences, keeping=None):
    candidates = []
    for start in range(len(sentences)):
        for end in range(start + 1, min(start + 4, len(sentences)) + 1):
            text = ''.join(sentences[start:end])
            length = len(norm(text))
            if 10 <= length <= 32 and len(text) <= 48:
                candidates.append(text)
    if keeping is not None:
        kept = [text for text in candidates if keeping in norm(text)]
        if kept:
            return min(kept, key=len)
    return max(candidates, key=score_quote, default=None)

def choose_quote(author, full_text):
    joined = full_text.replace('\n', '')
    preferred = [needle for name, needle in PREFERRED if name == author and norm(needle) in norm(joined)]
    if preferred:
        # Display a source-checked editorial excerpt with reading punctuation.
        text = max(preferred, key=lambda s: len(norm(s)))
        if text[-1] not in '。！？；': text += '。'
        return text, score_quote(text), True

    sentences = re.findall(r'[^。！？；]+[。！？；]?', joined)
    source_quote = best_quote(sentences)
    if source_quote is None:
        return None, 0, False
    units = join_refrains(sentences)
    quote = best_quote(units, keeping=norm(source_quote)) if units != sentences else source_quote
    # Keep the source score for corpus selection so editing excerpts does not change the rotation pool.
    return quote or source_quote, score_quote(source_quote), False

def title_for(record, paras):
    if record.get('title'): return record['title'].strip()
    rhythmic = record.get('rhythmic', '').split('・')[0].strip()
    first = re.split(r'[，。、！？；：]', paras[0])[0]
    return rhythmic + ('·' + first if first else '')

def clean(record, collection, dynasty, source, anthology=False):
    author = record.get('author', '').strip()
    paras = paragraphs(record)
    if not author or not paras or any(BAD_TEXT.search(p) for p in paras): return None
    # Preserve all source characters; add stanza-end punctuation only when absent.
    paras = [p if p[-1] in '。，；！？：' else p + '。' for p in paras]
    full_text = '\n'.join(paras)
    if not 20 <= len(norm(full_text)) <= 700 or CEREMONIAL.search(full_text): return None
    title = title_for(record, paras)
    if not title or len(title) > 46: return None
    quote, score, preferred = choose_quote(author, full_text)
    if quote is None: return None
    school = any(any(tag in t for tag in ['小学', '初中', '高中', '年级']) for t in record.get('tags', []))
    return dict(id='corpus-' + hashlib.sha256((author + '\n' + norm(full_text)).encode()).hexdigest()[:18],
                quote=quote, title=title, author=author, dynasty=dynasty, fullText=full_text,
                sourceCollection=collection, sourceURL=source,
                isFamiliar=bool(school or any(norm(full_text).startswith(opening) for opening in FAMILIAR_OPENINGS)),
                _score=score, _preferred=preferred, _anthology=anthology)

def main():
    subprocess.run(['xcrun', 'swiftc', '-module-cache-path', str(ROOT / 'work/ModuleCache'),
                    str(ROOT / 'Scripts/simplify.swift'), '-o', str(ROOT / 'work/SimplifyText')], check=True)
    manifest = json.loads((CACHE / 'manifest.json').read_text())
    by_name = {item['file']: item for item in manifest}
    if any('error' in item for item in manifest): raise RuntimeError('Incomplete corpus download')
    data = {}
    for item in manifest:
        if item['file'].endswith('.json'):
            data[item['file']] = json.loads((CACHE / item['file']).read_text())
    converted = subprocess.run([str(ROOT / 'work/SimplifyText')],
                               input=json.dumps(data, ensure_ascii=False).encode(), stdout=subprocess.PIPE, check=True).stdout
    data = json.loads(converted)
    source = lambda name: by_name[name]['url']

    legacy = json.loads((RESOURCES / 'introductory-poems.json').read_text())
    for p in legacy:
        p.update(isFamiliar=True, sourceCollection='原版名篇')
    seen_full = {norm(p['fullText']): p for p in legacy}
    seen_heads = collections.defaultdict(list)
    for p in legacy: seen_heads[(p['author'], norm(p['fullText'])[:16])].append(p)
    all_candidates = []
    for name in ['songci-300.json', 'tang-300.json', 'nalan.json']:
        collection, dynasty = {'songci-300.json': ('宋词三百首', '宋'), 'tang-300.json': ('唐诗三百首', '唐'), 'nalan.json': ('纳兰词', '清')}[name]
        for record in data[name]:
            poem = clean(record, collection, dynasty, source(name), anthology=name != 'nalan.json')
            if poem: all_candidates.append(poem)
    for offset in range(0, 22000, 1000):
        name = f'songci-{offset}.json'
        for record in data[name]:
            if record.get('author') not in AUTHOR_SET: continue
            poem = clean(record, '宋词别集', '宋', source(name))
            if poem: all_candidates.append(poem)

    # Keep original IDs and favorites, consolidate variants and anthology overlap.
    unique = {}
    for poem in all_candidates:
        key = norm(poem['fullText'])
        if key in seen_full:
            seen_full[key].setdefault('sourceURL', poem['sourceURL'])
            continue
        near_matches = seen_heads[(poem['author'], key[:16])]
        near = next((p for p in near_matches if difflib.SequenceMatcher(None, norm(p['fullText']), key).ratio() >= 0.88), None)
        if near:
            if not near.get('sourceURL'): near['sourceURL'] = poem['sourceURL']
            if '_preferred' in near: near['_preferred'] |= poem['_preferred']
            continue
        previous = unique.get(key)
        if previous:
            previous['isFamiliar'] |= poem['isFamiliar']
            previous['_preferred'] |= poem['_preferred']
            continue
        unique[key] = poem
        seen_heads[(poem['author'], key[:16])].append(poem)
    by_author = collections.defaultdict(list)
    fixed = []
    for poem in unique.values():
        if poem['_anthology'] or poem['dynasty'] == '清': fixed.append(poem)
        else: by_author[poem['author']].append(poem)
    selected = fixed[:]
    for author, poems in by_author.items():
        poems.sort(key=lambda p: (-p['_preferred'], -p['_score'], p['id']))
        selected.extend(poems[:MAX_PER_AUTHOR])
    # Put hand-selected matches first for a meaningful first encounter, then vary authors.
    selected.sort(key=lambda p: (-p['_preferred'], p['author'], p['title']))
    for p in selected:
        p['editorPick'] = p.pop('_preferred')
        p.pop('_score')
        p.pop('_anthology')
    result = selected + legacy
    if len(result) < 2000: raise RuntimeError(f'Too few works: {len(result)}')
    if len({p['id'] for p in result}) != len(result): raise RuntimeError('Duplicate IDs')
    for p in result:
        if norm(p['quote']) not in norm(p['fullText']): raise RuntimeError('Quote not in source')
    (RESOURCES / 'poems.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n')
    shutil.copyfile(CACHE / 'CORPUS-LICENSE.txt', RESOURCES / 'CORPUS-LICENSE.txt')
    report = {
        'total': len(result), 'authors': len({p['author'] for p in result}),
        'discovery': sum(not p['isFamiliar'] for p in result), 'classics': sum(p['isFamiliar'] for p in result),
        'editorPicks': sum(p.get('editorPick', False) for p in result),
        'collections': dict(collections.Counter(p['sourceCollection'] for p in result)),
        'sources': manifest,
        'method': '名家词作按完整性、适合桌面摘句的长度和意象排序，每位词人别集最多45篇；合集与纳兰词另计。不是逐篇人工校勘，也不按冷门程度客观评级。',
    }
    (RESOURCES / 'corpus-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({k:v for k,v in report.items() if k != 'sources'},ensure_ascii=False,indent=2))
    print('\nSample editorial matches:')
    for p in result[:30]: print(p['author'], p['title'], p['quote'])

if __name__ == '__main__': main()
