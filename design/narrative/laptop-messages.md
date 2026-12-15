# Laptop Mesajları (Hikâye)

> **Status**: Draft
> **Owner**: narrative-director / writer
> **Related**: `design/gdd/laptop-terminal.md`, `design/gdd/mission-system.md`, `design/gdd/game-flow.md`

Hikâye sadece laptopa gelen mesajlarla anlatılır. İki gönderen vardır:

- **Necdet Kaya (Patron)** — Kuzgun Hava Taşımacılık'ın sahibi. Eski kargo
  pilotu, altmışlarında. Kısa cümleler, kuru ama sıcak bir mizah, pilotluğa
  saygı. Oyuncuya "çaylak" der; son görevden sonra "Kaptan".
- **GÖREV-SİS** — şirketin otomatik görev sistemi. Büyük harfli başlık, kısa,
  duygusuz, bilgi verir.

Adı geçen ama görünmeyen karakter: **Selma**, şirketin teknisyeni (uçakları
o hazırlar). Dünya: küçük bir vadi bölgesi, Akçaköy, Kartal Sırtı'ndaki eski
radar, Dere Vadisi.

Kurallar: gövde en fazla 12 satır × 51 karakter (laptop ayrıntı paneli, başlık satırlarından sonra kalan alan; daha uzunsa kaydırılır). Konu
en fazla 24 karakter. `{...}` yer tutucuları görev/uçak verisinden doldurulur.

## Mesaj listesi

| id | Gönderen | Gün | Tetikleyici | Teslimde okundu mu? |
|---|---|---|---|---|
| `msg_welcome` | Patron | 1 | yeni oyun | hayır |
| `msg_m1_brief` | GÖREV-SİS | 1 | yeni oyun | hayır |
| `msg_accept_{mission_id}` | GÖREV-SİS | aynı | görev kabul (her kabulde değil, görev başına ilk kabulde) | **evet** (gürültü yapmasın) |
| `msg_m1_done` | Patron | 2 | Köy Teslimatı ilk tamamlanış, hangara dönüşte | hayır |
| `msg_m2_brief` | GÖREV-SİS | 2 | aynı | hayır |
| `msg_m2_done` | Patron | 3 | Keşif Uçuşu ilk tamamlanış | hayır |
| `msg_m3_brief` | GÖREV-SİS | 3 | aynı | hayır |
| `msg_m3_done` | Patron | 4 | Kurtarma ilk tamamlanış | hayır |
| `msg_finale` | GÖREV-SİS | 4 | aynı | hayır |
| `msg_crash_{mission_id}` | Patron | aynı | o görevde ilk çarpma (OUTBOUND) | hayır |
| `msg_hard_landing` | Patron | aynı | ilk SERT iniş (oyun boyunca bir kez), hangara dönüşte | hayır |
| `msg_abort` | GÖREV-SİS | aynı | görev iptali (her seferinde, eskisinin yerine) | hayır |
| `msg_replay_done` | GÖREV-SİS | aynı | tamamlanmış görevin tekrar uçuşu bitince (her seferinde, eskisinin yerine) | hayır |

"Gün" sadece listedeki etikettir; oyunda takvim yoktur. Gün = tamamlanan
hikâye görevi sayısı + 1.

## Metinler

### `msg_welcome` — Patron
**Konu:** Hoş geldin, çaylak

```
Hoş geldin. Kuzgun Hava küçük bir şirket: üç uçak,
bir hangar, bir teknisyen ve ben. Lüks yok, maaş
da konuşmayalım. Ama her uçuş birinin işine yarar.

İşleri bu laptoptan alacaksın. Görevler sekmesine
bak, ilkini kabul et, pistteki uçağa yürü.
Serçe'yi Selma dün gece yağladı. Kırma.

— Necdet
```

### `msg_m1_brief` — GÖREV-SİS
**Konu:** YENİ GÖREV: Köy Teslimatı

```
GÖREV AÇILDI: KÖY TESLİMATI
UÇAK: SERÇE (EĞİTİM)
HEDEF: AKÇAKÖY · 049° · 3.6 KM
İRTİFA: 150 M (80–300 M)

KOLİ, HEDEF ÜSTÜNDEN GEÇİŞTE OTOMATİK BIRAKILIR.
```

### `msg_accept_{mission_id}` — GÖREV-SİS
**Konu:** KABUL: {title}

```
GÖREV KABUL EDİLDİ: {TITLE}
UÇAK {AIRCRAFT} PİSTTE HAZIR. BEACON AÇIK.
HANGARDAN ÇIK, SARI ÇİZGİYİ TAKİP ET.
```

### `msg_m1_done` — Patron
**Konu:** Akçaköy aradı

```
Sağlık ocağından aradılar, koli sağlam inmiş.
Muhtar da aradı, uçağın sesinden tavukların
yumurtlamadığını söyledi. Bu da bir başarıdır.

Yarın işi büyütüyoruz. Selma, Doğan'ı hazırladı.
Eski bir savaş uçağı, silahları sökülü; hızlı ve
sinirli. Ona saygı göster, o da sana gösterir.

— Necdet
```

### `msg_m2_brief` — GÖREV-SİS
**Konu:** YENİ GÖREV: Keşif Uçuşu

```
GÖREV AÇILDI: KEŞİF UÇUŞU
UÇAK: DOĞAN (SAVAŞ, SİLAHSIZ)
HEDEF: KARTAL SIRTI · 325° · 9.7 KM
İRTİFA: 2200 M (1900–2600 M)

SIRT BULUT KATININ İÇİNDE. BULUT ÜSTÜNE ÇIK.
FOTOĞRAF, HEDEF ÜSTÜNDEN GEÇİŞTE OTOMATİK.
```

### `msg_m2_done` — Patron
**Konu:** Fotoğraflar güzel

```
Radar istasyonunun fotoğrafları gelmiş. Bulutların
üstünde güneşi görmek güzeldi, değil mi? Ben ilk
kez gördüğümde senden gençtim.

Kötü haber: dün geceki yağmur Dere Vadisi'ni su
altında bıraktı, köprü gitti. Katır'ı yükledik.
Ağırdır, geç döner, erken düşünmen gerekir.

— Necdet
```

### `msg_m3_brief` — GÖREV-SİS
**Konu:** YENİ GÖREV: Kurtarma

```
GÖREV AÇILDI: KURTARMA
UÇAK: KATIR (NAKLİYE)
HEDEF: DERE VADİSİ · 129° · 7.7 KM
İRTİFA: 120 M (60–250 M)
KOŞUL: HIZ ≤ 75 M/S

VADİYE ALÇAKTAN GİR. YAMAÇLARA DİKKAT.
```

### `msg_m3_done` — Patron
**Konu:** Kaptan

```
Vadiden haber geldi: herkes iyi, malzeme yerinde.
Üç uçak, üç iş, sıfır hurda. Bu şirkette bunu
benden başka yapan olmamıştı.

Artık sana çaylak demeyeceğim, Kaptan.
Yakında başka pilotlar da gelecek; onlara
pisti sen göstereceksin.

— Necdet
```

### `msg_finale` — GÖREV-SİS
**Konu:** TÜM GÖREVLER TAMAM

```
AKTİF HİKÂYE GÖREVİ YOK.
TAMAMLANAN GÖREVLER "TEKRAR UÇ" İLE UÇULABİLİR.
YENİ GÖREVLER YAKINDA.
```

### `msg_crash_koy_teslimati` — Patron
**Konu:** Serçe hakkında

```
Selma Serçe'yi tarladan topluyor. Ses etmiyor ama
yüzünden anlıyorum. Herkes bir kez düşer, çaylak.
Önemli olan ikincisinde gazı tam açmak.
Görev hâlâ seni bekliyor.

— Necdet
```

### `msg_crash_kesif_ucusu` — Patron
**Konu:** Doğan hakkında

```
Doğan hızlıdır ama dağ ondan daha inatçıdır.
Bulutun içindeyken MFD'ye bak, gözüne değil.
Tekrar dene.

— Necdet
```

### `msg_crash_kurtarma` — Patron
**Konu:** Katır hakkında

```
Katır'ı döndürmek gemi döndürmek gibidir: dönüşe
yamaçtan çok önce başla. Vadidekiler hâlâ
bekliyor. Tekrar yükledik.

— Necdet
```

### `msg_hard_landing` — Patron
**Konu:** O iniş

```
Selma lastikleri değiştirirken bir şey söylemedi
ama kahvesini yarım bıraktı. Piste uçak indirmek
yere uçak bırakmak değildir. Gazı kıs, burnu
tut, piste "otur". Bir dahaki sefere.

— Necdet
```

### `msg_abort` — GÖREV-SİS
**Konu:** GÖREV İPTAL

```
GÖREV İPTAL EDİLDİ: {TITLE}
GÖREV LİSTEDE TEKRAR AÇIK.
```

### `msg_replay_done` — GÖREV-SİS
**Konu:** TEKRAR UÇUŞ TAMAM

```
TEKRAR UÇUŞ TAMAMLANDI: {TITLE}
KAYIT GÜNCELLENDİ.
```

## Veri dosyası (öneri: `data/messages.json`)

Her kayıt: `id`, `sender` (`patron` | `gorev_sis`), `day`, `subject`, `body`,
`trigger` (`new_game` | `accept:<mission_id>` | `complete:<mission_id>` |
`crash:<mission_id>` | `hard_landing` | `abort` | `replay_done`), `auto_read` (bool),
`replace_previous` (bool; `msg_abort` ve `msg_replay_done` için true).
Metinler yukarıdaki bloklardan aynen alınır.
