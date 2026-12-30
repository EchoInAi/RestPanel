#!/usr/bin/env python3
"""Check keys and format arguments before shipping either language."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parent.parent
def read_table(language):
    source = (root / 'resources' / f'{language}.lproj' / 'Localizable.strings').read_text()
    rows = re.findall(r'("(?:\\.|[^"\\])*")\s*=\s*("(?:\\.|[^"\\])*")\s*;', source)
    result = {json.loads(key): json.loads(value) for key, value in rows}
    assert len(result) == len(rows), f'Duplicate {language} keys'
    return result

en, zh = read_table('en'), read_table('zh-Hans')
assert en.keys() == zh.keys(), 'Language tables have different keys'
used = set()
for source in (root / 'Sources' / 'RestPanel').glob('*.swift'):
    for key in re.findall(r'\bL\(("(?:\\.|[^"\\])*")', source.read_text()):
        used.add(json.loads(key))
missing = used - en.keys()
assert not missing, f'Missing keys: {sorted(missing)}'
for key, value in en.items():
    assert key.count('%@') == value.count('%@'), f'Argument count differs: {key}'
    assert value, f'Empty English value: {key}'
    assert not re.search('[\u4e00-\u9fff]', value.replace('到点', '')), f'Untranslated English: {key}'
print(f'PASS {len(en)} bilingual keys, {len(used)} literal lookups and format arguments')
