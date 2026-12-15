# Systems Index: Pilot Adayı (çalışma adı)

> **Status**: Draft
> **Created**: 2026-12-15
> **Last Updated**: 2026-12-15
> **Source Concept**: design/game-brief.md

---

## Overview

Birinci şahıs, tek kişilik, görev tabanlı bir pilotluk oyunu (Godot 4.8, GL
Compatibility, PC). Döngü: hangarda yürü → laptoptan görev al → pistteki
uçağa yürü ve bin → hedefe uç → üsse dön → yeni görev. Para ve ilerleme yok;
sadece üç görev ve laptop mesajlarıyla anlatılan kısa bir hikâye var. Uçuş,
kokpit, HUD, MFD, arazi ve piksel pipeline kullanıcının bilgisayarındaki
`uc3d` projesinde zaten var; bu index'teki yeni tasarımlar "Sonraki adımlar"
1–4'ü ve üç uçağın/görevin değerlerini kapsar.

**Tasarım katmanı notu:** `project.yaml` henüz `modes.rigor` içermiyor
(varsayılan `minimal`): bu tierde tasarım kaydı `design/game-brief.md`'dir ve
GDD zorunlu değildir. Kodlayıcının doğrudan uygulayabilmesi için GDD'ler yine
de 8 bölümle yazıldı.

**Ortak koordinat kuralı:** 1 birim = 1 m, +Y yukarı, kuzey = −Z, doğu = +X,
üs zemini y = 0, üs referans noktası (500, 0, −70). Ayrıntı:
`hangar-and-base-layout.md`.

---

## Systems Enumeration

| # | System Name | Category | Priority | Status | Design Doc | Depends On |
|---|-------------|----------|----------|--------|------------|------------|
| 1 | Oyun akışı (durum makinesi, biniş, dönüş) | Core | MVP | In Design | design/gdd/game-flow.md | 2, 3, 4, 5, 6 |
| 2 | Hangar ve üs yerleşimi | Core | MVP | In Design | design/gdd/hangar-and-base-layout.md | Arazi |
| 3 | Yürüme ve etkileşim | Gameplay | MVP | In Design | design/gdd/on-foot-controller.md | 2 |
| 4 | Laptop terminali (mesaj + görev ekranı) | UI | MVP | In Design | design/gdd/laptop-terminal.md | 5, 7, Pixel pipeline |
| 5 | Görev sistemi (+ kayıt) | Gameplay | MVP | In Design | design/gdd/mission-system.md | 6, 2, Arazi |
| 6 | Uçaklar ve uçuş modeli | Gameplay | MVP | In Design (mevcut `plane.gd` parametrelenir) | design/gdd/aircraft-flight-model.md | Arazi |
| 6b | Piste iniş | Gameplay | MVP | In Design | design/gdd/landing-system.md | 6, 2 |
| 7 | Laptop mesajları (hikâye) | Narrative | MVP | In Design | design/narrative/laptop-messages.md | 5 |
| 8 | Piksel pipeline (480×270 → 4×) | Core | MVP | Implemented (uc3d `main.gd`) | — (brief) | — |
| 9 | Arazi, bulut katı | Core | MVP | Implemented (uc3d `terrain.gd`); görev bölgeleri için ek gereksinim `mission-system.md`'de | — | — |
| 10 | 3B kokpit, HUD, MFD | UI | MVP | Implemented (uc3d `cockpit.gd`, `hud.gd`, `mfd.gd`); uçak başına farklar `aircraft-flight-model.md`'de | — | 6 |
| 11 | Ses (motor, adım, laptop) (inferred) | Audio | Vertical Slice | Not Started | — | 3, 6 |
| 12 | Çok oyunculu mod | Core | Full Vision | Not Started (tek kişilik bittikten sonra) | — | hepsi |

---

## Dependency Map

### Foundation Layer
- Piksel pipeline, Arazi, Hangar ve üs yerleşimi

### Core Layer
- Uçaklar ve uçuş modeli, Piste iniş, Yürüme ve etkileşim

### Feature Layer
- Görev sistemi, Oyun akışı

### Presentation Layer
- Laptop terminali, Laptop mesajları, Kokpit/HUD/MFD

### Polish Layer
- Ses, Çok oyunculu

---

## Recommended Build Order (kullanıcının "Sonraki adımlar" sırası)

1. Hangar sahnesi: `hangar-and-base-layout.md` + `on-foot-controller.md` + `game-flow.md` (HANGAR_WALK, LAPTOP girişi).
2. Laptop ekranı: `laptop-terminal.md` + `laptop-messages.md` + `mission-system.md` (kabul kısmı).
3. Piste yürüme ve binme: `game-flow.md` (BOARDING, EXITING) + `aircraft-flight-model.md` (biniş noktaları, park yerleri).
4. Görev dönüşü: `mission-system.md` (tamamlanma, kayıt) + `landing-system.md` (piste gerçek iniş) + `game-flow.md` (RETURNING).
5. Üç uçağın değerleri `data/aircraft.json`'a taşınır, `plane.gd` formüllere göre ayarlanır.

---

## High-Risk Systems

| Sistem | Risk | Önlem |
|---|---|---|
| Laptop arayüzü | 480×270'te Türkçe metnin okunurluğu | 5×7 bitmap font, Türkçe glifler kabul kriterinde; gerekirse arayüz için ayrı 2× ölçek (açık soru) |
| Görev bölgeleri | Prosedürel arazi Akçaköy düzlüğünü/Dere Vadisi'ni üretemeyebilir | `mission-system.md`'deki zemine göre (AGL) yedek kural |
| Oyun akışı | Tek sahnede iki kamera + yürüme gövdesi + uçak; yanlış kamera karesi | Kararma katmanı arkasında değişim; kabul kriteri |

---

## Progress Tracker

| GDD | Yazıldı | `/design-review` | Uygulandı |
|---|---|---|---|
| game-flow | ✓ | — | — |
| hangar-and-base-layout | ✓ | — | — |
| on-foot-controller | ✓ | — | — |
| laptop-terminal | ✓ | — | — |
| mission-system | ✓ | — | — |
| aircraft-flight-model | ✓ | — | — |
| landing-system | ✓ | — | — |

---

## Next Steps

- Her GDD için `/design-review design/gdd/<ad>.md`.
- `/setup-engine` ile `project.yaml`'a Godot 4.8 sabitlenmesi (bu PR'da yapılmadı; motor ayarı ayrı bir adım).
- Uygulama kullanıcının bilgisayarındaki `uc3d` projesinde, yukarıdaki sırayla.
