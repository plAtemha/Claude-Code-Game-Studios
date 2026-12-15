# Uçaklar ve Uçuş Modeli

> **Status**: Draft (Designed)
> **Layer**: Core
> **Owner**: systems-designer
> **Related**: `mission-system.md`, `game-flow.md`, `on-foot-controller.md`, `hangar-and-base-layout.md`

## Overview

Üç uçak vardır: **Serçe** (eğitim), **Katır** (nakliye), **Doğan** (savaş
uçağı, silahsız). Hepsi aynı arcade uçuş modelini (`plane.gd`) kullanır;
farkları sadece veri dosyasındaki sayılardır: itki, kütle, azami/stall/kalkış
hızı, yunuslama ve yatış hızı, azami G, dönme ataleti, gaz tepkisi, tavan,
egzoz izi, görünüm ve kokpit düzeni. Bu doküman sayıları ve formülleri verir;
mevcut `plane.gd` bu formüllere göre parametrelenir. Önerilen veri dosyası:
`data/aircraft.json`.

## Player Fantasy

- **Serçe:** affedici, hafif, yavaş; "uçmayı öğreniyorum".
- **Katır:** ağır, geç tepki veren, büyük bir kamyon; "her hareketi planlamalıyım".
- **Doğan:** çok hızlı, keskin, bulutların üstüne bir dakikada çıkan; "elimde bir ok var".

## Detailed Rules

### Uçak değerleri

| Değer | Serçe (eğitim) | Katır (nakliye) | Doğan (savaş) | Birim |
|---|---|---|---|---|
| id | `serce` | `katir` | `dogan` | |
| Kütle `mass` | 1 100 | 12 000 | 9 000 | kg |
| Azami itki `max_thrust` | 4 000 | 27 000 | 67 500 | N |
| Azami hız `max_speed` | 75 (270 km/h) | 110 (396 km/h) | 280 (1 008 km/h) | m/s |
| Seyir hızı (bilgi, %70 gaz civarı) | 60 | 85 | 220 | m/s |
| Stall hızı `stall_speed` | 28 | 38 | 60 | m/s |
| Kalkış hızı `takeoff_speed` | 32 | 45 | 75 | m/s |
| Yunuslama hızı `pitch_rate` | 45 | 20 | 70 | °/s |
| Yatış hızı `roll_rate` | 90 | 35 | 200 | °/s |
| Azami yük faktörü `max_g` | 4.4 | 2.5 | 7.5 | g |
| Dönme tepki süresi `rot_response` | 0.15 | 0.45 | 0.08 | s |
| Gaz kolu hızı `throttle_input_rate` | 0.5 | 0.35 | 0.6 | /s |
| Motor tepki süresi `spool_time` | 0.4 | 1.2 | 0.8 | s |
| Servis tavanı `ceiling` | 4 000 | 7 500 | 15 000 | m |
| Önerilen yaklaşma hızı (1.2 × stall) | 34 | 46 | 72 | m/s |
| Azami teker teması hızı (1.35 × kalkış) | 43 | 61 | 101 | m/s |
| Fren ivmesi `brake_decel` | 3.0 | 2.5 | 4.5 | m/s² |
| Burun tekerleği `steer_rate` | 25 | 12 | 15 | °/s |
| İniş takımı yüksekliği `gear_height` (kök → zemin) | 1.0 | 2.2 | 1.6 | m |
| Kanat açıklığı / boy | 10 / 8 | 26 / 22 | 10 / 16 | m |
| Kalkış mesafesi (tam gaz, hesaplanan) | ~160 | ~530 | ~390 | m |

Rasyonel: itkiler, kalkış hızına tam gazda ~9 s (Serçe), ~21 s (Katır),
~11 s (Doğan) sürede ulaşılacak şekilde seçildi (Formulas). Dönüş farkı iki
yerden gelir: yatış hızı (dönüşe ne kadar çabuk girildiği) ve `max_g` (ne
kadar sıkı dönüldüğü).

### Uçak ↔ görev eşlemesi

| Görev | Uçak |
|---|---|
| Köy Teslimatı | Serçe |
| Keşif Uçuşu | Doğan |
| Kurtarma | Katır |

### Görünüm (dış model, low-poly, düz renk)

| | Serçe | Katır | Doğan |
|---|---|---|---|
| Yapı | Alçak kanat, tek pistonlu motor + 2 kanatlı pervane, damla kanopi, sabit iniş takımı | Yüksek kanat, iki turboprop, şişman gövde, arka rampa, T kuyruk | Delta kanat, tek jet motoru, sivri burun, tek parça kanopi, tek dikey kuyruk |
| Ana renk | #F4F1EA beyaz | #6E7B5E gri-yeşil | #7D8790 gri |
| İkincil renk | #E8742A turuncu (burun, kanat uçları, kuyruk) | #E9E6DC krem (alt gövde) | #2F4A6B lacivert (kuyruk şeridi, burun) |
| Kanopi | #6FA8C7, %60 opak | #4E6E80 (pencere şeridi) | #C9A64B altın tonlu |
| Beacon (seçiliyken pistte) | kuyruk tepesi | kuyruk tepesi | kuyruk tepesi |
| Üçgen bütçesi | ≤ 800 | ≤ 1 500 | ≤ 1 000 |

Beacon: kırmızı (#FF3B2F) küçük küp + OmniLight3D (range 6, energy 2), 1 Hz,
0.15 s açık. Sadece uçak `RWY_START`'tayken ve oyuncu kokpitte değilken yanar.

### Kokpit düzeni farkları (`cockpit.gd`)

Pilotun elleri, bacakları, gaz kolu ve dirgen her uçakta aynı rig'i kullanır
(dirgen hepsinde orta konumdadır, el pozu ortak); sadece konum/boyut ve panel
değişir.

| | Serçe | Katır | Doğan |
|---|---|---|---|
| Panel rengi | #3A3F44 | #2E3A33 | #24282C |
| Panel genişliği | 0.9 m | 1.8 m (iki koltuk, sağ koltuk boş görünür) | 0.8 m |
| MFD'ler | sol/sağ küçük (0.10 m), orta büyük (0.16 m) | üçü eşit (0.18 m), aralarında analog saatler | üçü eşit (0.15 m), orta HUD camı çerçevesi glare shield üstünde |
| Kanopi | damla, kanopi rayları ince, bow alçak | düz ön camlar (5 parça), kalın bow direkleri, üst panel | tek parça balon, ince bow |
| Göz noktası (uçak yerel, ileri = −Z) | (0, 1.55, −0.6) | (−0.6, 3.1, −8.5) sol koltuk | (0, 2.4, −4.8) |
| MFD harita ölçeği (genişlik) | 6 km | 10 km | 20 km |

### Biniş noktaları (uçak yerel, ileri = −Z, sağ = +X)

Uçak pistte burnu +X'e bakarken sağ tarafı hangara (+Z) bakar; biniş noktası
sağ taraftadır.

| Uçak | Biniş noktası (yerel) | Not |
|---|---|---|
| Serçe | (1.6, 0, −0.5) | kanat kökü yanı |
| Katır | (2.6, 0, −7.5) | ön mürettebat kapısı |
| Doğan | (1.5, 0, −4.5) | merdiven (0.4 × 2.2 m low-poly) |

Bu değerler önerilir; mevcut modeller farklıysa model kökeni + kokpit konumuna
göre ayarlanır (Tuning Knobs).

### Gaz

- Q: gaz kolunu azaltır, E: artırır. Kol `throttle_lever` ∈ [0, 1], `throttle_input_rate` hızında değişir.
- Motor `throttle_engine`, kolu `spool_time` gecikmesiyle (üstel) takip eder → "gaz yumuşak değişir".
- Kokpitteki gaz kolu `throttle_lever`'a göre, HUD gaz göstergesi `throttle_engine`'e göre hareket eder.
- Uçağa binişte: kol 0, motor 0, uçak hareketsiz.

### Yerde (kalkış; iniş sonrası için `landing-system.md`)

- Uçak `RWY_START`'ta tekerlekler yerde başlar (`y = ground + gear_height`).
- Yerdeyken: yatış girdisi yok sayılır; yunuslama girdisi hız `takeoff_speed`'in altındayken yok sayılır.
- Yuvarlanma direnci: 0.3 m/s² (her zaman, yerdeyken).
- Hız ≥ `takeoff_speed` ve W basılıysa burun kalkar (en fazla 12° yerdeyken); burun ≥ 3° ve hız ≥ `takeoff_speed` olunca uçak havalanır.
- Pistte yerdeyken yön: A/D burun tekerleğini çevirir, fren Space (`landing-system.md` yer modu: `steer_rate`, `brake_decel`).

### Havada

Formüllerdeki gibi: itki − sürükleme − yerçekimi bileşeni hızı belirler; burun
yönü hız vektörünü belirler (arcade); yatış dönüş üretir; stall altında uçak
çöker ve burun düşer.

### Çarpma

Her fizik karesinde `clearance = y - (terrain.get_height(x, z) + gear_height)`.
`clearance <= 0` olduğunda:

| Durum | Sonuç |
|---|---|
| Pist dikdörtgeni içinde | **Teker teması değerlendirmesi** (`landing-system.md`): İYİ / SERT iniş ya da ÇARPMA |
| Pist dışında (arazi, ağaç, ev, çim) | **Çarpma** |

Çarpma: hız 0, itki 0, girdiler kapalı, egzoz izi durur (mevcut izler sönmeye
devam eder), uçak çarptığı yerde kalır ("yere çarpınca uçak durur"). HUD
ortasında `ÇARPIŞMA` (#FF6B4A) görünür; 2.0 s sonra alt ortada
`Görev başarısız · [Enter] Hangara dön`. Ağaç/ev gibi objeler collision'lıysa
onlara temas da çarpmadır.

### Egzoz izi

| | Serçe | Katır | Doğan |
|---|---|---|---|
| Kaynak sayısı ve yeri (yerel) | 1: (0, −0.3, −2.0) motor altı | 2: (±4.5, 0.6, −2.5) motor nasellerinin arkası | 1: (0, 0.3, 7.6) nozul |
| Nokta aralığı | 0.05 s | 0.05 s | 0.04 s |
| Ömür | 3.5 s | 5.0 s | 6.0 s |
| Genişlik (başlangıç → son) | 0.5 → 1.5 m | 0.8 → 2.5 m | 0.9 → 3.0 m |
| Başlangıç saydamlığı | 0.7 × motor gazı | 0.7 × motor gazı | 0.8 × motor gazı |
| Renk | #F2F2F2 | #F2F2F2 | #F2F2F2 |

- Motor gazı < 0.05 iken yeni nokta eklenmez.
- Her nokta ömrü boyunca saydamlığı doğrusal olarak 0'a iner, genişliği doğrusal büyür.
- Çizim: noktalar arası kameraya dönük şerit (ribbon) mesh, unshaded, nearest; kare başına en fazla 150 nokta/kaynak.

### Veri dosyası (`data/aircraft.json`, öneri)

```json
{
  "serce": {
    "name": "Serçe", "role": "eğitim",
    "mass": 1100, "max_thrust": 4000,
    "max_speed": 75, "stall_speed": 28, "takeoff_speed": 32,
    "pitch_rate": 45, "roll_rate": 90, "max_g": 4.4, "rot_response": 0.15,
    "throttle_input_rate": 0.5, "spool_time": 0.4,
    "ceiling": 4000, "gear_height": 1.0,
    "eye": [0, 1.55, -0.6], "board_point": [1.6, 0, -0.5],
    "trail": {"emitters": [[0, -0.3, -2.0]], "interval": 0.05, "life": 3.5, "w0": 0.5, "w1": 1.5, "alpha": 0.7},
    "brake_decel": 3.0, "steer_rate": 25,
    "mfd_range_km": 6, "home_slot": "PARK_A"
  },
  "katir": {
    "name": "Katır", "role": "nakliye",
    "mass": 12000, "max_thrust": 27000,
    "max_speed": 110, "stall_speed": 38, "takeoff_speed": 45,
    "pitch_rate": 20, "roll_rate": 35, "max_g": 2.5, "rot_response": 0.45,
    "throttle_input_rate": 0.35, "spool_time": 1.2,
    "ceiling": 7500, "gear_height": 2.2,
    "eye": [-0.6, 3.1, -8.5], "board_point": [2.6, 0, -7.5],
    "trail": {"emitters": [[-4.5, 0.6, -2.5], [4.5, 0.6, -2.5]], "interval": 0.05, "life": 5.0, "w0": 0.8, "w1": 2.5, "alpha": 0.7},
    "brake_decel": 2.5, "steer_rate": 12,
    "mfd_range_km": 10, "home_slot": "PARK_C"
  },
  "dogan": {
    "name": "Doğan", "role": "savaş",
    "mass": 9000, "max_thrust": 67500,
    "max_speed": 280, "stall_speed": 60, "takeoff_speed": 75,
    "pitch_rate": 70, "roll_rate": 200, "max_g": 7.5, "rot_response": 0.08,
    "throttle_input_rate": 0.6, "spool_time": 0.8,
    "ceiling": 15000, "gear_height": 1.6,
    "eye": [0, 2.4, -4.8], "board_point": [1.5, 0, -4.5],
    "trail": {"emitters": [[0, 0.3, 7.6]], "interval": 0.04, "life": 6.0, "w0": 0.9, "w1": 3.0, "alpha": 0.8},
    "brake_decel": 4.5, "steer_rate": 15,
    "mfd_range_km": 20, "home_slot": "PARK_B"
  }
}
```

## Formulas

Değişkenler: `v` hava hızı (m/s), `g` = 9.81, `θ` burun açısı (ufkun üstü +),
`φ` yatış açısı, `dt` fizik adımı, `y` irtifa.

1. **Gaz kolu:** `lever = clamp(lever + input_qe * throttle_input_rate * dt, 0, 1)` (`input_qe` ∈ {−1, 0, 1}).
2. **Motor:** `engine += (lever - engine) * (1 - exp(-dt / spool_time))`. Örnek Katır: kol 0 → 1 anında, 1.2 s sonra motor 0.63, 3.6 s sonra 0.95.
3. **Tavan etkisi:** `alt_factor = clamp(1 - max(0, y - ceiling) / (0.2 * ceiling), 0, 1)`. Serçe 4 000 m'de 1.0, 4 400 m'de 0.5, 4 800 m'de 0.
4. **Sürükleme katsayısı:** `k = max_thrust / (mass * max_speed²)` → tam gaz düz uçuşta denge hızı `max_speed`. Serçe: 4000 / (1100 × 5625) = 6.46e-4.
5. **İleri ivme:** `a = engine * max_thrust * alt_factor / mass - k * v² - g * sin(θ) - (0.3 if on_ground else 0)`; `v = clamp(v + a * dt, 0, max_speed * 1.1)`.
   - Örnek: Doğan, tam gaz, düz, v = 0 → a = 67500 / 9000 = 7.5 m/s²; 75 m/s'ye ~11 s, kalkış mesafesi ≈ v²/(2·ā) ≈ 75² / (2 × 7.2) ≈ 390 m.
   - Seyir kontrolü: Serçe %70 gazda denge hızı `max_speed × sqrt(0.7)` = 75 × 0.837 ≈ 63 m/s.
6. **Kontrol otoritesi:** `auth = clamp((v - 0.5 * stall_speed) / (0.5 * stall_speed), 0.15, 1.0)`. Stall hızının yarısında 0.15, stall hızında ve üstünde 1.0.
7. **Yunuslama hızı sınırı (G):** `pitch_limit = min(pitch_rate, rad_to_deg(max_g * g / max(v, 1)))`.
   - Doğan 220 m/s: 7.5 × 9.81 / 220 = 0.334 rad/s = 19.2°/s (70'in altında, G sınırlıyor). 100 m/s'de 42°/s.
   - Serçe 60 m/s: 0.72 rad/s = 41°/s (45'e yakın).
   - Katır 85 m/s: 0.289 rad/s = 16.5°/s (20'nin altında).
8. **Komut ve tepki:** `pitch_cmd = input_ws * pitch_limit * auth`, `roll_cmd = input_ad * roll_rate * auth`; gerçek açısal hız `ω += (cmd - ω) * (1 - exp(-dt / rot_response))`. Kütlenin hissi buradan gelir (Katır 0.45 s gecikme).
9. **Yatıştan dönüş (koordineli):** `yaw_rate = g * tan(clamp(φ, -80°, 80°)) / max(v, stall_speed)` (rad/s), dünya Y ekseni etrafında.
   - Dönüş yarıçapı `r = v² / (g * tan φ)`: 60° yatışta Serçe 60 m/s → 212 m; Doğan 220 m/s → 2 848 m; Katır 85 m/s → 425 m.
10. **Stall:** `v < stall_speed` iken `sink += g * (1 - (v / stall_speed)²) * dt`, burun `stall_nose_drop = 15°/s × (1 - v / stall_speed)` hızında aşağı iner; `v ≥ stall_speed` iken `sink` 2 × g ile sıfıra iner. Konum: `p += (forward * v + Vector3.DOWN * sink) * dt`.
11. **Kalkış süresi kontrolü:** `t_to ≈ takeoff_speed / (max_thrust / mass - 0.3)` → Serçe 32 / 3.34 ≈ 9.6 s, Katır 45 / 1.95 ≈ 23 s, Doğan 75 / 7.2 ≈ 10.4 s (sürükleme ihmal; gerçek değer ~%10 uzun). Pist uzunluğu `RWY_START`'tan sonu 1 140 m; en uzun kalkış (Katır ~530 m) rahat sığar.

## Edge Cases

- **Gaz 0, burun yukarı, havada:** hız düşer, stall'a girer, burun düşer, hız toplanır; tekrar kontrol edilebilir (otorite ≥ 0.15).
- **Dikey tırmanış (θ = 90°):** `g × sin θ = g`; Doğan tam gazda 7.5 − 9.81 < 0 → yavaşlar (dikeyde sonsuza tırmanamaz). Serçe çok çabuk stall olur.
- **Ters uçuş (|φ| > 90°):** dönüş formülü clamp ile ±80°'de kalır; W/S yerel eksende çalışır (burun pilotun başına göre yukarı).
- **Tavanın üstü:** itki %0'a iner, uçak yavaşlar ve alçalır; sert duvar yok.
- **Pist dışında yavaş ve düzgün temas (çayıra iniş):** çarpmadır (pist dışında her temas çarpma). Basit tutmak için bilinçli karar.
- **Uçak hızı `max_speed × 1.1` üstüne çıkmak isterse (dalış):** clamp ile sınırlanır.
- **Kare süresi sıçraması (dt > 0.05):** fizik `_physics_process` sabit 60 Hz'de çalışır; formüller dt ile ölçeklenir, ayrıca dt 0.05'e clamp edilir.
- **Egzoz izi nokta sınırı aşılırsa:** en eski nokta silinir.

## Dependencies

- `mission-system.md`: uçak konumu/hızı ile tamamlanma, çarpma ile başarısızlık; görev → uçak id.
- `landing-system.md`: teker teması değerlendirmesi, fren, yerde yönlendirme, pas geçme.
- `game-flow.md`: uçağın `RWY_START`'a konması, biniş/iniş, kokpit kamerası, çarpma sonrası hangara dönüş.
- `on-foot-controller.md`: biniş noktası, uçaktan inme.
- `hangar-and-base-layout.md`: `RWY_START`, park yerleri, pist dikdörtgeni.
- `terrain.gd`: `get_height(x, z)` (çarpma), objelerin collision'ı.
- `cockpit.gd`, `hud.gd`, `mfd.gd`: lever/engine, hız, irtifa, burun/yatış açıları, MFD ölçeği.

## Tuning Knobs

| Değer | Güvenli aralık | Etkisi |
|---|---|---|
| `max_thrust` | ±%30 | İvme, kalkış mesafesi, tırmanış |
| `mass` | ±%30 | İvme (itkiyle oran); `rot_response` ile birlikte ağırlık hissi |
| `max_speed` | Serçe 60–90, Katır 90–130, Doğan 220–320 | Görev süresi (60–120 s hedefi) |
| `stall_speed` | `takeoff_speed`'in %80–90'ı | Düşük hızda affedicilik |
| `pitch_rate` / `roll_rate` | ±%50 | Çeviklik |
| `max_g` | 2.0–9.0 | Yüksek hızda dönüş sıkılığı |
| `rot_response` | 0.05–0.8 s | Tepki gecikmesi (ağırlık hissi) |
| `throttle_input_rate` | 0.2–1.0 /s | Q/E ile gazı değiştirme hızı |
| `spool_time` | 0.2–2.0 s | Gazın yumuşaklığı |
| Egzoz `life`, `w0/w1`, `alpha` | life 2–10 s | İzin görünürlüğü ve performans |
| `eye`, `board_point`, `gear_height` | modele göre | Model hizalaması |

## Acceptance Criteria

- [ ] Her uçak tam gazla `RWY_START`'tan kalkar; kalkış süresi Serçe 9–12 s, Katır 21–26 s, Doğan 10–13 s.
- [ ] Tam gaz düz uçuşta denge hızı tablodaki `max_speed`'in ±%5'i içindedir.
- [ ] 60° yatışta sabit hızda 360° dönüş süresi: Serçe ~22 s, Katır ~31 s, Doğan ~81 s (`T = 2πr / v`, ±%15).
- [ ] Q/E basılı tutulunca kokpitteki gaz kolu hemen, HUD gaz göstergesi `spool_time` gecikmesiyle hareket eder.
- [ ] Stall hızının altında burun kendiliğinden düşer ve uçak irtifa kaybeder.
- [ ] Pistte 1.8 m/s alçalmayla temas `İYİ İNİŞ` sayılır (`landing-system.md`); arazide herhangi bir temas çarpmadır ve uçak durur.
- [ ] Egzoz izi beyaz, ömrü sonunda tamamen kaybolur; gaz 0'dayken yeni iz oluşmaz.
- [ ] Unit test (`tests/unit/flight/`): formül 2, 4, 5, 7, 9 sabit girdilerle beklenen değerleri verir.
- [ ] Ekran görüntüleri: üç uçağın pistte dış görünümü ve üç kokpit (`production/qa/evidence/aircraft-*.png`).
