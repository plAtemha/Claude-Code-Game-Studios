# Oyun Akışı (Durum Makinesi, Biniş ve Dönüş)

> **Status**: Draft (Designed)
> **Layer**: Foundation
> **Owner**: game-designer / lead-programmer
> **Related**: tüm GDD'ler

## Overview

`main.gd`'deki tek durum makinesi, oyuncunun hangarda yürümesinden uçuşa ve
geri dönüşe kadar bütün akışı yönetir: hangi kameranın aktif olduğunu, hangi
girdilerin dinlendiğini, hangi katmanların (yürüme istemi, laptop, HUD,
kararma) göründüğünü ve geçişlerin süresini. Bu doküman "Sonraki adımlar"
3 (piste yürüme ve binme) ve 4 (görev dönüşü ve laptop güncellemesi) için
ana kaynaktır.

## Player Fantasy

Hiç yükleme ekranı yok. Laptoptan kalkıp kapıdan çıkıyorsun, uçağa yürüyorsun,
kokpite oturuyorsun. Dönüşte kısa bir kararma ve yine hangardasın; laptopun
LED'i seni bekleyen yeni mesajla yanıp sönüyor.

## Detailed Rules

### Durumlar

| Durum | Aktif kamera | Girdi grubu | Görünen katmanlar | Fare |
|---|---|---|---|---|
| `BOOT` | — | — | kararma (siyah) | — |
| `HANGAR_WALK` | yürüme kamerası | yürüme | nişan, istem, görev hatırlatıcısı | yakalı |
| `LAPTOP` | laptop görüş noktası (tween) | laptop arayüzü | laptop arayüzü | görünür |
| `BOARDING` | geçiş | yok | kararma | yakalı |
| `FLIGHT` | kokpit kamerası (baş) | uçuş | HUD, kokpit | yakalı |
| `CRASHED` | kokpit kamerası (baş serbest) | sadece Enter, fare bakış | HUD + `ÇARPIŞMA` | yakalı |
| `RETURNING` | kokpit kamerası | yok | HUD + kararma | yakalı |
| `EXITING` | geçiş | yok | kararma | yakalı |

Tüm 3B kameralar aynı 480×270 SubViewport'ta; geçişte sadece `current`
değişir. Laptop arayüzü, HUD, istemler ve kararma ekrana sabit katmanlardır
(HUD baş hareketiyle kaymaz; mevcut davranış korunur).

### Geçişler

| Kimden | Olay | Kime | Yapılanlar |
|---|---|---|---|
| `BOOT` | sahne hazır | `HANGAR_WALK` | Kayıt yüklenir; yeni oyunsa açılış mesajları teslim edilir. Oyuncu `SPAWN_HANGAR`'a, uçaklar park yerlerine. Kararma 1.0 s'de açılır. İlk açılışsa yürüme ipucu |
| `HANGAR_WALK` | laptopa `interact` | `LAPTOP` | `laptop-terminal.md` açılma adımları |
| `LAPTOP` | ESC / [X] / kabul + 1.2 s | `HANGAR_WALK` | Kapanma adımları. Kabul olduysa uçak zaten pistte |
| `LAPTOP` | görev kabul | (aynı) | Görev ACTIVE; önceki aktif görevin uçağı park yerine; yeni uçak `RWY_START`'a, beacon açık; `GÖREV-SİS` kabul mesajı |
| `HANGAR_WALK` | biniş noktasına `interact` | `BOARDING` | Kararma 0.3 s; kokpit kamerası uçağın `eye` noktasına; baş bakışı merkez; gaz kolu 0, motor 0, hız 0; beacon kapalı; yürüme gövdesi devre dışı (gizli, collision kapalı); kararma 0.3 s'de açılır → `FLIGHT`. İlk uçuşta 8 s ipucu: `E: gaz artır · Q: azalt · Kalkış hızında W: burnu kaldır` |
| `FLIGHT` | yerdeyken, v < 1 m/s, `RWY_START`'a ≤ 5 m, F 1.0 s basılı | `EXITING` | Kararma 0.3 s; yürüme gövdesi biniş noktasının 1.5 m +Z yanına, yaw hangar kapısına; kararma açılır → `HANGAR_WALK`. Görev aktif kalır, beacon açılır |
| `FLIGHT` | hedef silindiri (`mission-system.md`) | `FLIGHT` | Faz RETURN, `GÖREV TAMAMLANDI`, hedef üsse döner |
| `FLIGHT` | faz RETURN ve **iniş tamam** (`landing-system.md`) | `RETURNING` | HUD 2 s `İNİŞ TAMAM`, sonra aşağıdaki dönüş sırası. İlk sert inişse patron mesajı kuyruğa |
| `FLIGHT` | R 2.0 s basılı | `RETURNING` | İptal: faz OUTBOUND ise görev AVAILABLE + iptal mesajı kuyruğa; faz RETURN ise iniş atlanır (HUD `İNİŞ ATLANDI`), görev tamamlanmış kalır |
| `FLIGHT` | çarpma | `CRASHED` | `aircraft-flight-model.md` çarpma kuralları; faz OUTBOUND ise görev AVAILABLE, patron çarpma mesajı kuyruğa (görev başına ilk çarpmada) |
| `CRASHED` | 2.0 s sonra Enter | `RETURNING` | Aynı dönüş sırası |

### Piste iniş

Faz RETURN'de görev, uçak pistte durana kadar bitmez. Yaklaşma, teker teması
değerlendirmesi (İYİ / SERT / ÇARPMA), fren, pistten çıkma ve pas geçme
kuralları `landing-system.md`'dedir. Bu durum makinesi için önemli olan:

- `İNİŞ TAMAM` (faz RETURN, geçerli temas, pistte `v < 2 m/s`) → 2 s sonra `RETURNING`.
- Teker temasında ÇARPMA → `CRASHED`.
- Faz OUTBOUND'da iniş tamam olmaz; oyuncu tekrar kalkabilir.

### Dönüş sırası (`RETURNING`)

1. Girdiler kapanır. Kararma 1.0 s'de tam siyaha çıkar.
2. Siyahken (0.5 s bekleme):
   - Uçak park yerine konur (`home_slot`), hız/gaz 0, egzoz izleri temizlenir.
   - Aktif görev temizlenir (COMPLETED olanlar COMPLETED kalır, diğerleri AVAILABLE).
   - Kuyruktaki mesajlar teslim edilir (laptop LED'i yanmaya başlar), kayıt yazılır.
   - Kokpit kamerası devre dışı; yürüme gövdesi `SPAWN_HANGAR`'da, yaw 180°, pitch −8° (laptopa bakar).
3. Kararma 1.0 s'de açılır → `HANGAR_WALK`.
4. Teslim edilen mesaj varsa alt ortada 4 s `Laptopta yeni mesaj var`.

Laptopun görev listesi bir sonraki açılışta güncel durumu gösterir (görev
verisi her açılışta `mission_manager`'dan okunur; önbellek yok).

### Kararma katmanı

Tüm katmanların en üstünde, tam ekran `ColorRect` #000000. Süreler: biniş/iniş
0.3 s + 0.3 s; dönüş 1.0 + 0.5 + 1.0 s; açılış 1.0 s.

### Girdi grupları

- **yürüme:** `walk_*`, `walk_run`, `interact`, `release_mouse`.
- **uçuş:** mevcut `pitch_up/down`, `roll_left/right`, `throttle_up/down`, `look_center` (C), `release_mouse` (ESC), yeni `brake` (Space), `exit_aircraft` (F, basılı), `abort_mission` (R, basılı). Yerdeyken A/D burun tekerleğini çevirir (`landing-system.md`).
- **laptop:** arayüz kendi girdisini alır; `ESC` kapatır.

`main.gd` sadece aktif grubun eylemlerini işler; diğer gruplar okunmaz.

## Formulas

- İniş tamam: `landed_valid and on_ground and v < 2.0` (ayrıntı `landing-system.md`).
- Basılı tutma: `hold_t = hold_t + dt if pressed else 0`; `hold_t >= HOLD_TIME` ise tetiklenir, sonra `hold_t` sıfırlanır ve tuş bırakılana kadar tekrar tetiklenmez.
- Toplam döngü süresi tahmini (görev 1): laptop ~20 s + yürüyüş ~15 s + kalkış ~10 s + gidiş ~67 s + dönüş ve yaklaşma ~90 s + iniş ve durma ~10 s + geçiş 4.5 s ≈ 3.5 dk.

## Edge Cases

- **Biniş geçişinde uçak hareket ediyorsa:** olamaz; biniş sadece uçak `RWY_START`'ta duruyorken mümkündür.
- **`RETURNING` sırasında oyuncu ESC'ye basarsa:** fare bırakılır ama sıra devam eder.
- **Çarpma ile aynı karede hedef silindiri:** önce tamamlanma kontrolü, sonra çarpma kontrolü yapılır (oyuncu lehine).
- **Faz RETURN'de oyuncu çok yüksekte (örn. Doğan 2200 m) üsse gelirse:** pisti geçer; süre sınırı yok, dönüp süzülüşe girer. HUD süzülüş göstergesi `▲ YÜKSEK` gösterir.
- **Oyuncu pist dışında bir yerde durursa (çimde, yavaş pistten çıkış):** iniş geçerlidir, `İNİŞ TAMAM` aynı şekilde gelir.
- **Uçaktan inip görevi değiştirmek:** izinli; laptopta başka görev kabul edilince pistteki uçak değişir.
- **Oyun RETURNING ortasında kapatılırsa:** tamamlanma zaten kaydedilmiştir; mesaj teslimi kaydedilmemişse açılışta kuyruk yeniden oluşturulur (kayıttaki `completed` ile `delivered` karşılaştırılıp eksik tamamlanma mesajları teslim edilir).
- **Pencere odağı kaybolunca (uçuşta):** oyun durmaz (pause yok), fare serbest kalır. Bilinçli karar; pause sonra eklenebilir.

## Dependencies

- `on-foot-controller.md`, `laptop-terminal.md`, `mission-system.md`, `aircraft-flight-model.md`, `landing-system.md`, `hangar-and-base-layout.md`, `design/narrative/laptop-messages.md` — bu doküman hepsini birbirine bağlar; her biri geçişlerini buradan alır.
- Mevcut dosyalar: `main.gd` (durum makinesi buraya), `cockpit.gd` (kokpit kamerası, baş), `hud.gd` (görev satırları, uyarılar), `mfd.gd` (hedef = `mission_manager.get_current_target()`).

## Tuning Knobs

| Değer | Varsayılan | Güvenli aralık | Etkisi |
|---|---|---|---|
| `LANDED_HOLD` | 2.0 s | 1.0–4.0 | `İNİŞ TAMAM` sonrası hangara geçmeden bekleme |
| `FADE_BOARD` | 0.3 s | 0.1–0.6 | Biniş/iniş hızı |
| `FADE_RETURN` | 1.0 s | 0.5–2.0 | Dönüş geçişi |
| `CRASH_PROMPT_DELAY` | 2.0 s | 1.0–4.0 | Çarpmayı görme süresi |
| `FIRST_FLIGHT_HINT_TIME` | 8 s | 4–15 | Uçuş ipucu |

## Acceptance Criteria

- [ ] Tam döngü kesintisiz oynanır: hangar → laptop → kabul → uçağa yürü → bin → kalk → hedef → üsse dön → hangarda yeni mesaj → yeni görev açık.
- [ ] Biniş ve iniş kararması 0.3 + 0.3 s'dir; arada hiçbir kare yanlış kameradan çizilmez.
- [ ] Faz OUTBOUND iken pistte durmak hangara geçirmez; faz RETURN iken pistte durmak geçirir.
- [ ] Çarpmadan 2 s sonra Enter hangara döndürür; görev tekrar alınabilir.
- [ ] Uçuşta R 2 s basılı tutulunca hangara dönülür ve `Görev iptal edildi` mesajı gelir.
- [ ] Kalkıştan önce F ile inilir, uçak pistte kalır, tekrar binilebilir.
- [ ] Dönüşte uçak kendi park yerinde, pist boştur.
- [ ] HUD baş çevrilince kaymaz (mevcut davranış bozulmadı).
- [ ] Ekran görüntüleri: biniş öncesi pist (`flow-boarding.png`), `GÖREV TAMAMLANDI` (`flow-complete.png`), dönüş sonrası hangar (`flow-return.png`) `production/qa/evidence/` altında.

## Open Questions

- **Apron'a taksi:** iniş, pistte durunca biter ve hangara kararmayla geçilir. Durduktan sonra apron'a taksi yapıp uçaktan inmek istenirse sonra eklenebilir (yer modu zaten var).
- **Pause menüsü:** kapsamda değil; ESC şu an sadece fareyi bırakıyor (kullanıcının tanımı).
