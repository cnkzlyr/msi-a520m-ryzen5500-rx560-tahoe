# Donanım, BIOS Ayarları ve OpenCore EFI Detayları

## MSI A520M-A PRO BIOS Ayarları

| Ayar | Önerilen Değer |
| :--- | :--- |
| **Fast Boot** | Disabled |
| **Secure Boot** | Disabled |
| **CSM / UEFI Mode** | UEFI Only |
| **Above 4G Decoding** | Enabled |
| **Re-Size BAR Support** | Disabled *(veya `config.plist` `ResizeAppleGpuBars = 0`)* |
| **SATA Mode** | AHCI |
| **XHCI Hand-off** | Enabled |
| **SVM Mode (Sanallaştırma)** | Enabled |
| **Serial / Parallel Port** | Disabled |

---

## Yüklü OpenCore & Kext Sürümleri (`OpenCore 1.0.8 RELEASE`)

| Bileşen | Sürüm | Görev |
| :--- | :--- | :--- |
| **OpenCore** | `1.0.8 RELEASE` | Bootloader (`LauncherOption=Full`, `Timeout=5`, sessiz Apple logolu açılış) |
| `Lilu.kext` | `1.7.2` | Çekirdek yama motoru |
| `VirtualSMC.kext` | `1.3.8` | SMC emülasyonu |
| `WhateverGreen.kext` | `1.7.1` | ASUS Radeon RX 560 4 GB (Polaris 21 / Baffin) — Metal + 120 Hz + H.264/HEVC |
| `AppleALC.kext` | `1.9.8` | Realtek ALC897 ses (`layout-id = 98`) |
| `SimpleHDA.kext` | `1.0.3` | macOS 26 Tahoe yerleşik HDA desteği (`MinKernel=25.0.0`, `shda-lang=tr`) |
| `RealtekRTL8111.kext` | `3.0.4` | Gigabit Ethernet (`10EC:8168`) |
| `RestrictEvents.kext` | `1.1.6` | `MacPro7,1` bellek uyarısı susturma + `AMD Ryzen 5 5500` işlemci adı |
| `AppleMCEReporterDisabler.kext` | `1.2` | AMD sistemlerde MCE kernel panic engelleme |
| `ForgedInvariant.kext` | `1.5.0` | AMD Cezanne TSC senkronizasyonu |
| `BlueToolFixup.kext` | `2.7.2` | CSR8510 A10 USB Bluetooth (`-btlfxallowanyaddr`) |
| `USBMap.kext` | `1.0` | MSI A520M-A PRO özel USB port haritası (`PTXH`, `XHC0`, `XHC1`) |

### Neden `AMDRyzenCPUPowerManagement` / `SMCAMDProcessor` Eklenmedi?
Upstream sürümleri 2024'ten beri güncellenmediği için macOS 26 Tahoe (Darwin 25.x) çekirdeğinde rastgele kernel panic ve uyku çökmesine yol açabilmektedir; sistem kararlılığı için bilinçli olarak hariç tutulmuştur.

### SSD Optimizasyonları (`config.plist`)
- **`ThirdPartyDrives = true`:** Verbatim Vi550 S3 SATA SSD üzerinde **TRIM** desteğini açar.
- **`ExternalDiskIcons = true`:** AMD 500-serisi SATA denetleyicisinin diski "harici" göstermesini düzeltir.
- **`AdviseFeatures = true`:** APFS ve modern macOS firmware özellik bildirimini açar.
- **`Misc -> Debug`:** `Target = 0`, `SysReport = false`, `AppleDebug = false`, `ApplePanic = false` — açılışta diske 256 KB log yazımını ve gecikmeyi kaldırır.
- **`boot-args`:** `alcid=98 shda-lang=tr -btlfxallowanyaddr` (`-v debug=0x100 keepsyms=1` kaldırıldı).

---

## Üçlü Boot Yapısı (macOS Tahoe + Windows + Fedora 45)
- `disk0s1` (209 MB EFI): `EFI/OC` (OpenCore), `EFI/Microsoft` (Windows), `EFI/Boot/bootx64.efi` (OpenCore).
- `disk0s3` (537 MB EFI): Çalışan Fedora 45 (`\EFI\fedora\shimx64.efi`) — OpenCore `Misc -> Entries` içinde **`Fedora Linux`** olarak doğrudan listelenir.
- `LauncherOption = Full` sayesinde OpenCore, MSI BIOS UEFI NVRAM boot listesine kendini 1. sıraya kaydeder.
