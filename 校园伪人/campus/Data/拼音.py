"""生成 Data/pinyin.json：学生卡姓名里每个汉字的拼音（学生卡查询按拼音、首字母搜用，archive_ui.gd 的 _pinyin）。
加了新名字、出现新字就重跑：python3 Data/拼音.py（要 pip install pypinyin）。
多音字取最常用的读法；当姓用时读音不一样的写在 SURNAME 里（只认名字第一个字）。
"""
import json
import pathlib

from pypinyin import lazy_pinyin

HERE = pathlib.Path(__file__).parent
SURNAME = {"曾": "zeng", "单": "shan", "解": "xie", "仇": "qiu", "朴": "piao", "区": "ou", "查": "zha", "乐": "yue", "覃": "qin", "缪": "miao"}

table = {}
for m in json.loads((HERE / "memes.json").read_text(encoding="utf-8")):
    for i, c in enumerate(str(m["name"])):
        if not ("一" <= c <= "鿿"):
            continue
        py = SURNAME[c] if i == 0 and c in SURNAME else lazy_pinyin(c)[0]
        table.setdefault(c, py)
(HERE / "pinyin.json").write_text(json.dumps(dict(sorted(table.items())), ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print(len(table), "个字")
