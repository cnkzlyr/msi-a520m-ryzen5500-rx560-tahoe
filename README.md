# MSI A520M-A PRO + AMD Ryzen 5 5500 + RX 560 — macOS 26 Tahoe Rehberi

Bu depo, **MSI A520M-A PRO + AMD Ryzen 5 5500 (Cezanne) + ASUS Radeon RX 560 4 GB (Polaris 21 / Baffin)** masaüstü sistem üzerinde **macOS 26 Tahoe (`26.7.4 / 25G429`)** için çalışan **OpenCore 1.0.8 RELEASE EFI**'sini, online USB hazırlama rehberini, Windows + Fedora + macOS üçlü boot SSD aktarımını, **uygulamasız Safari e-İmza (AKİS + ArkSigner + Headless `eimza-tray.jar` + yerel HTTPS :5977 köprüsü)** kurulumunu, **UYAP Editör Modern (Java 14 shim + `.icns` ikonlar)**, **CanEditör** ve **görünmez smooth scroll** kurulum betiklerini içerir.

> [!NOTE]
> Güvenlik için `EFI/OC/config.plist` içindeki kişisel **SMBIOS seri numaraları temizlenmiştir** (`MLB`, `SystemSerialNumber`, `SystemUUID`, `ROM` → örnek/yer tutucu değerler). iCloud/iMessage kullanmadan önce `GenSMBIOS` ile kendi `MacPro7,1` değerlerinizi üretin.
> Büyük ikili dosyalar (`InstallAssistant.pkg`, `com.apple.recovery.boot`, `.dmg`, JRE) depoya konmamıştır; betikler gerekli tüm bileşenleri resmi adreslerinden **online** indirir.

---

## Donanım Özeti (Doğrulanan PCI/USB Kimlikleri)

| Bileşen | Donanım / Kimlik | Sürücü / Durum |
| :--- | :--- | :--- |
| **Anakart** | MSI A520M-A PRO (`1462:7C96`) | ✅ `SSDT-CPUR.aml` + `SSDT-EC-USBX-DESKTOP.aml` |
| **İşlemci** | AMD Ryzen 5 5500 (6C/12T, Cezanne) | ✅ AMD-OSX 25.x kernel yamaları + `ForgedInvariant 1.5.0` + `RestrictEvents 1.1.6` + `AppleMCEReporterDisabler 1.2` |
| **Ekran Kartı** | ASUS AMD Radeon RX 560 4 GB (`1002:67FF` rev `0xC1`) | ✅ Doğal Metal (`AMDMTLBronzeDriver`) + H.264/HEVC donanım hızlandırma (`AMDRadeonVADriver2`) + **1080p @ 120 Hz** + `WhateverGreen 1.7.1` |
| **Ses (Dahili + HDMI)** | Realtek ALC897 (`1022:15E3` / `1462:9C96`) + HDMI (`1002:AAE0`) | ✅ `SimpleHDA 1.0.3` + `SimpleHDA-HAL-1.0.3.pkg` + `AppleALC 1.9.8` (`alcid=98`, `shda-lang=tr`) |
| **Ethernet** | Realtek RTL8111/8168 Gigabit (`10EC:8168`) | ✅ `RealtekRTL8111 3.0.4` |
| **Bluetooth** | CSR8510 A10 USB Dongle (`0A12:0001`) | ✅ `BlueToolFixup 2.7.2` + `-btlfxallowanyaddr` + `USBMap.kext` (`XHC0 PRT1` dahili port) |
| **USB Portları** | AMD 500 Series (`PTXH`) + CPU (`XHC0`/`XHC1`) | ✅ Özel `USBMap.kext` (15 port sınırı uyumlu) |
| **Depolama** | Verbatim Vi550 S3 256 GB SATA SSD | ✅ `ThirdPartyDrives=true` (**TRIM aktif**) + `ExternalDiskIcons=true` |
| **E-İmza Token** | ARKSIGNER ARK-IMZA (`33B6:0001`) | ✅ `AKİS 6.8.13` (`libakisp11.dylib`) + `ArkSigner 2.3.17` + Headless `eimza-tray.jar` + **Safari HTTPS :5977 Köprüsü** |

---

## Depo Yapısı

| Klasör / Dosya | İçerik |
| :--- | :--- |
| [`EFI/`](EFI) | `ocvalidate` ile doğrulanmış **OpenCore 1.0.8 RELEASE** EFI (`EFI/OC` + `EFI/BOOT/BOOTx64.efi`), güncel 11 kext, TRIM + sessiz Apple logolu açılış |
| [`usb-kurulum/`](usb-kurulum) | Online/çevrimdışı USB hazırlama kılavuzu ([`USB-HAZIRLAMA.md`](usb-kurulum/USB-HAZIRLAMA.md)), `UnPlugged.command` ve Tahoe ses HAL paketi (`SimpleHDA-HAL-1.0.3.pkg`) |
| [`scripts/`](scripts) | Tek komutla veya adım adım SSD EFI, donanım kontrolü, e-İmza/Safari, UYAP Editör Modern + CanEditör ve gizli Mos kurulum betikleri |
| [`safari/`](safari) | Safari `avukat.uyap.gov.tr` HTTPS yönlendirme betiği (`uyap-safari-eimza.user.js`) |
| [`DOCS/`](DOCS) | [Donanım & EFI / BIOS Ayarları](DOCS/DONANIM-VE-EFI.md), [Safari E-İmza Mimarisi](DOCS/SAFARI-EIMZA.md), [Sorun Giderme](DOCS/SORUN-GIDERME.md) |

---

## Sıfırdan Kurulum Özeti

1. **BIOS Ayarları (MSI A520M-A PRO):** Ayrıntılar → [`DOCS/DONANIM-VE-EFI.md`](DOCS/DONANIM-VE-EFI.md).
2. **Online USB Hazırlama:** Büyük DMG saklamadan resmi Apple kurtarma imajıyla USB oluşturma → [`usb-kurulum/USB-HAZIRLAMA.md`](usb-kurulum/USB-HAZIRLAMA.md).
3. **macOS 26 Tahoe Kurulumu:** USB'den OpenCore ile başlatıp APFS bölümüne kurun.

---

## Kurulum Sonrası (Post-Install) — Tek Komut veya Adım Adım

Depoyu klonlayın (özel depo ise GitHub PAT veya SSH kullanın):
```bash
git clone https://github.com/cnkzlyr/msi-a520m-ryzen5500-rx560-tahoe.git ~/tahoe-desktop
cd ~/tahoe-desktop
chmod +x scripts/*.sh scripts/*.py
```

### Tüm Kurulumları Tek Komutla Yapmak
```bash
GITHUB_TOKEN="<GITHUB_TOKEN>" bash scripts/0-hepsi-kur.sh
```
*(Eğer yalnızca belirli bir adımı çalıştırmak isterseniz aşağıdan tek tek seçebilirsiniz.)*

### Adım 1: USB'siz SSD'den Açılış + TRIM + Üçlü Boot (macOS + Windows + Fedora)
```bash
bash scripts/1-ssd-efi-kur.sh
```
- `disk0s1` üzerindeki eski EFI'yi `~/Downloads/SSD_EFI_BACKUP_*` içine yedekler; **`EFI/Microsoft` (Windows)** ve **`disk0s3` (Fedora 45)** bölümlerine dokunmaz.
- `OpenCore 1.0.8 RELEASE` + `LauncherOption=Full` + `ThirdPartyDrives=true` (TRIM) + `ExternalDiskIcons=true` yükler.
- Eğer `disk0s1/EFI/fedora/grub.cfg` eski bozuk `grub>` kaydıysa otomatik olarak `/EFI/OC/OpenCore.efi`'ye zincirler.

### Adım 2: Donanım ve Sürücü Sağlık Kontrolü
```bash
bash scripts/2-donanim-kontrol.sh
```

### Adım 3: E-İmza (AKİS + ArkSigner + Uygulamasız `eimza-tray.jar` + Safari HTTPS Köprüsü)
```bash
bash scripts/3-eimza-safari-kur.sh
```
- **AKİS 6.8.13 (x86_64)** ve **ArkSigner** en güncel sürümleri resmi adreslerden indirip kurar.
- `Adalet Eimza.app` kurmadan yalnızca içindeki **`eimza-tray.jar`** + **Temurin JRE 21**'i `~/.eimza/` altına koyar ve Dock/menü çubuğu olmadan (`-Dapple.awt.UIElement=true`) `127.0.0.1:5976` üzerinde LaunchAgent olarak başlatır.
- Apple TLS kurallarına uygun yerel CA + `localhost` sertifikası (800 gün) üretip Keychain'e güvenilir olarak ekler; `5975` (HTTP) ve **`5977` (HTTPS)** çift yığınlı (`127.0.0.1` + `::1`) köprüyü LaunchAgent ile her açılışta otomatik başlatır.
- `~/Documents/SafariUserscripts/uyap-safari-eimza.user.js` betiğini yerleştirir ve App Store'dan ücretsiz **Userscripts** eklentisini açar. Ayrıntı: [`DOCS/SAFARI-EIMZA.md`](DOCS/SAFARI-EIMZA.md).

### Adım 4: UYAP Editör Modern & CanEditör
```bash
GITHUB_TOKEN="<GITHUB_TOKEN>" bash scripts/4-uyap-caneditor-kur.sh
```
- `cnkzlyr/uyap-editor-modern` macOS paketini indirir, boşluk bölünme hatasını düzeltir, Java 14 + Havelsan `MacFileUtils` için **`apple-eawt-shim.jar`** (`--patch-module java.desktop`) ekler ve yüksek çözünürlüklü macOS `.icns` simgelerini oluşturur.
- `cnkzlyr/caneditor` reposunu `uv` + izole Python 3.12 `.venv` ile `~/caneditor` altına kurar, kanun DB + şablonları oluşturup testleri çalıştırır.

### Adım 5: 120 Hz Akıcı Fare Kaydırma (Mac Mouse Fix 2.2.6)
```bash
bash scripts/5-mac-mouse-fix-kur.sh
```
- Ücretsiz açık kaynak **Mac Mouse Fix 2.2.6** kurar (`CVDisplayLink` 120 Hz senkronlu); orijinal macOS imleç hareketine hiç dokunmaz, ücretli v3 uyarılarını kapatır ve UYAP Java uygulamaları için `AppOverrides` (`smooth=false`) ekleyerek çift smooth scroll çakışmasını önler.

### Adım 6: Full RGB 4:4:4 Ekran Netliği (ASUS VA249HG HDMI YCbCr Düzeltmesi)
```bash
bash scripts/6-rgb-ekran-netlik-fix.sh
```
- HDMI üzerinden YCbCr TV modunda bulanık açılan **ASUS VA249HG** için Full RGB 4:4:4 EDID override (`/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-6b3/DisplayProductID-24de`, 120 Hz + HDMI ses korunur) yükler ve 1080p ekranda `AppleFontSmoothing=0` ayarlar.
- Safari'de 120 FPS için: *Ayarlar → İleri Düzey → Web geliştiricileri için özellikleri göster → Özellik Bayrakları → `Prefer Page Rendering Updates near 60fps`* seçeneğini kapatın.
