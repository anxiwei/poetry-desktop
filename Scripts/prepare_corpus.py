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
CEREMONIAL = re.compile(
    r'圣寿|万寿|祝寿|寿筵|寿觞|寿星|寿酒|寿乡|南阳寿|千岁寿|千秋寿|椿龄|皇图|郊祀|宗祀|'
    r'圣德|皇恩|睿化|祀事|荐享|庆诞|诞辰|天子万年|初度|称觞|仙翁初度|长生海里|蟠桃.*(?:寿|千秋|长生|花迟)'
)
YUEFU_PREFIX = re.compile(r'^(?:杂曲歌辞|相和歌辞|琴曲歌辞|横吹曲辞|清商曲辞|舞曲歌辞|鼓吹曲辞|杂歌谣辞|近代曲辞|新乐府辞)\s+')
IMAGE_CHARS = '山水云月风雨雪烟花竹松江湖溪泉海潮舟帆星雁梅荷桂菊苔庭窗灯酒茶琴梦秋春暮晚夜晓'
IMAGE_PHRASES = ['清风','明月','青山','江南','流水','归去','故人','相思','浮生','人间','岁月','黄昏','斜阳','落花','扁舟','烟雨','一笑','闲云','清欢','白云','春风','秋声','夜雨','万里','梨花','疏影','寒梅','江楼']
SHEN_TO_CHEN = re.compile(r'沈(?=[香沈醉吟思水恨烟雾冥沦埋檀鱼腰睡酣浮])|(?<=[西雨浮深陆])沈')
VARIANT_MAP = str.maketrans({'翦': '剪', '猨': '猿', '鏁': '锁', '馀': '余'})
QUESTION_TAIL = re.compile(
    r'(?:几时休|知否|魂归否|相忆否|记得否|何处去|何处寻|在何处|家何处|待何时|'
    r'何事泪纵横|谁系兰舟|何日去|归何处|知为谁裂|谁与共|谁得知|更何之|复何求|能几日|谁同醉)([。])$'
)
KNOWN_AUTHOR_PRIORITY = {
    '赤壁': '杜牧',
    '和晋陵陆丞早春游望': '杜审言',
    '新年作': '刘长卿',
    '清平乐·留春不住': '王安国',
    '点绛唇·新月娟娟': '汪藻',
    '蝶恋花·槛菊愁烟兰泣露': '晏殊',
    '鹊踏枝·槛菊愁烟兰泣露': '晏殊',
    '临江仙·身外闲愁空满眼': '晏几道',
}

def norm(text):
    return re.sub(r'[^\u3400-\u9fff]', '', text)

def normalize_variants(text):
    return SHEN_TO_CHEN.sub('沉', text).translate(VARIANT_MAP)

def clean_title(title):
    cleaned = YUEFU_PREFIX.sub('', title).strip()
    return cleaned or title.strip()

def polish_punctuation(text):
    return QUESTION_TAIL.sub('？', text)

def paragraphs(record):
    return [str(p).strip().replace('　', '').replace(' ', '') for p in record.get('paragraphs', record.get('para', [])) if str(p).strip()]

def score_quote(text, unit_count=1, units=None, repeat_chars=0):
    chars = norm(text)
    length = len(chars)
    if length == 0:
        return -100.0
    effective_length = max(1, length - repeat_chars)
    raw_imagery = sum(chars.count(c) * 1.2 for c in IMAGE_CHARS)
    raw_imagery += sum(chars.count(word) * 2.5 for word in IMAGE_PHRASES)
    # Normalize imagery by length so concatenating 3-4 sentences cannot brute-force a higher score.
    score = raw_imagery / ((max(12, effective_length) / 14.0) ** 0.68)
    # Sweet spot for desktop display: 12-18 Hanzi (one couplet or one complete ci phrase).
    score += max(0.0, 6.5 - abs(effective_length - 15) * 0.45)
    if unit_count == 1 and 10 <= effective_length <= 20:
        score += 2.6
    if length < 10:
        score -= 15.0
    if effective_length > 18:
        score -= (effective_length - 18) * 0.85
    if effective_length > 22:
        score -= (effective_length - 22) * 1.8
    if units and len(units) >= 2:
        last_len = len(norm(units[-1]))
        prefix_len = sum(len(norm(u)) for u in units[:-1])
        first_len = len(norm(units[0]))
        suffix_len = sum(len(norm(u)) for u in units[1:])
        # Avoid dragging an isolated 1-4 char opening stub from the next stanza/sentence.
        if last_len <= 4 and prefix_len >= 10:
            score -= 22.0
        if first_len <= 3 and suffix_len >= 10:
            score -= 14.0
        if len(units) >= 3 and length > 20:
            score -= 6.0
    if CEREMONIAL.search(text):
        score -= 30.0
    return score

def is_regular_couplet_poem(sentences):
    if len(sentences) < 2:
        return False
    lengths = [len(norm(s)) for s in sentences]
    return all(l == 10 for l in lengths) or all(l == 14 for l in lengths)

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

def best_quote(sentences, keeping=None, regular_poem=False):
    candidates = []
    max_span = 1 if regular_poem else 3
    for start in range(len(sentences)):
        for end in range(start + 1, min(start + max_span, len(sentences)) + 1):
            chunk = sentences[start:end]
            text = ''.join(chunk)
            length = len(norm(text))
            # Allow a single pre-joined refrain unit up to 32 chars, but cap multi-unit concatenations at 24.
            max_chars = 32 if (end - start == 1 or keeping is not None) else 24
            if 10 <= length <= max_chars and len(text) <= 44:
                candidates.append((text, chunk))
    if not candidates:
        for start in range(len(sentences)):
            for end in range(start + 1, min(start + 4, len(sentences)) + 1):
                chunk = sentences[start:end]
                text = ''.join(chunk)
                length = len(norm(text))
                if 8 <= length <= 32 and len(text) <= 48:
                    candidates.append((text, chunk))
    if keeping is not None:
        kept = [text for text, _ in candidates if keeping in norm(text)]
        if kept:
            return min(kept, key=len)
    if not candidates:
        return None
    return max(candidates, key=lambda item: score_quote(item[0], unit_count=len(item[1]), units=item[1]))[0]

def choose_quote(author, full_text):
    joined = full_text.replace('\n', '')
    preferred = [needle for name, needle in PREFERRED if name == author and norm(needle) in norm(joined)]
    if preferred:
        # Display a source-checked editorial excerpt with reading punctuation.
        text = max(preferred, key=lambda s: len(norm(s)))
        if text[-1] not in '。！？；': text += '。'
        return text, score_quote(text), True

    sentences = re.findall(r'[^。！？；]+[。！？；]?', joined)
    regular = is_regular_couplet_poem(sentences)
    units = join_refrains(sentences)
    if units != sentences:
        # Preserve refrain structures (e.g. 忆秦娥 / 采桑子叠句) as complete musical pairs.
        refrain_candidates = []
        for idx, unit in enumerate(units):
            if unit not in sentences and idx > 0:
                prev_unit = units[idx - 1]
                prev_norm = norm(prev_unit)
                unit_norm = norm(unit)
                refrain_len = next(
                    (k for k in (4, 3, 2) if len(unit_norm) >= k and prev_norm.endswith(unit_norm[:k])),
                    0,
                )
                combined = prev_unit + unit
                if refrain_len and 10 <= len(norm(combined)) <= 28 and len(combined) <= 36:
                    refrain_candidates.append((combined, refrain_len))
        if refrain_candidates:
            chosen_refrain, rep_len = max(
                refrain_candidates,
                key=lambda item: score_quote(item[0], repeat_chars=item[1]),
            )
            chosen_score = score_quote(chosen_refrain, repeat_chars=rep_len)
            source_quote = best_quote(sentences, regular_poem=regular)
            if source_quote is None or chosen_score >= score_quote(source_quote) - 3.5:
                return chosen_refrain, chosen_score, False
        source_quote = best_quote(sentences, regular_poem=regular)
        if source_quote is None:
            return None, 0, False
        quote = best_quote(units, keeping=norm(source_quote), regular_poem=regular)
        final_quote = polish_punctuation(quote or source_quote)
        return final_quote, score_quote(source_quote), False

    quote = best_quote(sentences, regular_poem=regular)
    if quote is None:
        return None, 0, False
    final_quote = polish_punctuation(quote)
    return final_quote, score_quote(final_quote), False

def title_for(record, paras):
    if record.get('title'): return clean_title(record['title'])
    rhythmic = record.get('rhythmic', '').split('・')[0].strip()
    first = re.split(r'[，。、！？；：]', paras[0])[0]
    return rhythmic + ('·' + first if first else '')

def clean(record, collection, dynasty, source, anthology=False):
    author = record.get('author', '').strip()
    paras = [normalize_variants(p) for p in paragraphs(record)]
    if not author or author == '不详' or not paras or any(BAD_TEXT.search(p) for p in paras): return None
    # Preserve all source characters; add stanza-end punctuation only when absent.
    paras = [p if p[-1] in '。，；！？：' else p + '。' for p in paras]
    full_text = '\n'.join(paras)
    if not 20 <= len(norm(full_text)) <= 700 or CEREMONIAL.search(full_text): return None
    title = normalize_variants(title_for(record, paras))
    if not title or len(title) > 46: return None
    quote, score, preferred = choose_quote(author, full_text)
    if quote is None: return None
    school = any(any(tag in t for tag in ['小学', '初中', '高中', '年级']) for t in record.get('tags', []))
    return dict(id='corpus-' + hashlib.sha256((author + '\n' + norm(full_text)).encode()).hexdigest()[:18],
                quote=quote, title=title, author=author, dynasty=dynasty, fullText=full_text,
                sourceCollection=collection, sourceURL=source,
                isFamiliar=bool(school or any(norm(full_text).startswith(opening) for opening in FAMILIAR_OPENINGS)),
                _score=score, _preferred=preferred, _anthology=anthology)

def poem_rank(poem):
    preferred_author = KNOWN_AUTHOR_PRIORITY.get(poem['title'])
    return (
        1 if poem.get('sourceCollection') == '原版名篇' else 0,
        1 if preferred_author and poem['author'] == preferred_author else 0,
        1 if poem.get('editorPick') or poem.get('_preferred') else 0,
        1 if poem.get('sourceCollection') in ('唐诗三百首', '宋词三百首') else 0,
        1 if poem.get('isFamiliar') else 0,
        len(poem['title']),
    )

def deduplicate_poems(poems):
    kept = []
    by_exact = {}
    by_anchor = collections.defaultdict(list)
    ordered = sorted(poems, key=poem_rank, reverse=True)
    for poem in ordered:
        key = norm(poem['fullText'])
        if key in by_exact:
            target = by_exact[key]
            target['isFamiliar'] = bool(target.get('isFamiliar') or poem.get('isFamiliar'))
            if 'editorPick' in target:
                target['editorPick'] = bool(target.get('editorPick') or poem.get('editorPick'))
            if not target.get('sourceURL') and poem.get('sourceURL'):
                target['sourceURL'] = poem['sourceURL']
            continue
        anchors = {key[:8], key[-8:], key[len(key) // 2 : len(key) // 2 + 8]}
        duplicate = None
        checked_ids = set()
        for anchor in anchors:
            for existing in by_anchor[anchor]:
                eid = existing['id']
                if eid in checked_ids:
                    continue
                checked_ids.add(eid)
                if difflib.SequenceMatcher(None, norm(existing['fullText']), key).ratio() >= 0.82:
                    duplicate = existing
                    break
            if duplicate is not None:
                break
        if duplicate is not None:
            duplicate['isFamiliar'] = bool(duplicate.get('isFamiliar') or poem.get('isFamiliar'))
            if 'editorPick' in duplicate:
                duplicate['editorPick'] = bool(duplicate.get('editorPick') or poem.get('editorPick'))
            if not duplicate.get('sourceURL') and poem.get('sourceURL'):
                duplicate['sourceURL'] = poem['sourceURL']
            continue
        by_exact[key] = poem
        for anchor in anchors:
            by_anchor[anchor].append(poem)
        kept.append(poem)
    return kept

def refresh_bundled():
    """Apply updated cleaning, deduplication, and excerpt rules in-place while preserving IDs."""
    poems = json.loads((RESOURCES / 'poems.json').read_text(encoding='utf-8'))
    existing_report = json.loads((RESOURCES / 'corpus-report.json').read_text(encoding='utf-8'))
    cleaned = []
    removed_ceremonial = 0
    removed_unknown = 0
    resegmented = 0

    for poem in poems:
        if poem.get('author') == '不详':
            removed_unknown += 1
            continue
        is_legacy = poem.get('sourceCollection') == '原版名篇'
        if not is_legacy and (CEREMONIAL.search(poem['fullText']) or CEREMONIAL.search(poem['title'])):
            removed_ceremonial += 1
            continue
        updated = dict(poem)
        updated['title'] = normalize_variants(clean_title(poem['title']))
        updated['fullText'] = normalize_variants(poem['fullText'])
        if is_legacy:
            updated['quote'] = normalize_variants(poem['quote'])
        else:
            new_quote, _, preferred = choose_quote(updated['author'], updated['fullText'])
            if new_quote:
                if new_quote != poem['quote']:
                    resegmented += 1
                updated['quote'] = new_quote
            else:
                updated['quote'] = normalize_variants(poem['quote'])
            if preferred:
                updated['editorPick'] = True
        cleaned.append(updated)

    deduped = deduplicate_poems(cleaned)
    # Preserve original ordering semantics: editor picks first, then author/title, legacy at end.
    legacy = [p for p in deduped if p.get('sourceCollection') == '原版名篇']
    non_legacy = [p for p in deduped if p.get('sourceCollection') != '原版名篇']
    legacy_order = {p['id']: i for i, p in enumerate(poems) if p.get('sourceCollection') == '原版名篇'}
    legacy.sort(key=lambda p: legacy_order.get(p['id'], 9999))
    non_legacy.sort(key=lambda p: (not bool(p.get('editorPick')), p['author'], p['title']))
    result = non_legacy + legacy

    if len(result) < 4000:
        raise RuntimeError(f'Too few works after refresh: {len(result)}')
    if len({p['id'] for p in result}) != len(result):
        raise RuntimeError('Duplicate IDs')
    for p in result:
        if norm(p['quote']) not in norm(p['fullText']):
            raise RuntimeError(f"Quote not in source: {p['id']}")

    (RESOURCES / 'poems.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    report = {
        'total': len(result),
        'authors': len({p['author'] for p in result}),
        'discovery': sum(not p.get('isFamiliar') for p in result),
        'classics': sum(bool(p.get('isFamiliar')) for p in result),
        'editorPicks': sum(bool(p.get('editorPick')) for p in result),
        'collections': dict(collections.Counter(p['sourceCollection'] for p in result)),
        'sources': existing_report.get('sources', []),
        'method': '名家词作按完整性、适合桌面摘句的长度和意象密度排序，近体诗按单联摘取并避免跨韵断尾；每位词人别集最多45篇，合集与纳兰词另计。',
    }
    (RESOURCES / 'corpus-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Refreshed {len(result)} works (resegmented={resegmented}, removed_ceremonial={removed_ceremonial}, removed_unknown={removed_unknown}, deduped={len(cleaned) - len(deduped)})')
    print(json.dumps({k: v for k, v in report.items() if k != 'sources'}, ensure_ascii=False, indent=2))

def main():
    import sys
    if '--refresh-bundled' in sys.argv:
        refresh_bundled()
        return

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
    all_candidates = list(legacy)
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

    deduped = deduplicate_poems(all_candidates)
    legacy_kept = [p for p in deduped if p.get('sourceCollection') == '原版名篇']
    others = [p for p in deduped if p.get('sourceCollection') != '原版名篇']

    by_author = collections.defaultdict(list)
    fixed = []
    for poem in others:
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
    result = selected + legacy_kept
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
        'method': '名家词作按完整性、适合桌面摘句的长度和意象密度排序，近体诗按单联摘取并避免跨韵断尾；每位词人别集最多45篇，合集与纳兰词另计。',
    }
    (RESOURCES / 'corpus-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({k:v for k,v in report.items() if k != 'sources'},ensure_ascii=False,indent=2))
    print('\nSample editorial matches:')
    for p in result[:30]: print(p['author'], p['title'], p['quote'])

if __name__ == '__main__': main()

