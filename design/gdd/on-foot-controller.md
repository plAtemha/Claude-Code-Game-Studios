# Yürüme ve Etkileşim (On-Foot Controller)

> **Status**: Draft (Designed)
> **Layer**: Core
> **Owner**: game-designer
> **Related**: `hangar-and-base-layout.md`, `laptop-terminal.md`, `game-flow.md`, `aircraft-flight-model.md`

## Overview

Oyuncu uçak dışındayken birinci şahıs yürür: WASD ile hareket eder, fare ile
bakar, ekran ortasındaki nişan noktasıyla bir nesneye bakıp sol tık veya E ile
etkileşime girer. Etkileşilen iki nesne türü vardır: **laptop** (görev
ekranını açar) ve **seçili uçağın biniş noktası** (uçağa biner). Önerilen
uygulama: `walker.gd` (CharacterBody3D) + `interactable.gd` (etkileşim
nesnelerine eklenen küçük bileşen).

## Player Fantasy

Ağırlıklı, sakin, gerçek bir insan gibi yürümek: zıplama yok, koşu kısa
mesafeler için. Bakmak yeterli; neye bakarsan onunla ne yapabileceğin ekranın
altında yazar.

## Detailed Rules

### Gövde ve kamera

| Değer | Sayı |
|---|---|
| Gövde | CharacterBody3D, CapsuleShape3D yükseklik 1.75 m, yarıçap 0.30 m |
| Göz yüksekliği (kamera, ayak tabanından) | 1.62 m |
| FOV | 70° |
| Yerçekimi | 9.8 m/s² (`is_on_floor()` değilse) |
| Zıplama | yok |
| En dik yürünebilir eğim (`floor_max_angle`) | 35° |

Kamera aynı 480×270 SubViewport içindeki dünyayı çizer; yürüyüş kamerası ile
kokpit kamerası aynı viewport'ta, `current` bayrağıyla değişir
(`game-flow.md`).

### Girdi (yalnızca HANGAR_WALK durumunda aktif)

| Eylem (InputMap adı) | Tuş | Etki |
|---|---|---|
| `walk_forward` | W | ileri |
| `walk_back` | S | geri |
| `walk_left` | A | sola kayma |
| `walk_right` | D | sağa kayma |
| `walk_run` | Shift (basılı) | koşu |
| `interact` | E veya Fare Sol Tık | baktığın nesneyle etkileşim |
| `release_mouse` | ESC | fareyi serbest bırakır (uçuştakiyle aynı); ekrana tık tekrar yakalar. Fare serbestken sol tık **sadece yakalar**, etkileşim tetiklemez |
| fare hareketi | — | bakış (yaw gövdeye, pitch kameraya) |

Uçuştaki W/S/A/D/Q/E eylemleri (`pitch_up` vb.) ayrı InputMap eylemleridir;
aynı tuşa iki eylem bağlanabilir. `main.gd` hangi eylem grubunun dinleneceğine
oyun durumuna göre karar verir.

### Hareket

- Yürüme hızı 4.0 m/s, koşu hızı 6.5 m/s.
- Hızlanma 20 m/s², yavaşlama (tuş bırakınca) 28 m/s²: tam hıza ~0.2 s'de çıkar, ~0.15 s'de durur.
- Çapraz hareket normalize edilir (çaprazda daha hızlı değil).
- Kafa sallanması (head bob): yürürken dikey genlik 0.025 m, frekans 1.8 Hz; koşarken 0.04 m, 2.4 Hz. Hız 0.5 m/s altına düşünce 0.2 s içinde sıfıra iner. 480×270'te bu 1–2 piksellik bir salınımdır, fazla olursa kapatılabilir (Tuning Knobs).

### Bakış

- Fare hassasiyeti 0.0022 rad/piksel (yatay ve dikey aynı). Bu değer kokpitteki baş çevirme hassasiyetiyle **ortak** bir ayardır (`MOUSE_SENS`).
- Dikey bakış sınırı −85° … +85°.
- Durum değişince bakış korunmaz: hangara her dönüşte yaw = 180°, pitch = −8° (laptopa hafif aşağı bakış).

### Etkileşim

- Her fizik karesinde kamera merkezinden ileri bir ray atılır, uzunluk 3.0 m, collision mask katman 3 (`interactable`).
- Ray bir `Interactable`a çarparsa ve mesafe o nesnenin `max_distance` değerinden küçükse nesne "odakta"dır.
- Odaktaki nesnenin `prompt` metni ekranın alt ortasında gösterilir. `interact` basılınca nesnenin `on_interact()` çağrılır.

| Etkileşim nesnesi | Collision şekli | `max_distance` | İstem metni | Şart |
|---|---|---|---|---|
| Laptop | BoxShape3D 0.5 × 0.4 × 0.4, laptopu saran | 2.0 m | `[Sol tık / E] Laptopu kullan` | her zaman |
| Seçili uçağın biniş noktası | BoxShape3D 1.6 × 2.2 × 1.6, uçağın biniş noktasında (yerden) | 3.0 m | `[Sol tık / E] {uçak adı}'na bin` | aktif görevin uçağı ve uçak `RWY_START`'ta |
| Park yerindeki uçak (gövdesi) | uçak gövdesinin basit kutusu | 4.0 m | `Önce laptoptan görev al` (tıklanınca bir şey olmaz) | aktif görev yok veya bu uçak aktif görevin uçağı değil |

Biniş noktalarının uçağa göre yerel konumu `aircraft-flight-model.md`
tablosundadır.

### Ekran üstü (yürürken; uçuş HUD'ı gizli)

480×270 piksel uzayında, 1 px = 4 ekran pikseli:

- **Nişan noktası:** ekran ortası (240, 135). Normalde 1×1 px beyaz, etrafında 1 px #1A1A1A kenar. Odakta nesne varsa 3×3 px #F2C14E.
- **İstem metni:** alt orta, taban çizgisi y = 228, renk #FFFFFF, 1 px #1A1A1A gölge, pixel font (`laptop-terminal.md` ile aynı font).
- **Görev hatırlatıcısı (sol üst, x = 6, y = 6):** aktif görev varsa iki satır: `GÖREV: Köy Teslimatı` ve `Uçağın: Serçe · pistte · 70 m` (mesafe oyuncudan biniş noktasına, 1 m çözünürlükle, her 0.25 s güncellenir). Aktif görev yoksa: `Laptopta görev seç`. Okunmamış mesaj varsa ayrıca `● Yeni mesaj` (#FF6B4A).
- **İlk açılış ipucu:** oyunun ilk açılışında (kayıt yoksa) alt ortada `WASD: yürü · Fare: bak · Shift: koş` 6 s gösterilir, son 1 s'de söner.

### Uçaktan inme (kalkıştan önce)

Kokpitteyken uçak yerdeyse ve hızı < 1 m/s ise **F tuşu 1.0 s basılı**
tutularak inilir (`exit_aircraft`). Oyuncu uçağın biniş noktasının 1.5 m
dışına (hangar yönüne, +Z) konur, yaw biniş noktasından hangar kapısına
bakacak şekilde ayarlanır. Görev aktif kalır. Basılı tutma süresi HUD'da
küçük bir dolum çubuğuyla gösterilir.

## Formulas

- Hareket: `target_vel = input_dir.normalized() * (RUN_SPEED if run else WALK_SPEED)`; `vel.xz = vel.xz.move_toward(target_vel, (ACCEL if input else DECEL) * delta)`.
  - Örnek: duruştan W basılı, delta = 1/60 s → ilk karede hız 0.33 m/s, 12. karede 4.0 m/s.
- Head bob: `offset_y = BOB_AMP * sin(t * TAU * BOB_FREQ)`, `t` yalnızca hız > 0.5 m/s iken ilerler.
- Etkileşim mesafesi: `dist = camera.global_position.distance_to(ray_hit_point)`; `dist <= max_distance` ise odak.

## Edge Cases

- **Fare serbestken (ESC sonrası) tıklama:** fareyi yakalar ve o tıklama `interact` sayılmaz.
- **Laptopa bakarken E ve sol tık aynı karede:** tek etkileşim tetiklenir (eylem tetiklenince 0.25 s etkileşim kilidi).
- **Oyuncu uçağın içinden/altından biniş noktasına bakmaya çalışırsa:** uçak gövdesi collision'lıdır (katman 1), ray önce gövdeye çarpar; biniş kutusu gövdenin dışında, yerde durduğu için normal yaklaşımla erişilir.
- **Oyuncu yürüme sınırında sıkışırsa veya y < −5:** `SPAWN_HANGAR`'a ışınlanır.
- **Laptop açılırken oyuncu hareket ediyorsa:** hız anında 0'a çekilir.
- **Koşarken etkileşim:** izinlidir, hareket durdurulur.
- **Pencere odağını kaybederse (alt-tab):** fare serbest kalır, hareket girdileri sıfırlanır (tuş takılı kalmaz).

## Dependencies

- `hangar-and-base-layout.md`: spawn noktası, sınırlar, laptop ve uçak konumları.
- `laptop-terminal.md`: laptopun `on_interact()` sonucu (laptop açılır).
- `game-flow.md`: HANGAR_WALK ↔ LAPTOP ↔ BOARDING geçişleri, kamera değişimi.
- `aircraft-flight-model.md`: biniş noktası yerel konumları, kokpit göz noktası.
- `mission-system.md`: aktif görev ve uçağı (istem metni ve hatırlatıcı için).

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| `WALK_SPEED` | 4.0 m/s | 3.0–5.0 | Hangar → uçak süresi (70 m'de 17.5 s) |
| `RUN_SPEED` | 6.5 m/s | 5.0–8.0 | Aynı mesafe koşarak (10.8 s) |
| `ACCEL` / `DECEL` | 20 / 28 m/s² | 10–40 | Ağırlık hissi; düşük = kaygan |
| `MOUSE_SENS` | 0.0022 rad/px | 0.0008–0.005 | Bakış hızı (kokpitle ortak) |
| `BOB_AMP` | 0.025 m (koşu 0.04) | 0–0.06 | 0 = sallanma kapalı |
| `FOV_WALK` | 70° | 60–85 | Görüş genişliği |
| `INTERACT_RAY` | 3.0 m | 2.5–5.0 | En uzak etkileşim nesnesinden büyük olmalı |
| `EXIT_HOLD_TIME` | 1.0 s | 0.5–2.0 | Kazara inmeyi önler |

## Acceptance Criteria

- [ ] WASD ile dört yöne hareket edilir; çaprazda hız 4.0 m/s'yi geçmez (debug hız çıktısıyla ölçüldü).
- [ ] Shift basılıyken hız 6.5 m/s'dir.
- [ ] Fare dikeyde −85°/+85°'te durur, takla atmaz.
- [ ] Laptopa 2.0 m'den yakınken bakınca istem görünür, 2.1 m'de görünmez.
- [ ] Sol tık ve E laptopu açar; fare serbestken yapılan ilk tık sadece fareyi yakalar.
- [ ] Görev yokken park yerindeki uçağa bakınca `Önce laptoptan görev al` görünür, binilemez.
- [ ] Görev aktifken pistteki uçağın biniş noktasına bakınca `{uçak}'na bin` görünür ve tık kokpite geçirir.
- [ ] Kalkıştan önce F 1 s basılı tutulunca oyuncu uçağın yanında yürür hâle gelir; görev hâlâ aktiftir.
- [ ] Sol üst hatırlatıcıdaki mesafe yürüdükçe azalır ve biniş noktasında 0–2 m gösterir.
- [ ] Ekran görüntüsü: hangarda istem metni görünürken (`production/qa/evidence/on-foot-prompt.png`).
