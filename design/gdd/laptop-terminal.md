# Laptop Terminali (Mesajlar ve Görevler)

> **Status**: Draft (Designed)
> **Layer**: Feature
> **Owner**: ux-designer / ui-programmer
> **Related**: `mission-system.md`, `design/narrative/laptop-messages.md`, `on-foot-controller.md`, `game-flow.md`

## Overview

Hangardaki laptop oyunun tek menüsüdür. İki sekmesi vardır: **Mesajlar**
(patronun ve görev sisteminin mesajları; hikâye buradan anlatılır) ve
**Görevler** (görev listesi, ayrıntı, kabul düğmesi). Arayüz dünya ile aynı
piksel ızgarasında, 480×270 çözünürlükte çizilir ve 4× büyütülür. Aynı arayüz
laptopun 3B ekranında da görünür. Önerilen dosyalar: `laptop.gd` +
`laptop_ui.tscn`.

## Player Fantasy

Şirketin eski, biraz yorgun ama güvenilir bilgisayarı. Yeşil-siyah ekran,
yanıp sönen "yeni mesaj" LED'i, patronun kısa ve sıcak mesajları. Görev almak
bir menüye girmek gibi değil, işe gelince e-postanı açmak gibi hissettirir.

## Detailed Rules

### Açılma ve kapanma

1. Oyuncu laptopa bakıp `interact` yapar (`on-foot-controller.md`).
2. Oyuncu hareketi durur, durum `LAPTOP` olur.
3. Kamera mevcut konumundan **laptop görüş noktasına** 0.45 s'de (ease in-out) kayar: konum ekran merkezinin 0.55 m önü (−Z yönünde) ve 0.05 m yukarısı, bakış ekran merkezine.
4. Kayma bitince arayüz tam ekran görünür (0.15 s fade-in), fare görünür olur (`MOUSE_MODE_VISIBLE`).
5. Açılışta seçili sekme: okunmamış mesaj varsa **Mesajlar** ve en yeni okunmamış mesaj seçili; yoksa **Görevler** ve ilk açık (AVAILABLE) görev seçili.
6. Kapatma: ESC, sağ üstteki `[X]` veya görev kabul edildikten 1.2 s sonra otomatik. Arayüz 0.1 s'de söner, kamera 0.35 s'de oyuncunun gözüne geri kayar, fare yakalanır, durum `HANGAR_WALK`.

Laptop açıkken ESC fareyi bırakmaz, laptopu kapatır.

### Görüntüleme yöntemi (öneri)

Arayüz bir `SubViewport` (boyut = `LOW_RES`, yani 480×270) içinde tek bir
Control sahnesidir. Bu viewport'un dokusu:
- laptop mesh'inin ekran yüzeyinde kullanılır (unshaded, nearest filtre); uzaktan da gerçek içerik görünür;
- laptop açıkken tam ekran gösterilir (dünya pipeline'ıyla aynı 4× tam sayı büyütme).

Açıkken fare girdisi bu viewport'a koordinatlar `PIXEL_SCALE`'e bölünerek
iletilir (`SubViewport.push_input`). Böylece arayüz her zaman dünya ile aynı
piksel bloklarındadır ve `PIXEL_SCALE` değişince birlikte değişir.

### Yerleşim (480×270 piksel uzayı)

| Bölge | Dikdörtgen (x, y, g, y) | İçerik |
|---|---|---|
| Üst çubuk | (0, 0, 480, 12) | Sol: `KUZGUN HAVA · PİLOT TERMİNALİ`. Sağ: `[X]` (12×12 tıklanabilir) |
| Sekmeler | (4, 14, 472, 12) | `[1] MESAJLAR (n)` 96 px, `[2] GÖREVLER` 96 px; aktif sekme ters renk. `n` = okunmamış sayısı, 0 ise gösterilmez |
| Liste | (4, 30, 160, 224) | Seçilebilir satırlar, gerekirse kaydırma (fare tekerleği, 1 satır/adım) |
| Ayrıntı | (170, 30, 306, 224) | Seçili mesaj ya da görev |
| Alt çubuk | (0, 258, 480, 12) | `Tık: seç · 1/2: sekme · ↑↓: liste · Enter: kabul · ESC: kapat` |

### Renkler

| Rol | Renk |
|---|---|
| Arka plan | #0E1A14 |
| Ana metin | #B8F5C8 |
| Vurgu (başlık, seçili satır çerçevesi, düğme) | #F2C14E |
| Okunmamış noktası / uyarı | #FF6B4A |
| Pasif / kilitli | #4F6B5A |
| Tamamlandı işareti | #6BE38A |
| Ayırıcı çizgiler | #2A4A36 |

### Font

- Bitmap pixel font, glif 5×7 px, hücre 6×10 px (satır yüksekliği 10 px). Antialias kapalı.
- **Türkçe karakterler zorunlu:** ç Ç ğ Ğ ı İ ö Ö ş Ş ü Ü, ayrıca ° · ● ▶ ✓ ↑ ↓ ve kilit ikonu (8×8 özel glif).
- Ayrıntı panelinde satır başına en fazla 51 karakter (306 / 6); metin kelime sınırında kaydırılır.
- Aynı font yürüme istemlerinde ve HUD'daki görev metinlerinde de kullanılır.

### Mesajlar sekmesi

- Liste satırı 20 px (2 satır metin): 1. satır gönderen (vurgu rengi) + sağda gün etiketi (`Gün 1`), 2. satır konu (kısaltılırsa `…`). Okunmamışsa satırın solunda 3×3 px #FF6B4A nokta.
- Sıralama: en yeni üstte.
- Bir mesaj seçilince ayrıntıda: `Kimden:`, `Konu:`, ayırıcı, gövde metni. Seçilen mesaj **okundu** sayılır ve kaydedilir.
- Gönderenler: `Necdet Kaya (Patron)` ve `GÖREV-SİS` (otomatik sistem). Metinler: `design/narrative/laptop-messages.md`.

### Görevler sekmesi

- Liste satırı 20 px: 1. satır durum ikonu + görev başlığı, 2. satır uçak adı. Durum ikonları: `▶` açık (vurgu), `✓` tamamlandı (yeşil), kilit (pasif renk, başlık `Kilitli görev`), `●` aktif/kabul edilmiş (#FF6B4A).
- Ayrıntı panelinde, yukarıdan aşağı:
  - Başlık (vurgu rengi)
  - `Uçak: Serçe (eğitim)`
  - Açıklama (en fazla 4 satır)
  - `Hedef: Akçaköy — 049°, 3.6 km` (üs referans noktasından yön ve mesafe, `hangar-and-base-layout.md` formülü)
  - `Konum: X 3200 / Z −2400`
  - `Yükseklik: 150 m (80–300 m arası)`
  - Ek koşul varsa: `Koşul: hız ≤ 75 m/s`
  - Düğme (genişlik 140 px, yükseklik 16 px, ayrıntı panelinin altında, y = 232)
- Düğme durumları:

| Görev durumu | Düğme metni | Tıklanınca |
|---|---|---|
| AVAILABLE | `GÖREVİ KABUL ET` | Görev ACTIVE olur, önceki aktif görev varsa AVAILABLE'a (veya COMPLETED ise COMPLETED'a) döner; `GÖREV-SİS` kabul mesajı gelir; 1.2 s sonra laptop kapanır |
| ACTIVE | `KABUL EDİLDİ · uçağa git` (pasif) | — |
| COMPLETED | `TEKRAR UÇ` | AVAILABLE ile aynı, ama kilit açmaz ve hikâye mesajı göndermez |
| LOCKED | `KİLİTLİ` (pasif); ayrıntıda sadece `Önceki görevi tamamla.` | — |

Kilitli görevin hedef ve açıklaması gösterilmez.

### Klavye

- `1` / `2`: sekme değiştir.
- `↑` / `↓`: listede gezin (seçim değişir; mesajsa okundu olur).
- `Enter`: seçili görev için düğmeye basar.
- `ESC`: kapatır.

### 3B laptop görünümü

- Ekran: arayüz viewport dokusu, emissive (energy 1.5).
- LED (gövdenin ön sağ köşesi, 0.01 m küp): okunmamış mesaj varsa #FF6B4A, 1 Hz yanıp söner (0.5 s açık / 0.5 s kapalı); yoksa sabit sönük #3A1A14.

## Formulas

- Yön/mesafe: `hangar-and-base-layout.md` → `bearing_deg`, `distance_km`.
- Ekran → arayüz koordinatı: `ui_pos = (mouse_pos - viewport_rect.position) / PIXEL_SCALE` (tam sayıya floor). Örnek: fare (1000, 600), ofset (0, 0), `PIXEL_SCALE` 4 → (250, 150).
- Satır kaydırma: `visible_rows = floor(224 / 20) = 11`.

## Edge Cases

- **Yeni mesaj gelirken laptop açıksa** (örn. kabul mesajı): listenin en üstüne eklenir, sekme sayacı güncellenir, seçili öğe değişmez.
- **Hiç mesaj yoksa:** olmaz; oyun başında en az 2 mesaj teslim edilir. Yine de liste boşsa ayrıntıda `Mesaj yok.` yazar.
- **Bütün görevler tamamlandıysa:** açılışta Görevler değil Mesajlar seçilir (kapanış mesajı); üç görev de `TEKRAR UÇ` olur.
- **Aktif görev varken başka görev kabul edilirse:** uçak değişimi anında yapılır (eski uçak park yerine, yeni uçak `RWY_START`'a); `GÖREV-SİS` yeni kabul mesajını gönderir.
- **Uzun metin 4 satırı aşarsa:** açıklama 4. satır sonunda `…` ile kesilir; mesaj gövdesi kaydırılabilir (tekerlek).
- **`PIXEL_SCALE` değişirse (örn. 3 → 640×360):** arayüz 480×270 düzeni sabit kalır ve viewport'un ortasına yerleşir; büyük çözünürlükte kenarlarda arka plan rengi görünür. (Arayüz `LOW_RES`'e göre değil sabit 480×270 tasarlanmıştır.)
- **Türkçe glif eksikse:** yerine `?` değil, font yüklenirken uyarı loglanır; kabul kriteri bunu yakalar.

## Dependencies

- `mission-system.md`: görev durumları, kabul işlemi, görev verisi (başlık, açıklama, hedef, yükseklik, koşul).
- `design/narrative/laptop-messages.md`: mesaj metinleri ve tetikleyicileri.
- `on-foot-controller.md`: laptopu açan etkileşim.
- `game-flow.md`: LAPTOP durumu, kamera kayması, kapanınca HANGAR_WALK.
- `hangar-and-base-layout.md`: laptopun konumu, yön/mesafe formülü.
- Pixel pipeline (`main.gd`): `LOW_RES`, `PIXEL_SCALE` sabitleri.

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| `LAPTOP_ZOOM_TIME` | 0.45 s | 0.2–0.8 | Açılış hissi |
| `LAPTOP_VIEW_DIST` | 0.55 m | 0.4–0.8 | Kamera kayma hedefi (tam ekran gösterimden önce) |
| `AUTO_CLOSE_DELAY` | 1.2 s | 0.5–3.0, veya kapalı | Kabulden sonra otomatik kapanma |
| `LED_BLINK_HZ` | 1.0 | 0.5–2.0 | Yeni mesaj dikkat çekiciliği |
| Renk paleti | yukarıdaki tablo | — | Okunurluk; arka plan/metin kontrastı en az 7:1 tutulmalı (#B8F5C8 / #0E1A14 ≈ 13:1) |

## Acceptance Criteria

- [ ] Laptop açılınca kamera 0.45 s'de ekrana kayar ve arayüz tam ekran, 4 px bloklar hâlinde görünür.
- [ ] İlk açılışta Mesajlar sekmesi seçilidir ve `Hoş geldin, çaylak` mesajı açıktır.
- [ ] Mesaj seçilince okunmamış noktası kaybolur, sekme sayacı azalır; oyun yeniden açılınca okundu durumu korunur.
- [ ] Görevler sekmesinde Köy Teslimatı açık, diğer ikisi kilitlidir; kilitli görevin hedefi gösterilmez.
- [ ] `GÖREVİ KABUL ET` tıklanınca 1.2 s içinde laptop kapanır ve Serçe pistte (`RWY_START`) durur.
- [ ] 1/2, ↑/↓, Enter, ESC tuşları tanımlandığı gibi çalışır.
- [ ] Tüm Türkçe karakterler (ç ğ ı İ ö ş ü ve büyükleri) doğru çizilir.
- [ ] Laptop kapalıyken uzaktan bakınca ekranda gerçek arayüz içeriği görünür; okunmamış mesaj varken LED yanıp söner.
- [ ] Ekran görüntüleri: Mesajlar ve Görevler sekmeleri (`production/qa/evidence/laptop-messages.png`, `laptop-missions.png`).
