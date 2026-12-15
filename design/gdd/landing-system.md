# Piste İniş

> **Status**: Draft (Designed)
> **Layer**: Core
> **Owner**: systems-designer
> **Related**: `aircraft-flight-model.md`, `game-flow.md`, `mission-system.md`, `hangar-and-base-layout.md`, `design/narrative/laptop-messages.md`

## Overview

Görev hedefine varıldıktan sonra oyuncu üsse döner ve uçağı **pistte gerçekten
indirir**: yaklaşır, tekerlekleri piste değdirir, frenle durur. Teker teması
anında dikey hız, yatış, burun açısı, hava hızı ve pist eksenine göre açı
ölçülür ve iniş **İYİ**, **SERT** ya da **ÇARPMA** olarak değerlendirilir.
Uçak pistte 2 m/s altına yavaşlayınca iniş tamamlanır ve oyuncu hangara
geçer. Pistin iki yönü de (09 ve 27) kullanılabilir. Önerilen uygulama:
`plane.gd` içinde `touchdown()` değerlendirmesi ve yer modu; `hud.gd`'de
yaklaşma satırları.

## Player Fantasy

Görev bitti ama iş bitmedi: pist uzaktan ince bir çizgi, PAPI ışıkları
"biraz yüksektesin" diyor. Gazı kısıp burnu tutuyorsun, tekerlekler "tık"
diye değiyor, fren, dur. Patron bunu da görüyor.

## Detailed Rules

### Pist ve yaklaşma yardımcıları

- Pist dikdörtgeni: x ∈ [−100, 1100], z ∈ [−85, −55] (`hangar-and-base-layout.md`).
- İki iniş yönü:

| Yön | Uçuş yönü | Pist başı (eşik) | Hedef temas noktası (aim point) | PAPI konumu |
|---|---|---|---|---|
| **09** | doğuya (+X), 090° | x = −100 | (0, 0, −70) | (0, 0, −92) (doğuya uçarken sol taraf = −Z) |
| **27** | batıya (−X), 270° | x = 1100 | (1000, 0, −70) | (1000, 0, −48) (batıya uçarken sol taraf = +Z) |

- Yön seçimi otomatik: uçağın yönü 090°'ye ±90° içindeyse 09, değilse 27.
- **PAPI:** pistin solunda 4 kutu (0.6 × 0.4 × 0.6 m), 9 m arayla, pist ekseninden dışa doğru dizili. Her biri uçağın aim point'e göre görüş açısı eşiğin üstündeyse beyaz (#FFFFFF), altındaysa kırmızı (#FF3B2F), emissive. Eşikler (içten dışa): 3.5°, 3.17°, 2.83°, 2.5°. Doğru süzülüş (3°) = 2 beyaz + 2 kırmızı.
- Pist işaretleri: eşiklerde 8 şeritli zebra (beyaz), "09" ve "27" rakamları (low-poly düz mesh, 18 m boy), aim point'te iki 45 m × 6 m beyaz dikdörtgen.
- Pist kenar ışıkları: her 60 m'de bir beyaz küçük küp (emissive), uzaktan pisti okunur kılar.

### HUD yaklaşma satırları (faz RETURN, aim point'e yatay mesafe ≤ 8 km)

HUD'un alt-orta bölgesine (`hud.gd`), sabit 2B katmanda:

- `PİST 09 · 3.2 km · YAKLAŞMA 34 m/s` (yön, aim point'e mesafe, uçağın önerilen yaklaşma hızı).
- `DH −2.1 m/s`: dikey hız. Renk: ≥ −2.0 yeşil #6BE38A, −2.0 … −4.0 sarı #F2C14E, < −4.0 kırmızı #FF6B4A. Yalnızca yerden yükseklik (AGL) < 150 m iken gösterilir.
- Süzülüş göstergesi: `▲ YÜKSEK`, `● DOĞRU`, `▼ ALÇAK` — ideal irtifa `ideal = dist × tan(3°)`; sapma ±15 m içindeyse DOĞRU.
- Uçak 8 km'den uzaktayken eski satır kalır: `ÜSSE DÖN · {bearing}° · {km} km`.

MFD'de pist bir dikdörtgen olarak çizilir, hedef işareti aktif yönün aim
point'idir (`mission-system.md` → `get_current_target()`).

### Teker teması değerlendirmesi

Uçak havadayken her fizik karesinde `clearance = y − (zemin_y + gear_height)`
hesaplanır. `clearance ≤ 0` olduğu ilk karede (teker teması) ölçülür:

| Ölçü | Sembol | Not |
|---|---|---|
| Dikey hız | `vs` | m/s, aşağı negatif |
| Yatış | `|φ|` | derece |
| Burun açısı | `θ` | derece, ufkun üstü + |
| Hava hızı | `v` | m/s |
| Pist eksenine göre açı | `|Δψ|` | 090° ya da 270°'den sapma, derece |
| Konum | `p` | pist dikdörtgeni içinde mi; ayrıca `p.z` ∈ [−82, −58] (tekerlekler pistte) |

Sonuç: **ÇARPMA** koşullarından biri tutuyorsa çarpma; değilse **SERT**
koşullarından biri tutuyorsa sert iniş; değilse iyi iniş.

| Sonuç | Koşul (herhangi biri) |
|---|---|
| **ÇARPMA** | pist dışı · `vs < −4.0` · `|φ| > 10°` · `θ < −2°` (burun tekerleği önce) · `θ > 15°` (kuyruk sürtmesi) · `v > 1.15 × v_land_max` · `|Δψ| > 20°` |
| **SERT** | `−4.0 ≤ vs < −2.0` · `5° < |φ| ≤ 10°` · `−2° ≤ θ < 0°` · `v_land_max < v ≤ 1.15 × v_land_max` · `10° < |Δψ| ≤ 20°` |
| **İYİ** | hiçbiri |

Uçağa göre hız sınırları (`aircraft-flight-model.md` değerlerinden türetilir):

| | Serçe | Katır | Doğan |
|---|---|---|---|
| Önerilen yaklaşma hızı `v_app` = 1.2 × stall | 34 m/s | 46 m/s | 72 m/s |
| Azami teker teması hızı `v_land_max` = 1.35 × takeoff | 43 m/s | 61 m/s | 101 m/s |
| Çarpma hızı = 1.15 × `v_land_max` | 49 m/s | 70 m/s | 116 m/s |
| Fren ivmesi `brake_decel` | 3.0 m/s² | 2.5 m/s² | 4.5 m/s² |
| Burun tekerleği dönüş hızı `steer_rate` | 25 °/s | 12 °/s | 15 °/s |
| Fren + yuvarlanma ile `v_app`'ten durma mesafesi | ~175 m | ~380 m | ~540 m |

Sonuç gösterimi: HUD ortasında 2 s `İYİ İNİŞ` (yeşil) veya `SERT İNİŞ`
(sarı). Sert inişte 0.3 s kamera sarsıntısı (genlik 0.04 m). Çarpma
`aircraft-flight-model.md` çarpma kurallarına gider (`ÇARPIŞMA`).

### Temas sonrası (yer modu)

- Uçak piste oturur: `y = zemin_y + gear_height`, `vs = 0`, yatış 0.3 s içinde 0'a iner.
- W basılı değilse ve `v < takeoff_speed` ise burun 5°/s hızla 0°'ye iner.
- **Fren:** `Space` (`brake`, yeni eylem) basılıyken `brake_decel` kadar ek yavaşlama. Yuvarlanma direnci 0.3 m/s² her zaman.
- **Yönlendirme:** yerdeyken A/D burun tekerleğini çevirir: `yaw_rate = steer_rate × input_ad × clamp(v / 5, 0, 1) × clamp(1 − v / (2 × takeoff_speed), 0.3, 1)`. Havada A/D yine yatıştır.
- **Gaz:** iniş sonrası gaz açık kalırsa uçak hızlanır; `v ≥ takeoff_speed` ve W ile tekrar kalkabilir (**pas geçme / touch-and-go**). Kalkınca iniş değerlendirmesi sıfırlanır, bir sonraki temasta yeniden yapılır.
- **Pistten çıkma:** yerdeyken `p` pist dikdörtgeninin dışına çıkarsa: `v > 15 m/s` ise ÇARPMA (`PİSTTEN ÇIKTI`); `v ≤ 15 m/s` ise uçak çimde 6 m/s² ile yavaşlar, iniş geçerli sayılır.
- **İniş tamam:** geçerli bir temastan sonra uçak yerdeyken `v < 2 m/s` olunca. Faz RETURN ise HUD'da 2 s `İNİŞ TAMAM`, sonra `game-flow.md` dönüş sırası (`RETURNING`). Faz OUTBOUND ise hiçbir şey olmaz (oyuncu tekrar kalkabilir).

### Kötü yaklaşmada tekrar deneme

Süre sınırı yoktur. Oyuncu yaklaşmayı beğenmezse gaz verip pas geçer ve
tekrar döner. Faz RETURN'de `R` 2 s basılı tutmak hâlâ çalışır (iniş atlanır,
görev tamamlanmış kalır, HUD `İNİŞ ATLANDI`); bu, sıkışan oyuncu için kaçış
yoludur.

## Formulas

1. **Süzülüş açısı (PAPI ve gösterge):** `glide_deg = rad_to_deg(atan2(y − aim.y − gear_height, d))`, `d` = aim point'e pist ekseni boyunca yatay mesafe (uçak aim point'i geçtiyse PAPI söner).
   - Örnek: d = 2000 m, y = 105 m → atan(104/2000) = 2.98° → 2 beyaz 2 kırmızı.
2. **İdeal irtifa:** `ideal_y = aim.y + gear_height + d × tan(3°)` → 1 km'de 53 m, 3 km'de 158 m, 8 km'de 420 m.
3. **3° süzülüşte dikey hız:** `vs = −v × sin(3°)` → Serçe 34 m/s'de −1.8 m/s (İYİ), Katır 46'da −2.4 (SERT sınırında; oyuncu temastan önce burnu biraz kaldırmalı = flare), Doğan 72'de −3.8 (flare şart). Tasarım niyeti: hafif uçakla flare'siz iyi iniş, ağır ve hızlıda flare gerekli.
4. **Durma mesafesi:** `s = v² / (2 × (brake_decel + 0.3))`. Serçe 34² / 6.6 = 175 m; Katır 46² / 5.6 = 378 m; Doğan 72² / 9.6 = 540 m. Pistte aim point'ten sonra 1 000 m var; en uzunu sığar.
5. **Yön sapması:** `Δψ = abs(wrapf(heading_deg − runway_heading, −180, 180))`.

## Edge Cases

- **Aynı karede hem pist dışı hem pist içi tekerlek (kenarda temas):** `p.z` ∈ [−82, −58] dışında ama dikdörtgen içindeyse SERT sayılır (tek tekerlek kenarda); dikdörtgen dışıysa ÇARPMA.
- **Pistin üstünden çok alçak geçiş, tekerlek değmeden:** değerlendirme yok; `clearance > 0`.
- **Zıplama:** yok. İlk temasta uçak yere sabitlenir, `vs` sıfırlanır.
- **Faz OUTBOUND'da iniş:** kurallar aynı (çarpma da aynı), ama iniş tamam olmaz; durduktan sonra tekrar kalkılabilir. Uçaktan inme (F) sadece `RWY_START`'a 5 m içindeyken izinlidir (`game-flow.md`).
- **Ters yönden iniş (27):** desteklenir; PAPI ve aim point 27'ninkidir.
- **Arazi düzleştirme pisti tam y = 0 yapmazsa:** zemin yüksekliği pist dikdörtgeninde `terrain.get_height` yerine sabit 0 kabul edilir.
- **Doğan'ın uzun durma mesafesi + geç temas:** aim point'i 400 m'den fazla geçen Doğan pist sonuna 15 m/s üstünde ulaşabilir → `PİSTTEN ÇIKTI`. Bilinçli: "pas geç" öğretir.
- **Fren havadayken basılı:** etkisiz.

## Dependencies

- `aircraft-flight-model.md`: stall/kalkış hızları, `gear_height`, yer modu; çarpma kuralları bu dokümana yönlendirir. Bu doküman `brake_decel` ve `steer_rate`'i uçak verisine ekler.
- `game-flow.md`: `İNİŞ TAMAM` → `RETURNING`; çarpma → `CRASHED`.
- `mission-system.md`: faz RETURN'de hedef = aktif yönün aim point'i.
- `hangar-and-base-layout.md`: pist dikdörtgeni, PAPI ve işaret konumları.
- `hud.gd`, `mfd.gd`: yaklaşma satırları, pist çizimi.
- `design/narrative/laptop-messages.md`: ilk sert inişte patron mesajı (`msg_hard_landing`).

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| `VS_GOOD` / `VS_CRASH` | −2.0 / −4.0 m/s | −1.5…−3.0 / −3.5…−6.0 | İniş zorluğu (en etkili düğme) |
| `BANK_GOOD` / `BANK_CRASH` | 5° / 10° | 3–10 / 8–20 | Yan rüzgârsız arcade tolerans |
| `PITCH_MIN` / `PITCH_MAX` | −2° / 15° | −5…0 / 12…20 | Burun/kuyruk teması |
| `V_LAND_FACTOR` | 1.35 × takeoff | 1.2–1.6 | Azami teker teması hızı |
| `HEADING_GOOD` / `HEADING_CRASH` | 10° / 20° | 5–15 / 15–30 | Eksen hizalama |
| `brake_decel` | 3.0 / 2.5 / 4.5 m/s² | 1.5–6 | Durma mesafesi |
| `steer_rate` | 25 / 12 / 15 °/s | 5–40 | Pistte yön düzeltme |
| `GLIDE_DEG` | 3° | 2.5–4 | PAPI ve gösterge |
| `GLIDE_BAND` | ±15 m | 8–30 | `DOĞRU` toleransı |
| `APPROACH_HUD_RANGE` | 8 km | 4–12 | Yaklaşma satırlarının başlama mesafesi |
| `RUNOFF_SPEED` | 15 m/s | 8–25 | Pistten çıkınca çarpma sınırı |

## Acceptance Criteria

- [ ] Serçe ile 3° süzülüşte 34 m/s, −1.8 m/s dikey hız, düz kanatla teması `İYİ İNİŞ` verir.
- [ ] Aynı inişte −3.0 m/s dikey hız `SERT İNİŞ`, −4.5 m/s `ÇARPIŞMA` verir.
- [ ] 12° yatışla temas çarpmadır; 7° yatışla sert iniştir.
- [ ] Pist dışında (çimde) herhangi bir temas çarpmadır.
- [ ] Space ile fren yapılınca Serçe 34 m/s'den ~175 m'de (±%15) durur.
- [ ] Faz RETURN'de pistte durunca `İNİŞ TAMAM` görünür ve 2 s sonra hangara geçilir; görev listesi güncellenmiştir.
- [ ] Temastan sonra gaz ve W ile tekrar kalkılabilir; sonraki temas yeniden değerlendirilir.
- [ ] 27 yönünden iniş de çalışır, PAPI doğru yönde yanar.
- [ ] PAPI 3° süzülüşte 2 beyaz 2 kırmızı, 4° üstünde 4 beyaz, 2.3° altında 4 kırmızı gösterir.
- [ ] Unit test (`tests/unit/landing/`): değerlendirme tablosu (her koşulun sınır değerleri), durma mesafesi formülü, süzülüş açısı formülü.
- [ ] Ekran görüntüleri: yaklaşmada PAPI ve HUD satırları (`production/qa/evidence/landing-approach.png`), `İYİ İNİŞ` anı (`landing-good.png`).
