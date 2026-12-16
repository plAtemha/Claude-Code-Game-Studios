# F-16C Block 50/52 Etkileşimli Kokpit

## Overview
Birinci şahıs, tamamen 3B, piksel-art/voksel estetiğinde bir F-16C kokpiti ve çevresindeki
dünya. Sahne `src/f16/main.tscn`; kokpit `src/f16/cockpit/cockpit.gd`. Görüntü 640×360'ta
çizilip 3× büyütülür (`render.pixel_scale`), sınırlı renk + 4×4 Bayer dither uygulanır
(`assets/shaders/post_pixel_dither.gdshader`). Görsel referans: kullanıcının gün batımı F-16
kokpit görseli (yeşil HUD, iki MFD, UFC, analog göstergeler, eldivenli eller, köşe panelleri).

## Player Fantasy
Pilot koltuğundasın: başını çevirip her paneli inceleyebilir, gerçek bir F-16'daki yerinde
duran anahtarı tıklayıp "klik" diye oturduğunu görebilir, gaz kolunu itip uçağı pistten
kaldırabilir, gün batımında kanopiden kanatlarına bakabilirsin.

## Detailed Rules
**Yerleşim (gerçek F-16C düzeni):**
- Ön panel: üstte ICP (COM1/COM2/IFF/LIST/A-A/A-G, 0-9, RCL/ENTR, DCS), altında DED; iki
  yanında 20 OSB'li sol/sağ MFD; ortada ADI, solunda hız, sağında irtifa, altında HSI ve VVI;
  sağ altta RPM/FTIT/OIL/NOZ, yakıt göstergesi + toplam sayaç, HYD; solda saat, standby ADI,
  MASTER CAUTION / WARN; ENG FIRE / ENGINE / FUEL LOW / HYD-OIL ışıkları.
- Glare shield üstünde HUD (iki dikmeli birleştirici cam), solda AOA indeksleyici, sağda
  NWS/AR indeksleyici.
- Sol yardımcı konsol: iniş takımı kolu (içinde kırmızı ışık), 3 yeşil takım ışığı, DN LOCK
  REL, ALT FLAPS, HOOK, LIGHTS, BRAKES, MASTER ARM, LASER ARM.
- Sağ yardımcı konsol: 24 lambalı caution paneli, FUEL QTY SEL, EXT FUEL, EPU.
- Sol konsol (önden arkaya): gaz kolu kızağı (AB/MIL/IDLE), AB RESET, ENG CONT, JFS; FUEL
  (MASTER korumalı), UHF RADIO, AUDIO 1, ELEC (MAIN PWR), EXT LIGHTING.
- Sağ konsol: yan dirgen (FLCS) + SNSR PWR, kol dayanağı, HUD, INTERIOR LIGHTING, AVIONIC
  POWER, AIR COND (kabin göstergesi), OXYGEN; sağ rayda sarı-siyah kanopi kolu.
- ACES II koltuk (baş dayanağı, sarı-siyah fırlatma kolu, acil oksijen halkası); pilotun
  anti-G pantolonlu bacakları, diz tahtası, koşum, oksijen hortumu, eldivenli eller.
- Tek parça kanopi, yan raylar, arka kemer, üç dikiz aynası.

**Kamera:** göz noktasında; fare ile yaw ±165°, pitch −72°…+85°, üstel yumuşatma; geriye
bakarken baş omuz üzerinden kayar; konum kanopi içi elipsoide kıstırılır. C ortalar, V/teker
yakınlaştırır.

**Etkileşim:** ekran ortası nişangâhı (ya da Tab ile imleç modu) altındaki kumanda sarı
vurgulanır ve sol altta adıyla kısayolu yazar. Sol tık/E çalıştırır, sağ tık ters yöne çevirir,
teker düğmeleri döndürür. Anahtarlar yaylı animasyonla oturur, butonlar içeri basılır, gaz
kolu sürüklenir. ~120 etkileşimli kumanda vardır; işlevi olanlar:
takım, flap, hava freni, park freni, iniş ışığı, MASTER ARM, MAIN PWR (ekranlar söner),
FUEL MASTER (motor söner), HUD gücü/parlaklık, radar gücü, iç aydınlatma (konsol, panel,
flood), dış ışıklar, kanopi, MFD sayfaları (FCR/TGP/HSD/SMS/FCS), DED sayfaları, master
caution sıfırlama.

**Klavye:** W/S burun, A/D yatış, Z/X dümen, Shift/Ctrl gaz (9 AB, 0 rölanti), G takım,
F flap, B hava freni, Space fren, P park freni, L iniş ışığı, N nav ışıkları, H HUD,
M master arm, K kanopi, 1-5 sağ MFD sayfası, T gün saati, R piste dön, F2 havada başla,
F1 yardım, Tab imleç modu, Esc fareyi bırak.

**Dünya:** gün saatine bağlı gökyüzü + güneş (gün doğumu/öğle/gün batımı/gece), voksel
kümülüsler ve deniz üstü alçak bulut bankası, batıda deniz (güneş parıltılı), kuzeydoğuda
karlı sıradağlar, tarla yamalı ova, ağaçlar, köyler, 3000 m pist (işaretler, kenar/eşik/
yaklaşma/PAPI ışıkları), taksi yolları, apron, hangarlar, HAS'lar, kule, park etmiş F-16'lar.
Kokpitten uçağın burnu, LERX, kanatlar (hareketli LEF/flaperon), uç füzeleri, yakıt tankları,
kuyruk, hava freni ve AB alevi görünür.

## Edge Cases
- Ana güç kapalıyken HUD/MFD/DED ve arka aydınlatma söner, lambalar kapanır.
- Kanopi havada açılamaz; iniş takımı yerde kaldırılamaz.
- Çarpmada uçuş donar, ekranda sebep yazar; R ile pist başına dönülür.

## Dependencies
`FlightModel` (uçuş), `World` (zemin/pist/güneş), `PixelFont` (tüm metinler), `MeshKit`
(geometri), `TexAtlas` (panel dokuları).

## Tuning Knobs
`assets/data/f16_config.json`: `camera.*`, `render.*`, `world.start_time_hours`.
Kokpit ölçüleri `Cockpit` sabitlerinde (göz uzayında metre); HUD camı `HUD_*`.

## Acceptance Criteria
Kanıt görüntüleri `production/qa/evidence/f16-cockpit/`:
1. Gün batımında pist başı varsayılan görünüm referans görselin düzenini taşır (01).
2. Havada göstergeler, HUD ve köşe paneli aynı değerleri gösterir (02, 06).
3. Konsollar ve gaz kolu/dirgen eldivenli ellerle görünür; vurgulama + ipucu çalışır (03, 04, 05).
4. Kanattan flap/hava freni görünür (08); gece pist ışıkları ve iniş ışığı (09); kanopi (10).
