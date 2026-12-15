# Hangar ve Üs Yerleşimi

> **Status**: Draft (Designed)
> **Layer**: Foundation
> **Owner**: level-designer
> **Related**: `on-foot-controller.md`, `game-flow.md`, `mission-system.md`, `aircraft-flight-model.md`

## Overview

Hangar, apron ve pist; oyuncunun yürüdüğü, görev aldığı ve uçağa bindiği tek
bir 3B bölgedir. Bu bölge uçuş arazisiyle **aynı dünyada** durur (ayrı sahne
yükleme yok): oyuncu hangar kapısından çıktığında gerçek pisti, arazideki
tepeleri ve bulutları görür. Bu doküman koordinatları, ölçüleri, objeleri ve
ışıkları verir; kodlayıcı `hangar.gd` (önerilen yeni dosya) ile bunları
kurar.

**Koordinat kuralı (tüm GDD'ler için geçerli):** 1 birim = 1 m. +Y yukarı.
Kuzey = −Z, doğu = +X (Godot varsayılanı). Pusula açısı (bearing) kuzeyden
saat yönünde: `bearing = atan2(dx, -dz)`. Üs zemini `y = 0`.

## Player Fantasy

Sabahın erken saatinde küçük, biraz dağınık ama sevilen bir hangardasın.
Sarı lambalar, yağ kokusu hissi veren variller, duvarda görev bölgelerinin
işaretli olduğu bir harita. Masadaki laptop karanlıkta yeşil parlıyor. Kapıdan
dışarı bakınca pistte seni bekleyen uçağın beacon'ı yanıp sönüyor.

## Detailed Rules

### Bölgeler (dünya koordinatı)

| Bölge | Sınır / konum | Not |
|---|---|---|
| Hangar iç alanı | x ∈ [−12, 12], z ∈ [0, 30], tavan y = 9 | Duvar kalınlığı 0.4 m, collision'lı |
| Hangar kapısı | z = 0 duvarında, x ∈ [−8, 8], yükseklik 7 m | Her zaman açık, kapı kanatları x = ±8…±12'de katlanmış durur |
| Apron (beton) | x ∈ [−60, 100], z ∈ [−50, 0] | Renk #8A8C86, düz |
| Pist | merkez çizgisi z = −70, x ∈ [−100, 1100], genişlik 30 m (z ∈ [−85, −55]) | Renk #4A4C4E, beyaz orta şerit 1 m × 20 m, 30 m arayla; eşik çizgileri x = −95 |
| Kalkış yönü | +X (doğu, bearing 090°) | İniş iki yönden de olur (09 / 27), bkz. `landing-system.md` |
| Düzleştirilmiş arazi | x ∈ [−300, 1300], z ∈ [−300, 150], y = 0 | Dışına doğru 200 m içinde araziye yumuşak geçiş (smoothstep) |
| Yürüme sınırı | x ∈ [−70, 110], z ∈ [−90, 32] | Görünmez duvar (StaticBody3D, 4 kutu) |
| Üs referans noktası | (500, 0, −70) | Pist ortası; laptop ve MFD mesafe/yönleri buna göre verir |

### Hangar içi objeler

| Obje | Konum (merkez, taban) | Boyut (G×Y×D, m) | Renk | Not |
|---|---|---|---|---|
| Laptop masası | (−6, 0, 27) | 1.6 × 0.75 × 0.8 | #6B4F36 | Arka duvara dayalı |
| Laptop | (−6, 0.75, 27.0), ekran −Z'ye bakar | taban 0.34 × 0.02 × 0.24, ekran 0.34 × 0.22, 105° açık | gövde #2B2D30, ekran emissive | Etkileşim objesi (bkz. `laptop-terminal.md`) |
| Sandalye | (−6, 0, 26.2) | 0.5 × 0.9 × 0.5 | #3C3F44 | Collision'lı; oyuncunun laptopa 0.8 m'den yaklaşmasına engel olmamalı, bu yüzden masanın sol yanına 30° döndürülmüş |
| Duvar haritası | arka duvar, merkez (2, 2.2, 29.75) | 3.0 × 2.0 | #D9D2B6 kâğıt, 3 kırmızı iğne | İğneler 3 görev hedefinin yönünü kabaca gösterir (çevresel anlatım) |
| Tezgâh + takım dolabı | sağ duvar, (11, 0, 18) | 0.8 × 0.95 × 4.0 | #7A2E2A dolap, #9A9A92 tezgâh | |
| Yağ varilleri ×4 | (10.5, 0, 6), (10.5, 0, 7), (9.6, 0, 6.5), (−11, 0, 4) | çap 0.6, yükseklik 0.9 | #2F5D8A, #B33A2E | |
| Parça rafı | sol duvar, (−11.4, 0, 14) | 0.6 × 2.4 × 5.0 | #5A5E62 | |
| Stand üstünde motor | (4, 0, 14) | 1.6 × 1.4 × 1.2 | #44484C | Low-poly silindir + pervane |
| Zemin çizgileri | x = ±10 boyunca, kapıdan arkaya | 0.25 m genişlik | #E8B923 | Düz mesh, collision yok |

### Işıklar

- Hangar içi: 4 × OmniLight3D, konumlar (−6, 8, 8), (6, 8, 8), (−6, 8, 22), (6, 8, 22); renk #FFE2A8, energy 1.2, range 14, gölge kapalı (GL Compatibility bütçesi).
- Laptop ekranı: emissive materyal (energy 1.5) + küçük OmniLight3D (−6, 1.0, 26.8), renk #7CFFB2, energy 0.4, range 1.8.
- Dış: mevcut güneş (DirectionalLight3D) aynen kullanılır; hangar çatısı gölge düşürmüyorsa iç ışıklar yeterlidir.

### Oyuncu ve uçak noktaları

| Nokta | Konum | Yön |
|---|---|---|
| Oyuncu başlangıç / dönüş noktası (`SPAWN_HANGAR`) | (−6, 0, 22) | Laptopa bakar: yaw = 180° (+Z'ye) |
| Seçili uçağın pist noktası (`RWY_START`) | (−40, gear_height, −70) | Burun +X (rotation.y = −90°) |
| Park yeri A (`PARK_A`, Serçe'nin evi) | (25, gear_height, −30) | Burun +X |
| Park yeri B (`PARK_B`, Doğan'ın evi) | (52, gear_height, −30) | Burun +X |
| Park yeri C (`PARK_C`, Katır'ın evi) | (79, gear_height, −30) | Burun +X |
| Sarı yönlendirme çizgisi | (0, 0.01, −1) → (−36, 0.01, −62) | 0.3 m genişlik, #E8B923, düz mesh |

Her uçağın sabit bir park yeri vardır. Görev seçilmemişken üç uçak da kendi
park yerinde durur ve pist boştur. Bir görev kabul edildiği anda (oyuncu
laptop ekranındayken, yani görmeden) o görevin uçağı park yerinden
`RWY_START`'a taşınır; park yeri boş kalır. Görev bitince/iptal edilince uçak
park yerine geri konur (ayrıntı: `game-flow.md`).

### Yürüme mesafeleri (kontrol için)

- Kapı merkezi (0, 0, 0) → seçili uçağın biniş noktası: yaklaşık 70 m → yürüyerek 17.5 s, koşarak 10.8 s.
- Spawn → laptop: 5 m → yaklaşık 1.3 s.

## Formulas

- `bearing_deg = fposmod(rad_to_deg(atan2(target.x - ref.x, -(target.z - ref.z))), 360)`
  - Örnek: üs (500, −70) → Akçaköy (3200, −2400): dx = 2700, −dz = 2330 → 049°.
- `distance_km = Vector2(target.x - ref.x, target.z - ref.z).length() / 1000`, bir ondalık.
- Arazi düzleştirme: `h = lerp(terrain_h, 0, w)`, `w = 1 - smoothstep(0, 200, d)`, `d` = noktanın düzleştirme dikdörtgenine yatay uzaklığı (içeride d = 0).

## Edge Cases

- **Oyuncu hangar çatısına/duvarına sıkışırsa:** duvarlar 0.4 m kalın, CharacterBody kapsülü 0.3 m yarıçaplı; geçemez. Yine de y < −5 olursa oyuncu `SPAWN_HANGAR`'a ışınlanır.
- **Seçili uçak Katır (26 m kanat):** `RWY_START`'ta kanat uçları z ∈ [−83, −57], pistin içinde kalır. Park yerleri arası 27 m; en kötü durum Katır (yarım kanat 13 m) yanında Doğan (yarım kanat 5 m) = 18 m < 27 m, çakışma yok.
- **Görev seçilmeden uçağa yürünürse:** pist boştur; park yerindeki uçaklara bakınca istem `Önce laptoptan görev al` görünür, biniş olmaz.
- **Arazi üretimi üs bölgesine tepe koyarsa:** düzleştirme dikdörtgeni bu tepeyi y = 0'a indirir; geçiş bandında eğim 30°'yi aşarsa geçiş bandı 300 m'ye çıkarılır.
- **Gece/gündüz yok:** ışıklar sabittir.

## Dependencies

- `terrain.gd`: üs dikdörtgenini düzleştirmeli ve `get_height(x, z)` sağlamalı (uçuş, görev ve çarpışma bunu kullanır).
- `on-foot-controller.md`: yürüme sınırları, spawn noktası buradan gelir.
- `game-flow.md`: uçakların hangi noktaya konacağına karar verir.
- `mission-system.md`: üs referans noktası buradaki koordinatı kullanır.
- `landing-system.md`: pist dikdörtgeni; PAPI, aim point işaretleri, 09/27 rakamları ve pist kenar ışıkları o dokümanda tanımlı ve bu bölgeye yerleştirilir.
- `laptop-terminal.md`: laptopun konumu ve etkileşim objesi buradan gelir.

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| `RWY_START` | (−40, g, −70) | x ∈ [−90, 0] | Yürüme süresi ve kalkış pist uzunluğu (pist sonu x = 1100; Katır kalkışı ~530 m sürer, en az 700 m pist kalmalı) |
| Hangar lamba energy | 1.2 | 0.8–2.0 | İç mekânın sıcaklığı/okunurluğu |
| Düzleştirme geçiş bandı | 200 m | 150–400 m | Üs çevresindeki arazi yumuşaklığı |
| Yürüme sınırı | yukarıdaki dikdörtgen | — | Oyuncunun piste/araziye ne kadar açılabileceği |

## Acceptance Criteria

- [ ] Oyun başında kamera (−6, 1.62, 22) civarında, laptop ekranı görüş alanının ortasındadır.
- [ ] Hangar kapısından bakınca pist ve `RWY_START`'taki uçak görünür, aradaki sarı çizgi takip edilebilir.
- [ ] Oyuncu yürüme sınırının dışına çıkamaz (her dört kenarda denendi).
- [ ] Üç uçak aynı anda yerleştirildiğinde hiçbir mesh çakışmaz (her uçak her konumda denendi).
- [ ] Hangar sahnesi 480×270 pipeline'ında çizilir ve 4× büyütülür; ekran görüntüsü `production/qa/evidence/hangar-*.png` olarak saklanır.
- [ ] Hangar + apron bölgesi 5 000 üçgenin altındadır.
