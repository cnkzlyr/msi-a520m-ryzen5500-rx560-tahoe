# Sorun Giderme (Troubleshooting)

## 1. USB Çıkınca `grub>` Çıkıyor veya OpenCore Açılmıyor
- Sebep: MSI BIOS NVRAM'ında henüz `OpenCore` UEFI kaydı oluşmamıştır veya eski `disk0s1/EFI/fedora` kaydı 1. sıradadır.
- Çözüm:
  1. `bash scripts/1-ssd-efi-kur.sh` çalıştırın (`disk0s1/EFI/fedora/grub.cfg` otomatik `/EFI/OC/OpenCore.efi`'ye zincirlenir ve `LauncherOption=Full` aktiftir).
  2. İlk açılışta **F11** ile `OpenCore` (veya USB'deki `OpenCore SSD`) bir kez çalıştırıldığında MSI BIOS NVRAM'ına kalıcı `OpenCore` kaydı yazılır.

## 2. Safari'de UYAP Hâlâ `Load failed` Veriyor
- Kontrol 1: Arka plan servisleri çalışıyor mu?
  ```bash
  lsof -iTCP:5975,5976,5977 -sTCP:LISTEN -n -P
  ```
- Kontrol 2: Yerel CA sertifikası güvenilir mi?
  ```bash
  curl -sS https://localhost:5977/api/v1/signature/getCertificates
  ```
  Eğer SSL hatası veriyorsa: `security add-trusted-cert -r trustRoot -k ~/Library/Keychains/login.keychain-db ~/.eimza/tls/ca-cert.pem`
- Kontrol 3: **Safari > Ayarlar > Genişletmeler > Userscripts** açık ve `avukat.uyap.gov.tr` izni **"Her Zaman İzin Ver"** olmalı; ayrıca Userscripts dizini `~/Documents/SafariUserscripts` olarak seçili olmalı.

## 3. UYAP Doküman Editörü Açılmıyor (`NoClassDefFoundError: com/apple/eawt/OpenFilesHandler`)
- Sebep: Havelsan `MacFileUtils`, Java 8'den kalan `com.apple.eawt` sınıflarını çağırır; Java 14 bunu kaldırmıştır.
- Çözüm: `scripts/4-uyap-caneditor-kur.sh` betiği `apple-eawt-shim.jar` üretip `--patch-module java.desktop=...` ve `--add-exports java.desktop/com.apple.eawt=ALL-UNNAMED` ile otomatik çözer.

## 4. Mos Smooth Scroll Çalışmıyor
- *Sistem Ayarları > Gizlilik ve Güvenlik > Erişilebilirlik* altında **Mos** iznini bir kez kapatıp açın, ardından servisi yenileyin:
  ```bash
  launchctl kickstart -k "gui/$(id -u)/local.smoothscroll.daemon"
  ```
