#!/usr/bin/env python3
"""Kaynak koddaki L("...") metinlerini toplar ve her Resources/<dil>.lproj
çevirisinde eksik/fazla anahtarları listeler.
Kullanım: python3 scripts/check-strings.py [--keys]"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
pat = re.compile(r'\bL\("((?:[^"\\]|\\.)*)"')
keys = []
for f in sorted((root / "Sources").rglob("*.swift")):
    for k in pat.findall(f.read_text()):
        if k not in keys:
            keys.append(k)
if "--keys" in sys.argv:
    print("\n".join(keys)); sys.exit(0)

spec = re.compile(r'%(?:(\d+)\$)?(l?[d@])')
def specs(text):
    """Biçim belirteçlerini konumlarıyla normalize eder: ['1:ld', '2:@']"""
    found = spec.findall(text)
    return sorted(f"{pos or i + 1}:{t}" for i, (pos, t) in enumerate(found))

entry = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', re.M)
ok = True
for lproj in sorted((root / "Resources").glob("*.lproj")):
    if lproj.name == "tr.lproj":
        continue  # anahtarlar zaten Türkçe
    have = dict(entry.findall((lproj / "Localizable.strings").read_text()))
    missing = [k for k in keys if k not in have]
    extra = [k for k in have if k not in keys]
    for k in missing: print(f"{lproj.name}: EKSİK  \"{k}\""); ok = False
    for k in extra: print(f"{lproj.name}: fazla  \"{k}\"")
    for k, v in have.items():
        if specs(k) != specs(v):
            print(f"{lproj.name}: biçim belirteci uyuşmuyor: \"{k}\" -> \"{v}\""); ok = False
print(f"{len(keys)} metin denetlendi." if ok else "Çeviriler eksik!")
sys.exit(0 if ok else 1)
