# Game Brief: Pilot Adayı (çalışma adı)

<!-- Tasarım kaydı. Proje modes.rigor ayarlanmamış (varsayılan: minimal), bu
yüzden bu brief tasarımın ana kaydıdır. Kodlayıcının doğrudan uygulayabilmesi
için sistem ayrıntıları design/gdd/ altındaki GDD'lerde verildi; index:
design/gdd/systems-index.md -->

## In your words

> Godot 4.8 (GL Compatibility) ile PC için, birinci şahıs 3B bir pilotluk oyunu geliştir. Oyun tek kişilik başlar, çok oyunculu mod tek kişilik tamamlandıktan sonra eklenecek.
>
> ## Oyun konsepti
> - Oyuncu küçük bir hava taşımacılık şirketinde yeni bir pilottur.
> - Görevler hangardaki bir laptop üzerinden verilir. Para ve uçak ilerlemesi yoktur, sadece görevler vardır.
> - Hikâye, patronun ve görev sisteminin laptop ekranında gelen mesajlarıyla anlatılır.
> - Uçaklar: eğitim, nakliye ve savaş uçağı. Her birinin hızı, dönüş kabiliyeti, dış görünümü ve kokpit düzeni farklıdır.
>
> ## Akış
> 1. Hangarda 3B olarak başlanır. Oyuncu hangarda yürür.
> 2. Hangardaki laptopa yaklaşılıp tıklanır. Laptop ekranında mesajlar ve görev listesi görünür.
> 3. Bir görev seçilir.
> 4. Hangardan çıkılıp pistteki seçilen uçağa yürünür.
> 5. Uçağa binilir, kokpitte oturulur.
> 6. Görev uçulur: hedef noktaya varılır, görev tamamlanır.
> 7. Üsse dönülür, yeni görev seçilebilir.
>
> ## Görsel ve piksel tarzı
> - Tam ekran çözünürlüğü 1920×1080. Ancak dünya ve kokpit 480×270 bir SubViewport içinde çizilir ve tam sayı katıyla (4×) büyütülür. Böylece pikseller 4 piksellik bloklar halinde belirgin olur. Piksel çözünürlüğü tek bir sabitle değiştirilebilir olmalı.
> - Doku filtresi nearest. Düşük poligonlu, düz renkli 3B modeller.
> - Gökyüzü soluk mavi-gri, bulutlu. Sis hafif.
> - Dünya: tepeli-vadili arazi, tarlalar, yollar, nehir, kasabalar, ağaçlar ve bulut katı. Pilot bulutların üstüne çıkabilmeli.
>
> ## Kokpit (tamamen 3B, pilotun başına bağlı)
> - Gösterge paneli, glare shield, yan konsollar, kanopi rayları ve bow 3B nesneler.
> - Üç MFD ekranı (sol, orta, sağ) parlayan bir görüntü gösterir: uçağın ve hedefin konumunu gösteren küçük bir harita.
> - Pilotun elleri ve bacakları görünür. Sol el gaz kolunu, sağ el dirgeni tutar. Gaz kolu gaz oranına göre, dirgen klavye girdisine göre hareket eder.
> - Kokpit iç mekânı kameraya bağlıdır: pilot başını çevirince iç mekân onunla döner.
> - HUD (nişangâh, pitch merdiveni, ufuk, pusula, hız ve irtifa şeritleri, gaz) ekrana sabit 2B bir katmandır. Başı çevirince HUD kaymaz.
>
> ## Kontroller
> - W/S: burun yukarı-aşağı. A/D: yan yatış. Q/E: gaz azalt-artır.
> - Fare: pilotun başını sağa-sola ve yukarı-aşağı çevirir. C tuşu bakışı merkeze alır. ESC fareyi serbest bırakır, ekrana tıklamak tekrar yakalar.
> - Hangarda yürüme ve laptopla etkileşim için fare ve klavye kullanılır (tasarımı ayrıca belirlenecek).
>
> ## Uçuş
> - Her uçağın hız, dönüş ve kütle farkı olur. Gaz yumuşak değişir.
> - Motor egzozundan beyaz iz bırakılır, iz zamanla kaybolur.
> - Yere çarpınca uçak durur. Hedefe ulaşılınca görev tamamlanır.
>
> ## Görevler
> - Görevler laptopta listelenir. Her görevin başlığı, kısa açıklaması, hedef konumu ve yükseklik bilgisi olur.
> - Mevcut görevler: Köy Teslimatı, Keşif Uçuşu, Kurtarma.
> - Görev tamamlanınca sıradaki görev açılır.
>
> ## Teknik durum
> - Proje klasörü: C:\Users\Ahmet Alp\Documents\uçmalı\uc3d\
> - Dosyalar: project.godot, main.tscn, main.gd (akış, girdi, pipeline), terrain.gd (arazi), plane.gd (uçak fiziği ve dış model), cockpit.gd (3B kokpit), hud.gd (2B HUD), mfd.gd (MFD haritası).
> - Eski uçmalı klasörü kullanılmıyor.
>
> ## Sonraki adımlar
> 1. Hangar sahnesi: 3B yürüme ve laptopa tıklama.
> 2. Laptop mesaj ve görev ekranı.
> 3. Hangardan piste yürüme ve uçağa binme.
> 4. Görev dönüş akışı ve görev listesinin laptopta güncellenmesi.
> 5. Çok oyunculu mod (tek kişilik tamamlandıktan sonra).
>
> Ek (2026-12-15): piste gerçek inişyapıcaz

**Pitch:** Küçük bir hava taşımacılık şirketinin çaylak pilotu olarak hangarda laptoptan görev alır, pistteki uçağına yürür, piksel piksel bir dünyanın üstünde, bulutların içinden geçerek hedefe uçarsın.

**Genre:** Birinci şahıs, arcade uçuş + yürüyerek keşif (görev tabanlı, tek kişilik).

**Controls:** Yürürken WASD hareket, fare bakış, Shift koşu, sol tık / E etkileşim. Uçarken W/S burun, A/D yatış, Q/E gaz, fare baş çevirme, C bakışı ortalar, ESC fareyi bırakır. Ayrıntı: `design/gdd/on-foot-controller.md`, `design/gdd/aircraft-flight-model.md`.

**Question:** Hangarda yürüyüp görev almak ve uçağa yürümek, uçuşun kendisini "benim işim" hissine çeviriyor mu; yoksa uçağa giden yol sıkıcı bir bekleme mi?

**Hooks:** Tek bir kesintisiz birinci şahıs kamera: hangarda yürüyen göz, kokpitte oturan göz. Hikâye bir laptopun e-posta kutusundan gelir. Her şey 480×270 piksel bloklarla çizilir.

**Intent:** soft or no failure *(provisional)*: çarpma sadece görevi düşürür, ceza yoktur.

## Look and references
- Look: 480×270 çizilip 4× büyütülen, nearest filtreli, düz renkli low-poly 3B. Soluk mavi-gri bulutlu gök, hafif sis. Hangar sıcak sarı lamba ışıklı, beton zemin, sarı çizgiler. İmza detay: laptop ekranının karanlık hangarda yeşilimsi parlaması ve okunmamış mesajda yanıp sönen LED.
- References: piksel-3B görünüm için PS1 dönemi düşük çözünürlüklü 3B oyunlar *(guessed)*.
- View: 3D · Camera: birinci şahıs, yürürken göz yüksekliği 1.62 m, FOV 70°; kokpitte FOV 75°.

## First minute
Oyuncu hangarda, sırtı kapıya dönük, karşısındaki masada ekranı parlayan ve LED'i yanıp sönen laptopu görür. Ekranın altında "WASD yürü · Fare bak" ipucu 6 saniye kalır. Masaya yürüyüp laptopa bakınca "[Sol tık / E] Laptopu kullan" belirir. Tıklayınca kamera ekrana yaklaşır; patronun "Hoş geldin çaylak" mesajı açık gelir. Görevler sekmesinde tek açık görev Köy Teslimatı'dır; "Görevi kabul et" denince uçağın pistte hazır olduğu mesajı düşer. Oyuncu dönünce açık hangar kapısından pistteki turuncu-beyaz Serçe'yi ve yanıp sönen beaconını görür. Kanca, kapıdan çıkıp uçağa doğru yürüdüğü bu ilk 50-60. saniyedir.

## Challenge
İlk zorluk 1.-3. dakikada kalkışta gelir: gazı tam açmadan burnu kaldırmak uçağı kalkış hızına ulaşmadan pist sonuna götürür ve çarpma görevi düşürür. Dönüşte ikinci zorluk iniştir: Katır ve Doğan'da 3° süzülüşte dikey hız sert iniş sınırına yakın olduğundan temastan önce burun kaldırılmalıdır (flare). Kayıp sadece görevin tekrarlanmasıdır (hangara dönülür, mesaj alınır). Görev 2 bulutların üstünde (1900-2600 m) dar bir irtifa bandı ve hızlı, hassas bir jet ister; görev 3 vadide alçak (60-250 m) ve yavaş (≤75 m/s) bir geçiş ister, ağır nakliye uçağıyla tepelere çarpmadan.

## Core loop
- Hangarda laptoptan yeni mesajı oku, görevi kabul et.
- Pistteki uçağa yürü, bin, kalk, hedef silindirine gir (görev tamamlanır).
- Üsse dön; hangarda yeni mesaj ve açılan görev seni bekler.

## Goal & fail state
- Amaç: üç görevi sırayla tamamlamak (Köy Teslimatı → Keşif Uçuşu → Kurtarma); üçüncüsünden sonra patronun kapanış mesajı gelir.
- Başarısızlık: yere/araziye çarpma ya da görevi iptal etme. Görev kilitli kalmaz, hangara dönülür ve aynı görev yeniden alınabilir.

## Features
- [ ] Hangar sahnesi: birinci şahıs yürüme, laptopa bakıp tıklama (`on-foot-controller.md`, `hangar-and-base-layout.md`)
- [ ] Laptop ekranı: Mesajlar ve Görevler sekmeleri, görev kabulü (`laptop-terminal.md`, `design/narrative/laptop-messages.md`)
- [ ] Hangardan piste yürüme, seçili uçağı işaretleme, uçağa binme (`on-foot-controller.md`, `game-flow.md`)
- [ ] Görev sistemi: 3 görev, hedef silindiri, kilit açma, kayıt (`mission-system.md`)
- [ ] Görev dönüş akışı: üsse dönüş, piste gerçek iniş, hangara geçiş, laptopta güncelleme (`landing-system.md`, `game-flow.md`)
- [ ] Üç uçak için ayrı uçuş değerleri (`aircraft-flight-model.md`)
- [x] Uçuş, 3B kokpit, HUD, MFD, arazi, piksel pipeline (kullanıcının bilgisayarındaki uc3d projesinde mevcut)

## Your systems
- hangar sahnesi (3B yürüme, laptopa tıklama) · in the slice
- laptop mesaj ve görev ekranı · in the slice
- hangardan piste yürüme ve uçağa binme · in the slice
- görev dönüş akışı ve görev listesinin güncellenmesi · in the slice
- piste gerçek iniş · in the slice
- üç uçak tipi (hız, dönüş, kütle) · in the slice
- motor egzoz izi · in the slice
- çok oyunculu mod · later

## Keep
-

## Avoid
- Otomatik iniş yok: piste gerçek iniş yapılır *(you said: "piste gerçek iniş yapıcaz")*.
- Para ve uçak ilerlemesi yok, sadece görevler var *(you said)*.
- Eski "uçmalı" klasörü kullanılmıyor *(you said)*.
- HUD başla birlikte kaymaz, ekrana sabittir *(you said)*.

## Out of scope
- Çok oyunculu mod: tek kişilik tamamlandıktan sonra (Sonraki adımlar 5).
- Para, mağaza, uçak satın alma/yükseltme.
- Silah ve muharebe (savaş uçağı silahsız keşif için kullanılır).

## Build order
1. Hangar sahnesi + yürüme + laptopa tıklama (en riskli: iki kamera modu ve aynı piksel pipeline).
2. Laptop mesaj/görev ekranı ve görev kabulü.
3. Piste yürüme, seçili uçağın işaretlenmesi, uçağa binme geçişi.
4. Görev hedef silindiri, tamamlanma, üsse dönüş, piste iniş ve laptop güncellemesi.
5. Üç uçağın değerlerini veri dosyasına taşıyıp ayarlama.
6. Çok oyunculu (sonra).

---
**Kill condition:** İki ayar turundan sonra hangardan uçağa yürüyüş hâlâ "bekleme" gibi geliyorsa uçak hangar kapısının önüne alınır *(guessed)*.

**Who it's for / what they feel:** Kısa, sakin uçuşlar seven tek kişilik oyuncular; "küçük bir şirkette gerçek bir işim var" hissi *(guessed)*.

**Games you love / don't:** —
