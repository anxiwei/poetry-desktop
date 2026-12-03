import json
import unittest
from pathlib import Path

from Scripts.prepare_corpus import choose_quote, clean_title, join_refrains, normalize_variants


MIDNIGHT_MOON_TEXT = (
    '三更月。\n中庭恰照梨花雪。\n梨花雪。\n不胜凄断，杜鹃啼血。\n'
    '王孙何许音尘绝。\n柔桑陌上吞声别。\n吞声别。\n陇头流水，替人呜咽。'
)
MIDNIGHT_MOON_QUOTE = '三更月，中庭恰照梨花雪。梨花雪，不胜凄断，杜鹃啼血。'


class ExcerptTests(unittest.TestCase):
    def test_qin_e_refrain_keeps_its_continuation(self):
        quote, _, _ = choose_quote('贺铸', MIDNIGHT_MOON_TEXT)
        self.assertEqual(quote, MIDNIGHT_MOON_QUOTE)

    def test_repeated_short_lines_stay_together(self):
        sentences = ['只恐学行云，去作阳台春晓。', '春晓。', '春晓。', '满院绿阳芳草。']
        self.assertEqual(join_refrains(sentences), [sentences[0], '春晓，春晓，满院绿阳芳草。'])

    def test_fix_prefers_extending_the_existing_excerpt(self):
        poem = (
            '恨君不似江楼月，南北东西。\n只有相随无别离。\n'
            '恨君却似江楼月，暂满还亏。\n暂满还亏。\n待得团团是几时。'
        )
        quote, _, _ = choose_quote('吕本中', poem)
        self.assertEqual(quote, '恨君却似江楼月，暂满还亏。暂满还亏，待得团团是几时。')

    def test_independent_short_sentence_keeps_its_punctuation(self):
        sentences = ['春归了。', '远山夕照槿花开。']
        self.assertEqual(join_refrains(sentences), sentences)

    def test_bundled_excerpt_uses_reading_punctuation(self):
        resources = Path(__file__).resolve().parents[1] / 'Resources'
        poems = json.loads((resources / 'poems.json').read_text(encoding='utf-8'))
        poem = next(poem for poem in poems if poem['id'] == 'corpus-a1e53bdb7d6d25451c')
        self.assertEqual(poem['quote'], MIDNIGHT_MOON_QUOTE)

    def test_regular_quatrain_picks_single_couplet(self):
        quatrain = '纱窗日落渐黄昏，金屋无人见泪痕。\n寂寞空庭春欲晚，梨花满地不开门。'
        quote, _, _ = choose_quote('刘方平', quatrain)
        self.assertEqual(len(quote), 16)

    def test_avoids_dragging_short_next_stanza_stub(self):
        ci = '山蹊小路归来晚，暮雪缤纷。\n尊酒殷勤。\n小阁重帘暖胜春。'
        quote, _, _ = choose_quote('叶梦得', ci)
        self.assertEqual(quote, '山蹊小路归来晚，暮雪缤纷。')

    def test_cleans_yuefu_title_and_variants(self):
        self.assertEqual(clean_title('杂曲歌辞 清平调 三'), '清平调 三')
        self.assertEqual(normalize_variants('江月西沈，岭猨翦灯，春深鏁二乔。'), '江月西沉，岭猿剪灯，春深锁二乔。')


if __name__ == '__main__':
    unittest.main()
