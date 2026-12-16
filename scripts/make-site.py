#!/usr/bin/env python3
"""Builds the GitHub Pages site (docs/index.html and docs/tr/index.html) from one template.

Usage: python3 scripts/make-site.py
"""
import html, json, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = "https://hbrahimozdemir.github.io/unpackfox/"
REPO = "https://github.com/hbrahimozdemir/unpackfox"
DOWNLOAD = REPO + "/releases/latest"
VERSION = "1.2.0"

T = {
    "en": dict(
        lang="en", path="", other="tr/", other_label="Türkçe",
        title="UnpackFox — Free RAR Extractor for Mac (WinRAR alternative)",
        desc="UnpackFox is a free, open-source RAR, ZIP and 7Z extractor for macOS with a classic "
             "archiver interface, a step-by-step wizard and 28 languages. A free alternative to WinRAR. No ads, no tracking.",
        h1="Open RAR files on your Mac",
        lead="UnpackFox is a free, open-source archive manager for macOS. Extract RAR, ZIP and 7Z, "
             "create ZIP and 7Z, and browse inside archives like folders — with the classic layout "
             "you know from WinRAR.",
        download=f"Download for Mac · v{VERSION}", source="View on GitHub",
        req="Free · macOS 14 or later · Apple Silicon & Intel · 3 MB",
        shot="docs/screenshots/unpackfox-en.gif", shot_alt="UnpackFox browsing a RAR archive",
        feat_title="Everything you need from an archiver",
        features=[
            ("📦", "RAR, ZIP, 7Z and more", "RAR4 and RAR5, ZIP, 7Z, TAR, GZ, XZ, BZ2, CAB, ISO… including multi-part RAR archives."),
            ("🪄", "Wizard", "Extract in three clicks: the Desktop is chosen for you and files go into a folder named after the archive."),
            ("🖱️", "Finder integration", "Right-click → Extract Here, Extract to Folder or Compress. Press Space for a Quick Look preview."),
            ("🧩", "Create and split", "Create ZIP and 7Z archives, encrypted ZIP (AES-256) and split archives (100 MB, 700 MB, 4 GB…)."),
            ("📂", "Drag out to Finder", "Drag any file or folder out of an archive onto the Desktop or a Finder window to extract just that."),
            ("🌍", "28 languages", "English, Türkçe, 中文, Español, हिन्दी, العربية, Русский, 日本語, Deutsch, Français and more."),
        ],
        faq_title="Questions",
        faq=[
            ("How do I open a RAR file on a Mac?",
             "Install UnpackFox and double-click the .rar file. Browse its contents like a folder, then click "
             "Extract to Folder or Extract Here. You can also right-click it in Finder → Quick Actions → UnpackFox: Extract Here."),
            ("Is there WinRAR for Mac?",
             "WinRAR has no graphical Mac version. UnpackFox is a free WinRAR alternative for Mac with a similar layout: "
             "command strip, address bar, file list and wizard. It is not affiliated with RARLAB or WinRAR."),
            ("Can it open multi-part RAR files (part1.rar, part2.rar)?",
             "Yes. name.part1.rar, name.part2.rar… and name.rar, name.r00, name.r01… open in one go, whichever part you click."),
            ("Is UnpackFox really free?",
             "Yes. It is open source under the MIT license, has no ads, never connects to the internet and collects no data."),
            ("Can UnpackFox create RAR files?",
             "No. Creating RAR archives requires RARLAB's licensed tool. UnpackFox creates ZIP, 7Z and TAR archives."),
            ("macOS says the app can't be opened. What do I do?",
             "UnpackFox is not notarized by Apple yet. Right-click UnpackFox in Applications and choose Open, then confirm once."),
        ],
        footer="UnpackFox is free and open-source software (MIT). RAR and WinRAR are trademarks of their respective owners; "
               "UnpackFox is not affiliated with or endorsed by them. Mac and macOS are trademarks of Apple Inc.",
    ),
    "tr": dict(
        lang="tr", path="tr/", other="../", other_label="English",
        title="UnpackFox — Mac için ücretsiz RAR açıcı (WinRAR alternatifi)",
        desc="UnpackFox, Mac için ücretsiz ve açık kaynak RAR, ZIP ve 7Z açıcıdır. Klasik arşiv arayüzü, "
             "adım adım sihirbaz ve 28 dil. WinRAR'a ücretsiz bir alternatif. Reklam yok, veri toplamaz.",
        h1="Mac'te RAR dosyalarını açın",
        lead="UnpackFox, macOS için ücretsiz ve açık kaynak bir arşiv yöneticisidir. RAR, ZIP ve 7Z açar; "
             "ZIP ve 7Z oluşturur; arşivlerin içinde klasör gezer gibi dolaşırsınız — WinRAR'dan "
             "alışık olduğunuz klasik düzenle.",
        download=f"Mac için indir · v{VERSION}", source="GitHub'da incele",
        req="Ücretsiz · macOS 14 ve sonrası · Apple Silicon ve Intel · 3 MB",
        shot="docs/screenshots/unpackfox-tr.gif", shot_alt="UnpackFox ile RAR arşivinin içi",
        feat_title="Bir arşiv programından beklediğiniz her şey",
        features=[
            ("📦", "RAR, ZIP, 7Z ve fazlası", "RAR4 ve RAR5, ZIP, 7Z, TAR, GZ, XZ, BZ2, CAB, ISO… çok parçalı RAR arşivleri dahil."),
            ("🪄", "Sihirbaz", "Üç tıkla çıkartın: hedef olarak Masaüstü seçili gelir, dosyalar arşiv adında bir klasöre çıkar."),
            ("🖱️", "Finder ile uyumlu", "Sağ tık → Buraya Çıkart, Klasöre Çıkart ya da Sıkıştır. Boşluk tuşuyla Quick Look önizlemesi."),
            ("🧩", "Oluşturma ve bölme", "ZIP ve 7Z oluşturma, şifreli ZIP (AES-256) ve parçalı arşiv (100 MB, 700 MB, 4 GB…)."),
            ("📂", "Finder'a sürükle", "Arşivdeki bir dosyayı ya da klasörü Masaüstü'ne veya bir Finder penceresine sürükleyin, yalnızca o çıkartılsın."),
            ("🌍", "28 dil", "Türkçe, English, Azərbaycanca, Oʻzbekcha, Қазақша, 中文, Español, العربية, Русский ve daha fazlası."),
        ],
        faq_title="Sık sorulan sorular",
        faq=[
            ("Mac'te RAR dosyası nasıl açılır?",
             "UnpackFox'u kurun ve .rar dosyasına çift tıklayın. İçini klasör gibi gezin, sonra Klasöre Çıkart ya da "
             "Buraya Çıkart'a basın. Finder'da sağ tık → Hızlı İşlemler → UnpackFox: Buraya Çıkart da olur."),
            ("WinRAR'ın Mac sürümü var mı?",
             "WinRAR'ın grafik arayüzlü bir Mac sürümü yok. UnpackFox, benzer düzene sahip ücretsiz bir WinRAR "
             "alternatifidir: komut şeridi, adres çubuğu, dosya listesi ve sihirbaz. RARLAB veya WinRAR ile bağlantısı yoktur."),
            ("Çok parçalı RAR (part1.rar, part2.rar) açılır mı?",
             "Evet. ad.part1.rar, ad.part2.rar… ve ad.rar, ad.r00, ad.r01… arşivleri hangi parçaya tıklarsanız tıklayın tek seferde açılır."),
            ("UnpackFox gerçekten ücretsiz mi?",
             "Evet. MIT lisanslı açık kaynak yazılımdır; reklam yok, internete bağlanmaz ve veri toplamaz."),
            ("UnpackFox RAR dosyası oluşturabilir mi?",
             "Hayır. RAR oluşturmak RARLAB'in lisanslı aracını gerektirir. UnpackFox ZIP, 7Z ve TAR arşivleri oluşturur."),
            ("macOS uygulamanın açılamadığını söylüyor, ne yapmalıyım?",
             "UnpackFox henüz Apple onaylı (notarized) değil. Uygulamalar klasöründe UnpackFox'a sağ tıklayıp Aç deyin ve bir kez onaylayın."),
        ],
        footer="UnpackFox ücretsiz ve açık kaynak bir yazılımdır (MIT). RAR ve WinRAR, sahiplerinin ticari markalarıdır; "
               "UnpackFox onlarla bağlantılı değildir ve onlar tarafından desteklenmez. Mac ve macOS, Apple Inc.'in ticari markalarıdır.",
    ),
}

CSS = """
:root{--bg:#faf8ff;--fg:#1d1530;--muted:#5d5475;--card:#fff;--line:#e8e2f5;--accent:#7a3cf0;--accent2:#ee5aa8}
@media (prefers-color-scheme:dark){:root{--bg:#120d1c;--fg:#f2eefb;--muted:#a89dc2;--card:#1c1529;--line:#2d2440}}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}
body{margin:0;font:17px/1.6 -apple-system,BlinkMacSystemFont,"SF Pro Text","Segoe UI",Roboto,sans-serif;background:var(--bg);color:var(--fg)}
a{color:var(--accent)}
.wrap{max-width:1040px;margin:0 auto;padding:0 24px}
nav{display:flex;align-items:center;justify-content:space-between;padding:18px 0}
nav .brand{display:flex;align-items:center;gap:10px;font-weight:700;font-size:19px;color:var(--fg);text-decoration:none}
nav .brand img{width:34px;height:34px}
nav .links a{margin-left:18px;color:var(--muted);text-decoration:none;font-size:15px}
.hero{text-align:center;padding:40px 0 24px}
.hero img.icon{width:148px;height:148px;filter:drop-shadow(0 14px 28px rgba(122,60,240,.35))}
h1{font-size:clamp(34px,6vw,56px);line-height:1.08;margin:18px 0 14px;letter-spacing:-.02em}
.lead{max-width:680px;margin:0 auto;color:var(--muted);font-size:19px}
.cta{display:flex;gap:12px;justify-content:center;flex-wrap:wrap;margin:28px 0 10px}
.btn{display:inline-block;padding:14px 24px;border-radius:14px;font-weight:650;text-decoration:none;font-size:17px}
.btn.primary{color:#fff;background:linear-gradient(135deg,var(--accent2),var(--accent));box-shadow:0 8px 22px rgba(122,60,240,.35)}
.btn.ghost{color:var(--fg);background:var(--card);border:1px solid var(--line)}
.req{color:var(--muted);font-size:14px}
.shot{margin:36px auto 0;max-width:900px}
.shot img{width:100%;border-radius:16px;box-shadow:0 24px 60px rgba(40,10,90,.25);display:block}
h2{font-size:30px;text-align:center;margin:72px 0 28px;letter-spacing:-.01em}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:18px}
.card{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:22px}
.card .e{font-size:28px}.card h3{margin:8px 0 6px;font-size:19px}.card p{margin:0;color:var(--muted);font-size:15.5px}
details{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px 20px;margin:10px auto;max-width:780px}
summary{font-weight:650;cursor:pointer}details p{color:var(--muted);margin:10px 0 0}
footer{color:var(--muted);font-size:13.5px;text-align:center;padding:64px 0 40px}
"""


def page(t):
    base = "../" if t["path"] else ""
    url = SITE + t["path"]
    feats = "\n".join(
        f'<div class="card"><div class="e">{e}</div><h3>{html.escape(h)}</h3><p>{html.escape(p)}</p></div>'
        for e, h, p in t["features"])
    faqs = "\n".join(
        f"<details><summary>{html.escape(q)}</summary><p>{html.escape(a)}</p></details>" for q, a in t["faq"])
    ld = [
        {"@context": "https://schema.org", "@type": "SoftwareApplication", "name": "UnpackFox",
         "operatingSystem": "macOS 14+", "applicationCategory": "UtilitiesApplication",
         "softwareVersion": VERSION, "description": t["desc"], "url": url, "downloadUrl": DOWNLOAD,
         "image": SITE + "icon-512.png", "license": "https://opensource.org/licenses/MIT",
         "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"}},
        {"@context": "https://schema.org", "@type": "FAQPage",
         "mainEntity": [{"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": a}}
                        for q, a in t["faq"]]},
    ]
    alt_tr, alt_en = SITE + "tr/", SITE
    return f"""<!DOCTYPE html>
<html lang="{t['lang']}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{html.escape(t['title'])}</title>
<meta name="description" content="{html.escape(t['desc'])}">
<link rel="canonical" href="{url}">
<link rel="alternate" hreflang="en" href="{alt_en}">
<link rel="alternate" hreflang="tr" href="{alt_tr}">
<link rel="alternate" hreflang="x-default" href="{alt_en}">
<link rel="icon" href="{base}icon-512.png">
<meta property="og:type" content="website">
<meta property="og:title" content="{html.escape(t['title'])}">
<meta property="og:description" content="{html.escape(t['desc'])}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{SITE}icon-512.png">
<meta name="twitter:card" content="summary">
<script type="application/ld+json">{json.dumps(ld, ensure_ascii=False)}</script>
<style>{CSS}</style>
</head>
<body>
<div class="wrap">
<nav>
  <a class="brand" href="{base or './'}"><img src="{base}icon-512.png" alt="">UnpackFox</a>
  <div class="links"><a href="{t['other']}" hreflang="{'tr' if t['lang']=='en' else 'en'}">{t['other_label']}</a><a href="{REPO}">GitHub</a></div>
</nav>
<header class="hero">
  <img class="icon" src="{base}icon-512.png" alt="UnpackFox icon" width="148" height="148">
  <h1>{html.escape(t['h1'])}</h1>
  <p class="lead">{html.escape(t['lead'])}</p>
  <div class="cta">
    <a class="btn primary" href="{DOWNLOAD}">⬇︎ {html.escape(t['download'])}</a>
    <a class="btn ghost" href="{REPO}">{html.escape(t['source'])}</a>
  </div>
  <div class="req">{html.escape(t['req'])}</div>
  <div class="shot"><img src="{base}{t['shot'].removeprefix('docs/')}" alt="{html.escape(t['shot_alt'])}" loading="lazy"></div>
</header>
<main>
<h2>{html.escape(t['feat_title'])}</h2>
<div class="grid">
{feats}
</div>
<h2>{html.escape(t['faq_title'])}</h2>
{faqs}
</main>
<footer>{html.escape(t['footer'])}<br><a href="{REPO}">{REPO.removeprefix('https://')}</a></footer>
</div>
</body>
</html>
"""


for key, t in T.items():
    out = ROOT / "docs" / t["path"] / "index.html"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(page(t), encoding="utf-8")
    print("✓", out.relative_to(ROOT))

(ROOT / "docs" / "robots.txt").write_text(f"User-agent: *\nAllow: /\nSitemap: {SITE}sitemap.xml\n")
(ROOT / "docs" / "sitemap.xml").write_text(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    f"  <url><loc>{SITE}</loc></url>\n  <url><loc>{SITE}tr/</loc></url>\n</urlset>\n")
(ROOT / "docs" / ".nojekyll").write_text("")
print("✓ docs/robots.txt, docs/sitemap.xml")
