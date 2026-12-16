<p align="center"><img src="docs/icon.png" width="128" alt="Kesto ikonu"></p>

<h1 align="center">Kesto</h1>
<p align="center"><b>Mac için ücretsiz RAR, ZIP ve 7Z açıcı — açık kaynak, klasik görünümlü arşiv yöneticisi</b><br>
<i>Kesto</i>, Esperanto dilinde "sandık, kutu" demektir.<br>
RAR · ZIP · 7Z · TAR · GZ · XZ · BZ2 · CAB · ISO ve daha fazlası<br><br>
<a href="../../releases/latest"><b>⬇︎ Son sürümü indir</b></a> · <a href="#english">English</a></p>

---

Kesto, Windows'taki klasik arşiv programlarının alışık olduğunuz düzenini Mac'e getirir:
büyük düğmeli komut şeridi, adres çubuğu, sütunlu dosya listesi ve durum çubuğu.
Arşivlerin içinde klasör gezer gibi dolaşırsınız.

## Özellikler

- **Açma / çıkartma:** RAR (RAR4 ve RAR5), ZIP, 7Z, TAR, TAR.GZ, TAR.XZ, TAR.BZ2, CAB, ISO, LZH, CPIO, XAR…
- **Arşiv oluşturma:** ZIP, 7Z, TAR.GZ, TAR.XZ, TAR.BZ2, TAR — 6 sıkıştırma seviyesi
- **Şifreli ZIP** oluşturma (AES-256) ve şifreli ZIP / 7Z açma
- **Mevcut arşive ekleme ve arşivden silme** (ZIP, 7Z, TAR ailesi)
- **Test Et:** arşivdeki tüm dosyaları CRC/bütünlük hatalarına karşı denetler
- **Klasöre Çıkart:** tek tıkla arşivin yanına, arşiv adıyla bir klasöre çıkartma
  (sağ tık menüsünde ayrıca doğrudan **Buraya Çıkart**)
- **Sihirbaz:** yeni başlayanlar için adım adım çıkartma, arşiv oluşturma ve arşive ekleme;
  hedef varsayılan olarak Masaüstü, dosyalar arşiv adlı klasöre açılır
- **Çok parçalı RAR:** `ad.part1.rar, ad.part2.rar…` ve `ad.rar, ad.r00, ad.r01…` arşivleri tek seferde açılır
- Büyük arşivlerde hızlı: arşiv iki kez okunmaz, tek dosya görüntülerken gerisi okunmaz
- **27 dil:** dünyada en çok konuşulan 21 dil ve Türk dilleri (aşağıya bakın); sistem diline göre
  otomatik seçilir, **Ayarlar**'dan uygulama içinde değiştirilebilir
- **Ayarlar:** dil, varsayılan çıkartma hedefi (Masaüstü / arşivin klasörü), arşiv adlı klasör,
  varsayılan arşiv biçimi ve sıkıştırma seviyesi
- Arşiv içindeki dosyaya çift tıklayınca doğrudan açma
- Sürükle-bırak: dosyaları pencereye bırakın → arşivleyin; arşivi bırakın → açılsın
- **Türkçe dosya adı desteği:** Windows'ta oluşturulmuş (CP857) ZIP'lerdeki ş, ğ, ı, İ… doğru görünür;
  oluşturulan arşivlerde adlar Windows'ta da düzgün görünecek şekilde (NFC) yazılır
- `.DS_Store` / `._*` gibi macOS çöplerini arşive koymama seçeneği
- **Güvenli çıkartma:** `../`, sembolik bağlantı ve hard link saldırılarına karşı korumalı;
  internetten indirilen arşivlerden çıkan dosyalar macOS karantina işaretini taşır, yani içinden
  çıkan uygulamalar Gatekeeper denetiminden geçer. Arşivden çalıştırılabilir dosya açarken uyarır.
- **Finder sağ tık menüsü:** dosyalara sağ tıklayın → Hızlı İşlemler / Servisler →
  *Kesto: Buraya Çıkart*, *Kesto: Klasöre Çıkart*, *Kesto: Sıkıştır*
- **Akıllı çıkartma:** arşivde zaten tek bir klasör varsa iç içe `proje/proje` oluşturmaz
- İsteğe bağlı: başarıyla çıkartılan arşivi (tüm parçalarıyla) çöp sepetine taşıma
- **Eski ZIP dosya adları:** Kiril (CP866), Japonca, Çince, Korece, Arapça… kodlamaları; Ayarlar'dan seçilir
- **Varsayılan uygulama yap** düğmesi (Ayarlar → Finder) ve Dock simgesinde ilerleme yüzdesi
- Apple Silicon ve Intel için evrensel (Universal) uygulama, harici bağımlılık yok

> **RAR oluşturma hakkında:** RAR biçimi RARLAB'e aittir ve RAR arşivi *oluşturmak* yalnızca
> lisanslı `rar` aracıyla mümkündür. Kesto RAR arşivlerini **açar ve çıkartır**, ancak RAR oluşturmaz.
> Yeni arşivler için 7Z (en iyi sıkıştırma) ya da ZIP (en geniş uyumluluk) önerilir.

## Kurulum

1. [Releases](../../releases) sayfasından son `Kesto-x.y.z.dmg` dosyasını indirin.
2. DMG'yi açın, **Kesto**'yu **Uygulamalar** klasörüne sürükleyin.
3. İlk açılışta: uygulama Apple tarafından imzalanmadığı için macOS uyarı verebilir.
   **Sistem Ayarları → Gizlilik ve Güvenlik → "Yine de Aç"** deyin ya da Terminal'de:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Kesto.app
   ```

Arşiv dosyalarına sağ tıklayıp **Birlikte Aç → Kesto** diyebilirsiniz. Varsayılan yapmak için:
dosyaya sağ tık → **Bilgi Al → Birlikte aç: Kesto → Tümünü Değiştir**.

## Sık sorulan sorular

**Mac'te RAR dosyası nasıl açılır?**
Kesto'yu kurun, `.rar` dosyasına çift tıklayın (ya da sağ tık → **Birlikte Aç → Kesto**). İçeriği
klasör gibi gezebilir, **Buraya Çıkart** ya da **Klasöre Çıkart** ile tek tıkla açabilirsiniz.
Finder'da sağ tık → **Hızlı İşlemler → Kesto: Buraya Çıkart** da çalışır.

**WinRAR'ın Mac sürümü var mı? Kesto WinRAR alternatifi mi?**
WinRAR'ın grafik arayüzlü bir Mac sürümü yoktur. Kesto, WinRAR'a alışkın kullanıcılar için
benzer düzende (komut şeridi, adres çubuğu, dosya listesi, sihirbaz) **ücretsiz bir alternatiftir**.
Kesto, RARLAB ya da WinRAR ile bağlantılı değildir.

**Çok parçalı (part1.rar, part2.rar) arşivleri açabilir mi?**
Evet. `ad.part1.rar, ad.part2.rar…` ve `ad.rar, ad.r00, ad.r01…` arşivleri, hangi parçaya
tıklarsanız tıklayın tek seferde açılır.

**Şifreli RAR açılabilir mi?**
Şifreli ZIP ve 7Z açılabilir. Şifreli RAR, kullanılan libarchive kitaplığı tarafından henüz
desteklenmiyor.

**Kesto RAR oluşturabilir mi?**
Hayır. RAR biçimiyle arşiv oluşturmak yalnızca RARLAB'in lisanslı aracıyla mümkündür.
Kesto ZIP, 7Z ve TAR.GZ/XZ/BZ2 oluşturur.

**Ücretsiz mi? Reklam var mı?**
Tamamen ücretsiz, reklamsız ve açık kaynaklıdır (MIT lisansı). İnternete bağlanmaz, veri toplamaz.

**Hangi macOS sürümlerinde çalışır?**
macOS 14 Sonoma ve sonrası; Apple Silicon (M1, M2, M3, M4…) ve Intel Mac'lerde.

## Kısayollar

| Kısayol | Komut |
|---|---|
| ⌘O | Arşiv aç |
| ⌥⌘A | Arşive ekle |
| ⌥⌘E | Çıkart… |
| ⌥⌘X | Buraya çıkart (doğrudan) |
| ⇧⌥⌘X | Arşiv adlı klasöre çıkart (Klasöre Çıkart düğmesi) |
| ⌥⌘Z | Sihirbaz |
| ⌘, | Ayarlar |
| ⌥⌘K | Test et |
| ⌘I | Bilgi |
| ⌘↑ | Üst klasör |
| ↩ / çift tık | Aç / içine gir |
| ⌫ | Sil |

## Kaynaktan derleme

Gereksinimler: macOS 14+, Xcode 15+ (ya da Command Line Tools).

```bash
git clone https://github.com/hbrahimozdemir/Kesto.git
cd Kesto
./scripts/build-app.sh 1.0.0 --dmg   # build/Kesto.app ve build/Kesto-1.0.0.dmg
swift test                           # motor testleri
```

Geliştirirken hızlı çalıştırma: `swift run`

## Nasıl çalışır?

Kesto, macOS'in içinde zaten bulunan **libarchive** kütüphanesini (BSD lisanslı) doğrudan kullanır;
arayüz SwiftUI ile yazılmıştır. Harici bir program ya da indirilmesi gereken bileşen yoktur.

```
Sources/
  CArchive/        libarchive için C köprüsü (başlık bildirimleri)
  Kesto/
    ArchiveEngine.swift   listeleme, çıkartma, test, oluşturma, ekleme/silme
    BrowserModel.swift    gezinme, seçim, komutlar
    MainView.swift        komut şeridi, adres çubuğu, liste, durum çubuğu
    Sheets.swift          Ekle / Çıkart / Şifre / İlerleme / Bilgi pencereleri
    Wizard.swift          adım adım Sihirbaz
    Localization.swift    L("…") çeviri yardımcısı, uygulama içi dil seçimi
    SettingsView.swift    Ayarlar penceresi
    KestoApp.swift         uygulama girişi ve menüler
scripts/
  build-app.sh     .app + DMG oluşturma
  make-icon.swift  ikonu kodla çizer
  check-strings.py eksik çevirileri denetler
Resources/
  Info.plist, en.lproj/, tr.lproj/
Tests/             motor, RAR4/RAR5, çok parçalı ve güvenlik testleri
```

## Yol haritası

- [x] Finder sağ tık menüsü (Servisler / Hızlı İşlemler)
- [ ] Finder'da arşiv içeriği için Quick Look önizlemesi
- [ ] Sık kullanılan şifreleri Anahtar Zinciri'nde saklama
- [ ] Arşivden Finder'a sürükleyerek çıkartma
- [ ] Çok parçalı arşiv oluşturma (bölme)

Katkılarınızı bekliyoruz — issue açabilir ya da pull request gönderebilirsiniz.

## Diller

English · 简体中文 · Español · हिन्दी · العربية · Português (Brasil) · বাংলা · Русский · 日本語 ·
Deutsch · Français · Türkçe · 한국어 · Italiano · Tiếng Việt · Bahasa Indonesia · Polski ·
Українська · فارسی · ไทย · Nederlands · Azərbaycan · Oʻzbek · Қазақ · Кыргызча · Türkmen · Татар

Çeviriler yapay zekâ yardımıyla hazırlandı; ana dili bu dillerden biri olanların düzeltmelerini
memnuniyetle kabul ediyoruz.

## Yeni dil ekleme

Metinlerin anahtarı Türkçe metnin kendisidir. Yeni bir dil için `Resources/en.lproj` klasörünü
örneğin `Resources/de.lproj` olarak kopyalayın, sağ taraftaki metinleri çevirin ve
`Resources/Info.plist` içindeki `CFBundleLocalizations` listesine ve
`Sources/Kesto/Localization.swift` içindeki `AppLanguage.supported` listesine dil kodunu ekleyin.
Eksik çeviri olup olmadığını denetlemek için:

```bash
python3 scripts/check-strings.py
```

## Lisans

[MIT](LICENSE). libarchive BSD-2-Clause lisanslıdır ve macOS ile birlikte gelir.
"RAR" ve "WinRAR", sahiplerinin ticari markalarıdır; Kesto bu ürünlerle bağlantılı değildir.

---

<a id="english"></a>
### English

**Kesto** (Esperanto for "box, chest") is a **free RAR, ZIP and 7Z extractor for Mac** — an open-source
(MIT) archive manager with a classic, WinRAR-style interface (command strip, address bar, file list,
wizard), available in 27 languages.

- **Open RAR files on Mac:** RAR4 and RAR5, including multi-part `name.part1.rar` / `name.r00` archives,
  plus ZIP, 7Z, TAR, GZ, XZ, BZ2, CAB, ISO and more
- **Create** ZIP (with AES-256 encryption), 7Z and TAR.* archives; add to or delete from existing ones
- **Extract Here / Extract to Folder** in one click, or from the Finder right-click menu (Quick Actions)
- **Safe extraction:** protection against path-traversal and link attacks, Gatekeeper quarantine
  propagation, zip-bomb and disk-space limits
- Universal app for Apple Silicon and Intel, no third-party dependencies, no ads, no tracking

**Is there WinRAR for Mac?** WinRAR has no graphical Mac version. Kesto is a free **WinRAR alternative
for Mac** with a familiar layout. It is not affiliated with RARLAB or WinRAR, and it cannot *create* RAR
archives (that requires RARLAB's licensed tool); it opens and extracts them.

**Download:** [latest release](../../releases/latest) · **Build:** `./scripts/build-app.sh 1.0.0 --dmg`.
The UI follows the system language and can be changed in Settings; translation fixes are welcome — see `Resources/`.

<sub>Keywords: mac rar, rar for mac, open rar on mac, unrar mac, winrar mac, winrar alternative mac,
rar extractor, 7z mac, zip mac, archive utility, macOS archiver, RAR açma, Mac RAR açıcı.</sub>
