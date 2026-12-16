# F-16C Uçuş Modeli

## Overview
`src/f16/flight/flight_model.gd` (`FlightModel`) F-16C Block 50 için yarı-gerçekçi, fly-by-wire
bir uçuş modelidir. Sahne ağacından bağımsızdır; tüm sayılar `assets/data/f16_config.json`
dosyasının `flight` bölümünden gelir. 120 Hz fizik adımında çalışır. Testler:
`tests/unit/flight/flight_model_test.gd` (11 test).

## Player Fantasy
Uçak ağır ama itaatkâr hissettirir: çubuk bırakılınca FLCS uçuş yolunu korur, sert çekişte
9 G'de duvara dayanır, yavaşta burun düşer. Kalkış için gazı açıp hız kazanmak, inişte
hız ve çöküş oranını yönetmek gerekir.

## Detailed Rules
- **Eksenler:** -Z burun, +Y yukarı, +X sağ kanat. Pilot girdisi `pitch/roll/yaw ∈ [-1, 1]`.
- **Pitch (havada):** G komutu. Nötr çubuk = `cos(yunuslama) · yatış_telafisi` G (65° yatışa
  kadar irtifa korunur). Çubuk çekildikçe komut `g_limit_pos`'a, itildikçe `g_limit_neg`'e gider.
- **Pitch (yerde):** oran komutu (kalkışta burnu kaldırmak için).
- **Roll/Yaw:** oran komutu; kumanda etkinliği dinamik basınçla ölçeklenir.
- **FLCS sınırlayıcıları:** AoA `alpha_limit_rad` üstünde pitch komutu kesilir; G sınırına
  yaklaşınca çekiş azaltılır; kayma (β) yaw ile otomatik sönümlenir.
- **Yer:** takım aşağı-kilitliyken teker koşusu (yanal kayma yok, yuvarlanma sürtünmesi +
  fren). Burun tekerleği dümen ve A/D ile döner. Kuyruk sürtme açısının üstüne çıkılamaz.
- **Çarpma:** takımsız temas, `crash_sink_rate_ms` üstü çöküş, `crash_bank_deg` üstü yatış,
  burun önce temas, pist dışında hızlı temas ya da araziye çarpma. R ile pist başına dönülür.
- **Sistemler:** motor `spool_rate_per_s` ile gaz koluna yaklaşır (AB'de 1.6×). Takım, flap ve
  hava freni kendi geçiş süreleriyle hareket eder. FUEL MASTER kapalıysa motor söner.

## Formulas
- Yoğunluk: `ρ = ρ0 · e^(−h / H)` (`sea_level_rho`, `rho_scale_height_m`)
- Dinamik basınç: `q = ½ ρ V²`
- Kaldırma: `L = q S C_L`, `C_L = cl0 + cl_alpha · α + cl_flaps · flap` (α > `alpha_stall_rad`
  sonrası C_L düşer)
- Sürükleme: `D = q S C_D`, `C_D = cd0 + k C_L² + cd_wave_max · smoothstep(0.85, 1.05, M) +
  cd_gear · takım + cd_flaps · flap + cd_airbrake · frenler`
- İtki: MIL altı `T = T_mil (idle + (1−idle) x^1.6)`, `x = gaz / throttle_mil`; MIL üstü
  `T = lerp(1.08 T_mil, T_ab, x_ab)`; irtifa çarpanı `(ρ/ρ0)^0.7`
- Kumanda etkinliği: `auth = clamp(q / q_full_authority_pa, 0.04, 1)`
- Pitch oranı (havada): `q̇_cmd = clamp((G_cmd − G) · g_command_gain, −max, +max)`
- Normal yük: `G = (aerodinamik kuvvet · gövde_Y) / (m g)`

## Edge Cases
- Hız < 1 m/s: α ve β sıfır kabul edilir (bölme hatası yok).
- Yakıt biterse motor `fuel_cutoff` gibi söner; tekrar yakıt verilince gaz > 0 ile yeniden çalışır.
- Yerde iniş takımı kolu kaldırılamaz (WOW kilidi) — kokpit kolu geri iter.
- Kanopi yalnız yerde açılır; havada açık kalırsa kapanır.

## Dependencies
- `World.height_at()` ve `World.is_runway()` (zemin yüksekliği, pist yüzeyi).
- Kokpit kumandaları (`Cockpit.apply_control`) takım/flap/fren/yakıt durumunu değiştirir.

## Tuning Knobs
`assets/data/f16_config.json` → `flight`: kütle ve yakıt, aerodinamik katsayılar, itki,
oran sınırları, `g_command_gain`, takım/flap/fren süreleri, çarpma eşikleri. Kamera:
`camera` (FOV, hassasiyet, bakış sınırları). Görüntü: `render` (piksel ölçeği, dither, renk
seviyesi). Dünya: `world` (başlangıç saati, havada başlama irtifası/hızı, pist ölçüleri).

## Acceptance Criteria
- Tam AB ile 3000 m pist içinde kalkılır (test).
- Nötr çubukla düz uçuşta 20 sn'de irtifa ±150 m korunur (test).
- Tam çekişte G < 10, > 6 (test). Sağa yatış pozitif yatış verir (test).
- Takımsız temas ve 8 m/s çöküş çarpma; 1.5 m/s çöküş güvenli iniş (test).
- Hava freni yavaşlatır, yakıt kesilince itki sıfırlanır, motor kademeli hızlanır (test).
- Uçak tırmanırken HUD, altimetre ve köşe panelindeki irtifa aynı anda artar (ekran görüntüsü).
