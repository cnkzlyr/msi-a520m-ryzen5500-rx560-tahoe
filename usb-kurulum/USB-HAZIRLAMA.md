# Online / Çevrimdışı macOS 26 Tahoe Kurulum USB'si Hazırlama

Bu depoda boyut nedeniyle Apple'ın ~900 MB kurtarma imajı (`BaseSystem.dmg`) veya 18 GB `InstallAssistant.pkg` dosyası yer almaz. Kurulum USB'sini dakikalar içinde resmi Apple sunucularından oluşturabilirsiniz.

## Yöntem 1: Online Recovery USB (En Hızlı — Yalnızca ~900 MB)

1. **OpenCorePkg** içindeki `macrecovery.py` ile macOS kurtarma imajını indirin:
   ```bash
   git clone --depth=1 https://github.com/acidanthera/OpenCorePkg.git /tmp/OpenCorePkg
   python3 /tmp/OpenCorePkg/Utilities/macrecovery/macrecovery.py \
     -b Mac-27AD2F918AE68F61 \
     -m 00000000000000000 \
     download
   ```
   *(Not: İnen `com.apple.recovery.boot` klasörünü USB'nin kök dizinine kopyalayın.)*

2. **USB Belleği Biçimlendirin (FAT32 / GUID):**
   - En az 4 GB (tercihen 32 GB) USB belleği **GPT + FAT32** (`OPENCORE` adıyla) biçimlendirin.
   - Bu depodaki [`EFI/`](../EFI) klasörünü USB köküne kopyalayın (`OPENCORE/EFI/BOOT` ve `OPENCORE/EFI/OC`).
   - İndirilen `com.apple.recovery.boot` klasörünü de USB köküne kopyalayın (`OPENCORE/com.apple.recovery.boot/`).

3. **Kişisel SMBIOS Ekleyin:**
   - `EFI/OC/config.plist` içindeki `PlatformInfo -> Generic` değerlerini (`MLB`, `SystemSerialNumber`, `SystemUUID`, `ROM`) [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) ile `MacPro7,1` seçerek doldurun.

4. **Kurulumu Başlatın:**
   - PC açılışında **F11** → USB bellek → OpenCore menüsünde `com.apple.recovery.boot` (macOS Recovery) seçin.
   - Disk İzlencesi'nde hedef bölümü **APFS** biçimlendirip macOS Tahoe'yu kurun.

---

## Yöntem 2: Çevrimdışı (UnPlugged) Kurulum (Ethernet/İnternet Olmadan)

Eğer elinizde Apple'dan indirilmiş `InstallAssistant.pkg` varsa:
1. USB bellekte ikinci bir **ExFAT** bölüm (`UNPLUGGED`) oluşturun.
2. `InstallAssistant.pkg` dosyasını ve bu klasördeki [`UnPlugged.command`](UnPlugged.command) betiğini `UNPLUGGED` bölümünün köküne kopyalayın.
3. Kurtarma (Recovery) ekranında Terminal'i açıp `/Volumes/UNPLUGGED/UnPlugged.command` çalıştırın; internet gerekmeden çevrimdışı kurulum başlar.

## Ses HAL Paketi (Kurulum Sonrası)
macOS 26 Tahoe'da AppleHDA kaldırıldığı için dahili Realtek ALC897 sesi `SimpleHDA.kext` + bu klasördeki [`SimpleHDA-HAL-1.0.3.pkg`](SimpleHDA-HAL-1.0.3.pkg) ile çalışır:
```bash
sudo installer -pkg usb-kurulum/SimpleHDA-HAL-1.0.3.pkg -target /
```
