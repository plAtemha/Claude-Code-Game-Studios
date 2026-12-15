# Görev Sistemi

> **Status**: Draft (Designed)
> **Layer**: Core
> **Owner**: game-designer
> **Related**: `laptop-terminal.md`, `game-flow.md`, `aircraft-flight-model.md`, `hangar-and-base-layout.md`, `design/narrative/laptop-messages.md`

## Overview

Üç görev sırayla açılır: **Köy Teslimatı → Keşif Uçuşu → Kurtarma**. Her
görevin sabit bir uçağı ve bir **hedef silindiri** vardır (yatay yarıçap +
irtifa bandı, gerekirse hız koşulu). Uçak bu silindirin içine girdiği anda
görev tamamlanır, kaydedilir ve oyuncu üsse döner. Para, puan, uçak
ilerlemesi yoktur. Önerilen dosyalar: `mission_manager.gd` + `data/missions.json`.

## Player Fantasy

Her görev kısa ve net bir iş: "Şu köye ilaç bırak", "Bulutların üstünden
sırta bak", "Vadiye alçaktan ve yavaş gir". Her biri farklı bir uçağın
karakterini öğretir.

## Detailed Rules

### Görev durumları

`LOCKED → AVAILABLE → ACTIVE → COMPLETED` (ACTIVE iptal/çarpma ile
AVAILABLE'a döner; COMPLETED bir görev `TEKRAR UÇ` ile yeniden ACTIVE olabilir,
bitince yine COMPLETED kalır).

- Aynı anda en fazla bir ACTIVE görev olur.
- Yeni oyunda: Köy Teslimatı AVAILABLE, diğerleri LOCKED.
- Bir görev **ilk kez** COMPLETED olunca listede sıradaki görev AVAILABLE olur.

### Uçuş fazı

Aktif görevin uçuşunda iki faz vardır:
- **OUTBOUND:** hedef = görev hedefi. MFD ve HUD hedefi gösterir.
- **RETURN:** hedef silindirine girildi; görev COMPLETED olarak **hemen** kaydedildi. Hedef = pistin aktif yönünün aim point'i (09: (0, 0, −70), 27: (1000, 0, −70)). Oyuncu piste gerçekten iner (`landing-system.md`); pistte durunca hangara geçilir (`game-flow.md`).

### Görevler

Koordinatlar dünya koordinatıdır (`hangar-and-base-layout.md`); irtifalar
deniz seviyesine göredir (üs zemini y = 0). Yön/mesafe üs referans
noktasından.

| # | id | Başlık | Uçak | Hedef adı | Hedef merkezi (x, z) | Hedef irtifa | İrtifa bandı | Yatay yarıçap | Ek koşul | Yön / mesafe | Hedefte zemin |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `koy_teslimati` | Köy Teslimatı | Serçe (eğitim) | Akçaköy | (3200, −2400) | 150 m | 80–300 m | 250 m | — | 049°, 3.6 km | köy düzlüğü y = 40, r = 300 m düz |
| 2 | `kesif_ucusu` | Keşif Uçuşu | Doğan (savaş, silahsız) | Kartal Sırtı | (−5000, −8000) | 2200 m | 1900–2600 m | 400 m | — | 325°, 9.7 km | dağ zirvesi ~1000 m (bulut tabanının altında) |
| 3 | `kurtarma` | Kurtarma | Katır (nakliye) | Dere Vadisi | (6500, 4800) | 120 m | 60–250 m | 200 m | hız ≤ 75 m/s | 129°, 7.7 km | vadi tabanı y = 20 |

**Açıklamalar (laptopta gösterilen, en fazla 4 satır):**

1. **Köy Teslimatı** — "Akçaköy sağlık ocağının ilaç kolisi bekleniyor. Köyün üstünden alçaktan geç, koli otomatik bırakılacak. Serçe ile ilk uçuşun; acele etme."
2. **Keşif Uçuşu** — "Kartal Sırtı'ndaki eski radar istasyonu için hava fotoğrafı lazım. Sırt bulutların içinde; bulut katının üstüne çık ve sırtın üstünden geç."
3. **Kurtarma** — "Dere Vadisi'nde sel var, köprü yıkıldı. Mahsur kalanlara malzeme bırakacaksın. Vadiye alçaktan gir, yavaşla; atış ancak 75 m/s altında güvenli."

### Arazi gereksinimleri (`terrain.gd` için)

- **Akçaköy:** (3200, −2400) çevresinde r = 300 m düzlük, y = 40, 8–12 low-poly ev, bir cami minaresi silueti (dikey ince silindir, en yüksek 25 m) ve hedef merkezde 10 × 10 m beyaz zemin işareti (yukarıdan görülsün).
- **Kartal Sırtı:** (−5000, −8000) merkezli, KD–GB uzanan sırt, zirve ~1000 m; zirvede küçük bir radar kubbesi (çap 8 m, beyaz). Bulut katı 1200–1600 m olduğundan zirve bulutların hemen altındadır; oyuncu sırtı bulut üstünden göremez, MFD'ye güvenir.
- **Dere Vadisi:** eksen (4000, 2800) → (7500, 5600) çizgisi boyunca; vadi tabanı y = 20, genişlik 300 m; eksenden 400 m uzakta yamaçlar 450 m'ye çıkar. Mevcut nehir varsa bu vadiden geçirilir. Hedefte yıkık köprü (iki parça kutu) ve 3–4 kişilik bir çatı (kırmızı) bulunur.
- Arazi en az üs etrafında **±12 km** uzanmalıdır (en uzak hedef 9.7 km).

Eğer prosedürel arazi bu şekilleri veremiyorsa yedek kural: irtifa bandı
**zemine göre** uygulanır: `band_agl = band_msl - ground_ref`, burada
`ground_ref` tablodaki "hedefte zemin" değeridir (1: 40, 2: 0 — sabit MSL, 3: 20).
Keşif görevinin bandı her durumda bulut katına bağlıdır (Formulas).

### Tamamlanma kontrolü

Her fizik karesinde, faz OUTBOUND iken:

```
in_radius = Vector2(p.x - c.x, p.z - c.z).length() <= radius
in_band   = alt_min <= p.y <= alt_max
speed_ok  = (max_speed == null) or (airspeed <= max_speed)
if in_radius and in_band and speed_ok: complete()
```

- Silindire girilmiş ama hız koşulu sağlanmıyorsa HUD'da `HIZ FAZLA — YAVAŞLA` uyarısı (vurgu rengi, 1 Hz yanıp söner) gösterilir.
- Silindirin üstünden/altından geçiliyorsa (yatayda içerde, bandın dışında) HUD'da `İRTİFA: 80–300 m` uyarısı gösterilir.

`complete()`:
1. Görev COMPLETED, kayda yazılır (ilk kez ise sıradaki görev AVAILABLE).
2. Faz RETURN.
3. HUD'da 3 s `GÖREV TAMAMLANDI` (büyük, #6BE38A), sonra kalıcı küçük satır `ÜSSE DÖN · {bearing}° · {km} km`.
4. Tamamlanma mesajları (patron + sıradaki görev) **kuyruğa** alınır; hangara dönüşte teslim edilir.

### Başarısızlık

- **Çarpma** (`aircraft-flight-model.md`): faz OUTBOUND ise görev AVAILABLE'a döner (kaybedilen bir şey yok). Faz RETURN ise görev zaten COMPLETED'dır, öyle kalır.
- **İptal** (uçuşta R tuşu 2.0 s basılı): faz OUTBOUND ise görev AVAILABLE'a döner, `GÖREV-SİS` iptal mesajı kuyruğa alınır; faz RETURN ise iniş atlanır, görev COMPLETED kalır.

### Kayıt

`user://progress.cfg` (ConfigFile):

```
[missions]
completed = ["koy_teslimati"]
[messages]
delivered = ["msg_welcome", "msg_m1_brief", "msg_accept_koy_teslimati", "msg_m1_done", "msg_m2_brief"]
read = ["msg_welcome", "msg_m1_brief"]
crash_reacted = []
[settings]
mouse_sens = 0.0022
```

- Kaydetme anları: görev tamamlanınca, mesaj teslim edilince, mesaj okununca.
- ACTIVE görev kaydedilmez: oyun yeniden açılınca aktif görev yoktur, uçaklar park yerindedir.
- Debug yapısında F12 kaydı siler ve sahneyi yeniden yükler.

### Veri dosyası (`data/missions.json`, öneri)

```json
[
  {
    "id": "koy_teslimati",
    "title": "Köy Teslimatı",
    "aircraft": "serce",
    "target_name": "Akçaköy",
    "description": "Akçaköy sağlık ocağının ilaç kolisi bekleniyor. Köyün üstünden alçaktan geç, koli otomatik bırakılacak. Serçe ile ilk uçuşun; acele etme.",
    "target": [3200, -2400],
    "target_alt": 150,
    "alt_min": 80,
    "alt_max": 300,
    "radius": 250,
    "max_speed": null,
    "unlocks": "kesif_ucusu"
  },
  {
    "id": "kesif_ucusu",
    "title": "Keşif Uçuşu",
    "aircraft": "dogan",
    "target_name": "Kartal Sırtı",
    "description": "Kartal Sırtı'ndaki eski radar istasyonu için hava fotoğrafı lazım. Sırt bulutların içinde; bulut katının üstüne çık ve sırtın üstünden geç.",
    "target": [-5000, -8000],
    "target_alt": 2200,
    "alt_min": 1900,
    "alt_max": 2600,
    "radius": 400,
    "max_speed": null,
    "unlocks": "kurtarma"
  },
  {
    "id": "kurtarma",
    "title": "Kurtarma",
    "aircraft": "katir",
    "target_name": "Dere Vadisi",
    "description": "Dere Vadisi'nde sel var, köprü yıkıldı. Mahsur kalanlara malzeme bırakacaksın. Vadiye alçaktan gir, yavaşla; atış ancak 75 m/s altında güvenli.",
    "target": [6500, 4800],
    "target_alt": 120,
    "alt_min": 60,
    "alt_max": 250,
    "radius": 200,
    "max_speed": 75,
    "unlocks": null
  }
]
```

## Formulas

- **Keşif bandı bulut katına bağlı:** `alt_min = CLOUD_TOP + 300`, `target_alt = CLOUD_TOP + 600`, `alt_max = CLOUD_TOP + 1000`. `CLOUD_TOP` = 1600 → 1900 / 2200 / 2600. Projedeki bulut katı farklıysa bu üç değer otomatik kayar. (Neden: görev "bulutların üstüne çık" der; band bulut tepesinin en az 300 m üstünde başlar ki bulut içinde tamamlanmasın.)
- **Uçuş süresi tahmini (ayar kontrolü):** `t ≈ distance / cruise_speed + climb_alt / climb_rate`.
  - Görev 1: 4.0 km / 60 m/s ≈ 67 s (+ tırmanış ~0).
  - Görev 2: 9.4 km / 220 m/s ≈ 43 s, tırmanış 2200 m / 60 m/s ≈ 37 s, çakışarak toplam ~60–75 s.
  - Görev 3: 8.2 km / 85 m/s ≈ 96 s.
  - Hedef: her görevin gidiş bacağı 60–120 s. Bu aralığın dışına çıkan bir ayar değişikliğinde hedef mesafesi ölçeklenir.
- **Yarıçap seçimi:** `radius ≈ cruise_speed × 4 s` (oyuncunun düzeltme yapabileceği pencere): Serçe 60×4 = 240 → 250; Doğan 220×4 = 880, ama irtifa bandı zaten zorladığı için 400; Katır 75×3 = 225 → 200 (bilerek dar, hassas görev).

## Edge Cases

- **Uçak hedefin üstünden bandın dışında geçerse:** tamamlanmaz; uyarı görünür; oyuncu dönüp tekrar girebilir (süre sınırı yok).
- **Bir karede silindirin içinden geçip çıkarsa (yüksek hız):** Doğan 280 m/s'de 60 Hz'de kare başına 4.7 m ilerler, yarıçap 400 m; atlama mümkün değil. Yine de son ve şimdiki konum arasındaki doğru parçası silindirle kesişiyorsa tamamlandı sayılır.
- **Görev 3'te hız koşulu ile stall:** Katır'ın stall hızı 38 m/s; 75 m/s koşulu ile aralarında 37 m/s pay var, koşul ulaşılabilir.
- **Tamamlanmış bir görev `TEKRAR UÇ` ile uçulursa:** tamamlanma kilit açmaz, hikâye mesajı gönderilmez; sadece `GÖREV-SİS: Tekrar uçuş tamamlandı` mesajı (bkz. narrative).
- **Kayıt dosyası bozuksa/okunamıyorsa:** yeni oyun gibi başlanır, eski dosya `progress.bak` olarak saklanır.
- **Kayıtta bilinmeyen görev id'si:** yok sayılır.
- **Oyuncu RETURN fazında hedef silindirine tekrar girerse:** hiçbir şey olmaz.

## Dependencies

- `landing-system.md`: RETURN fazının sonu (iniş tamam).
- `aircraft-flight-model.md`: uçak konumu, hızı, çarpma olayı; görev → uçak eşlemesi (`aircraft` id).
- `laptop-terminal.md`: görevleri listeler, kabul eder (bu sistem kabulü işler).
- `game-flow.md`: kabul → uçak pistte; tamamlanma → RETURN; dönüş geçişi → mesaj teslimi.
- `design/narrative/laptop-messages.md`: hangi olayda hangi mesaj.
- `hangar-and-base-layout.md`: üs referans noktası, yön/mesafe formülü.
- `terrain.gd`: hedef bölgelerin arazisi ve `CLOUD_TOP`.
- HUD (`hud.gd`) ve MFD (`mfd.gd`): aktif hedefi (konum, irtifa bandı) gösterir; bu sistem `get_current_target() -> {pos, alt_min, alt_max, label}` sağlar.

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| Hedef konumları | tablodaki | üsten 3–12 km | Görev süresi (60–120 s hedef) |
| `radius` | 250 / 400 / 200 m | 150–600 | Zorluk: küçük = hassas |
| İrtifa bandı genişliği | 220 / 700 / 190 m | ≥ 150 | Zorluk |
| `max_speed` (Kurtarma) | 75 m/s | 55–90 (Katır stall 38'in en az 15 m/s üstü) | Yavaş geçiş zorluğu |
| `CLOUD_TOP` | 1600 m | arazi/bulut sistemine göre | Keşif bandını kaydırır |
| `ABORT_HOLD_TIME` | 2.0 s | 1.0–3.0 | Kazara iptali önler |

## Acceptance Criteria

- [ ] Yeni oyunda sadece Köy Teslimatı açık; diğer ikisi kilitli.
- [ ] Serçe ile Akçaköy'e 150 m'de girildiğinde görev tamamlanır, HUD `GÖREV TAMAMLANDI` gösterir; 350 m'de üstünden geçildiğinde tamamlanmaz ve irtifa uyarısı görünür.
- [ ] Köy Teslimatı tamamlanıp hangara dönülünce Keşif Uçuşu açılır; oyun kapatılıp açılınca bu durum korunur.
- [ ] Kurtarma'da 80 m/s ile silindire girildiğinde `HIZ FAZLA` uyarısı çıkar, tamamlanmaz; 70 m/s ile tamamlanır.
- [ ] OUTBOUND fazında çarpınca görev tekrar AVAILABLE olur; RETURN fazında çarpınca COMPLETED kalır.
- [ ] R 2 s basılı tutulunca görev iptal edilir ve hangara dönülür.
- [ ] Unit test (`tests/unit/mission/`): tamamlanma kontrolü (silindir + bant + hız), durum geçişleri, kilit açma sırası ve kayıt/yükleme deterministik olarak test edilir.
