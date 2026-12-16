<p align="center"><img src="docs/icon.png" width="128" alt="UnpackFox ikonu"></p>

<h1 align="center">UnpackFox</h1>
<p align="center"><b>Mac için ücretsiz RAR, ZIP ve 7Z açıcı — açık kaynak, klasik görünümlü arşiv yöneticisi</b><br>
RAR · ZIP · 7Z · TAR · GZ · XZ · BZ2 · CAB · ISO ve daha fazlası<br><br>
<a href="../../releases/latest"><b>⬇︎ UnpackFox 1.2.2’yi indir</b></a> · <a href="https://hbrahimozdemir.github.io/unpackfox/tr/">Web sitesi</a> · <a href="CHANGELOG.md">Yenilikler</a> · <a href="README.md">English</a></p>

---

UnpackFox, Windows'taki klasik arşiv programlarının alışık olduğunuz düzenini Mac'e getirir:
büyük düğmeli komut şeridi, adres çubuğu, sütunlu dosya listesi ve durum çubuğu.
Arşivlerin içinde klasör gezer gibi dolaşırsınız.

> UnpackFox, 1.2.0 sürümünden önce **Kesto** adını taşıyordu. Projenin eski bağlantıları buraya yönlenir.


<p align="center"><img src="docs/screenshots/unpackfox-tr.gif" width="760" alt="UnpackFox: RAR arşivinde gezinme, Sihirbaz ve Ayarlar"></p>

<table>
<tr><td><img src="docs/screenshots/tr-2-archive.png" alt="RAR arşivinin içinde gezinme"></td>
<td><img src="docs/screenshots/tr-3-wizard.png" alt="Sihirbaz: arşiv adıyla klasöre Masaüstü'ne çıkartma"></td></tr>
<tr><td align="center"><sub>RAR arşivinin içinde klasör gibi gezinin</sub></td>
<td align="center"><sub>Sihirbaz: varsayılan hedef Masaüstü, tek tıkla çıkartma</sub></td></tr>
</table>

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
- **Parçalı arşiv:** 7Z, ZIP ya da TAR arşivlerini parçalara bölerek oluşturun (100 MB, 700 MB, 1 GB, 4 GB,
  4,7 GB): `ad.7z.001, ad.7z.002…`, 7-Zip ve WinRAR'ın kullandığı biçim; UnpackFox hangi parçadan olursa açar
- **Quick Look:** Finder'da arşivi seçip boşluk tuşuna basın, açmadan içindeki dosyaları görün
- **Sürükle-bırak ile çıkartma:** arşivdeki dosyaları doğrudan Finder'a ya da başka bir uygulamaya sürükleyin
- **Anahtar Zinciri:** isterseniz arşiv şifreleri macOS Anahtar Zinciri'ne kaydedilir, bir daha sorulmaz
- Büyük arşivlerde hızlı: arşiv iki kez okunmaz, tek dosya görüntülerken gerisi okunmaz
- **28 dil:** dünyada en çok konuşulan 21 dil, Geleneksel Çince ve Türk dilleri (aşağıya bakın); sistem diline göre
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
  *UnpackFox: Buraya Çıkart*, *UnpackFox: Klasöre Çıkart*, *UnpackFox: Sıkıştır*
- **Akıllı çıkartma:** arşivde zaten tek bir klasör varsa iç içe `proje/proje` oluşturmaz
- İsteğe bağlı: başarıyla çıkartılan arşivi (tüm parçalarıyla) çöp sepetine taşıma
- **Eski ZIP dosya adları:** Kiril (CP866), Japonca, Çince, Korece, Arapça… kodlamaları; Ayarlar'dan seçilir
- **Varsayılan uygulama yap** düğmesi (Ayarlar → Finder) ve Dock simgesinde ilerleme yüzdesi
- Apple Silicon ve Intel için evrensel (Universal) uygulama, harici bağımlılık yok

> **RAR oluşturma hakkında:** RAR biçimi RARLAB'e aittir ve RAR arşivi *oluşturmak* yalnızca
> lisanslı `rar` aracıyla mümkündür. UnpackFox RAR arşivlerini **açar ve çıkartır**, ancak RAR oluşturmaz.
> Yeni arşivler için 7Z (en iyi sıkıştırma) ya da ZIP (en geniş uyumluluk) önerilir.

## Kurulum

1. [Releases](../../releases) sayfasından son `UnpackFox-x.y.z.dmg` dosyasını indirin.
2. DMG'yi açın, **UnpackFox**'yu **Uygulamalar** klasörüne sürükleyin.
3. İlk açılışta: uygulama Apple tarafından imzalanmadığı için macOS uyarı verebilir.
   **Sistem Ayarları → Gizlilik ve Güvenlik → "Yine de Aç"** deyin ya da Terminal'de:
   ```bash
   xattr -dr com.apple.quarantine /Applications/UnpackFox.app
   ```

Arşiv dosyalarına sağ tıklayıp **Birlikte Aç → UnpackFox** diyebilirsiniz. Varsayılan yapmak için:
dosyaya sağ tık → **Bilgi Al → Birlikte aç: UnpackFox → Tümünü Değiştir**.

## Sık sorulan sorular

**Mac'te RAR dosyası nasıl açılır?**
UnpackFox'yu kurun, `.rar` dosyasına çift tıklayın (ya da sağ tık → **Birlikte Aç → UnpackFox**). İçeriği
klasör gibi gezebilir, **Buraya Çıkart** ya da **Klasöre Çıkart** ile tek tıkla açabilirsiniz.
Finder'da sağ tık → **Hızlı İşlemler → UnpackFox: Buraya Çıkart** da çalışır.

**WinRAR'ın Mac sürümü var mı? UnpackFox WinRAR alternatifi mi?**
WinRAR'ın grafik arayüzlü bir Mac sürümü yoktur. UnpackFox, klasik arşiv düzenine (komut şeridi,
adres çubuğu, dosya listesi, sihirbaz) sahip, **WinRAR'a ücretsiz bir alternatiftir**.
UnpackFox, RARLAB ya da WinRAR ile bağlantılı değildir ve onlar tarafından desteklenmez.

**Çok parçalı (part1.rar, part2.rar) arşivleri açabilir mi?**
Evet. `ad.part1.rar, ad.part2.rar…` ve `ad.rar, ad.r00, ad.r01…` arşivleri, hangi parçaya
tıklarsanız tıklayın tek seferde açılır.

**Şifreli RAR açılabilir mi?**
Şifreli ZIP ve 7Z açılabilir. Şifreli RAR, kullanılan libarchive kitaplığı tarafından henüz
desteklenmiyor.

**UnpackFox RAR oluşturabilir mi?**
Hayır. RAR biçimiyle arşiv oluşturmak yalnızca RARLAB'in lisanslı aracıyla mümkündür.
UnpackFox ZIP, 7Z ve TAR.GZ/XZ/BZ2 oluşturur.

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
git clone https://github.com/hbrahimozdemir/unpackfox.git
cd UnpackFox
./scripts/build-app.sh 1.2.2 --dmg   # build/UnpackFox.app ve build/UnpackFox-1.2.2.dmg
swift test                           # motor testleri
```

Geliştirirken hızlı çalıştırma: `swift run`

## Nasıl çalışır?

UnpackFox, macOS'in içinde zaten bulunan **libarchive** kütüphanesini (BSD lisanslı) doğrudan kullanır;
arayüz SwiftUI ile yazılmıştır. Harici bir program ya da indirilmesi gereken bileşen yoktur.

```
Sources/
  CArchive/        libarchive için C köprüsü (başlık bildirimleri)
  UnpackFox/
    ArchiveEngine.swift   listeleme, çıkartma, test, oluşturma, ekleme/silme
    BrowserModel.swift    gezinme, seçim, komutlar
    MainView.swift        komut şeridi, adres çubuğu, liste, durum çubuğu
    Sheets.swift          Ekle / Çıkart / Şifre / İlerleme / Bilgi pencereleri
    Wizard.swift          adım adım Sihirbaz
    Localization.swift    L("…") çeviri yardımcısı, uygulama içi dil seçimi
    SettingsView.swift    Ayarlar penceresi
    LegacyEncoding.swift  eski ZIP dosya adı kodlamaları
    UnpackFoxApp.swift        uygulama girişi, menüler, Finder servisleri
    PasswordStore.swift   arşiv şifrelerini Anahtar Zinciri'nde saklama
  UnpackFoxQuickLook/
    PreviewProvider.swift Quick Look eklentisi: Finder'da arşiv içeriğini listeler
scripts/
  build-app.sh     .app + DMG oluşturma
  check-strings.py eksik çevirileri denetler
  make-icon.swift  yedek ikon çizimi (AppIcon.png yoksa)
  publish-github.sh GitHub deposu ayarları
Resources/
  Info.plist, AppIcon.png, 28 dil için <kod>.lproj/
Tests/             motor, RAR4/RAR5, çok parçalı ve güvenlik testleri
```

## Katkıda bulunma

Katkılarınızı bekliyoruz — issue açabilir ya da pull request gönderebilirsiniz.

## Diller

English · 简体中文 · 繁體中文 · Español · हिन्दी · العربية · Português (Brasil) · বাংলা · Русский · 日本語 ·
Deutsch · Français · Türkçe · 한국어 · Italiano · Tiếng Việt · Bahasa Indonesia · Polski ·
Українська · فارسی · ไทย · Nederlands · Azərbaycan · Oʻzbek · Қазақ · Кыргызча · Türkmen · Татар

Çeviriler yapay zekâ yardımıyla hazırlandı; ana dili bu dillerden biri olanların düzeltmelerini
memnuniyetle kabul ediyoruz.

## Yeni dil ekleme

Metinlerin anahtarı Türkçe metnin kendisidir. Yeni bir dil için `Resources/en.lproj` klasörünü
örneğin `Resources/de.lproj` olarak kopyalayın, sağ taraftaki metinleri çevirin ve
`Resources/Info.plist` içindeki `CFBundleLocalizations` listesine ve
`Sources/UnpackFox/Localization.swift` içindeki `AppLanguage.supported` listesine dil kodunu ekleyin.
Eksik çeviri olup olmadığını denetlemek için:

```bash
python3 scripts/check-strings.py
```

## Lisans

[MIT](LICENSE). libarchive BSD-2-Clause lisanslıdır ve macOS ile birlikte gelir.
"RAR" ve "WinRAR", sahiplerinin ticari markalarıdır; UnpackFox bu ürünlerle bağlantılı değildir ve
onlar tarafından desteklenmez. Mac ve macOS, Apple Inc.'in ticari markalarıdır.

---
