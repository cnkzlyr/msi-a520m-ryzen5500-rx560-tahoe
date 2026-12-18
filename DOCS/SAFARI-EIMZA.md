# Safari'de `Adalet Eimza.app` Olmadan UYAP Avukat Portal E-İmza Mimarisi

## Sorun Neydi?
1. `https://avukat.uyap.gov.tr` sayfası, JavaScript içinden sabit olarak şifresiz **`http://localhost:5975/api/v1/signature/getCertificates`** (ve `/sign`, `/usb-stream`) adreslerine istek atar.
2. **Safari (WebKit Bug #171934)**, `https://` bir sayfadan şifresiz `http://localhost:5975` adresine giden istekleri ağa tek paket bile çıkarmadan **karışık içerik (mixed content)** diyerek engeller ve **`Load failed`** hatası verir.
3. Ayrıca resmi `Adalet Eimza.app` Dock/menü çubuğunda kalabalık yapar ve yalnızca IPv4 (`127.0.0.1:5975`) dinler.

---

## Uygulanan Çözüm (Her Açılışta Otomatik)

```
Safari (https://avukat.uyap.gov.tr)
   │  uyap-safari-eimza.user.js (Userscripts)
   │  http://localhost:5975/*  ──►  https://localhost:5977/*
   ▼
adalet-ipv6-bridge.py (LaunchAgent: local.adalet.eimza.ipv6bridge)
   │  TLS (UYAP Local E-Imza CA — macOS Keychain'de güvenilir)
   │  Dinler: 127.0.0.1:5977 + [::1]:5977 (HTTPS) ve 127.0.0.1:5975 + [::1]:5975 (HTTP)
   ▼
eimza-tray.jar + Temurin JRE 21 (LaunchAgent: local.adalet.eimza.headless)
   │  Dinler: 127.0.0.1:5976 (Adalet Eimza.app yok, Dock simgesi yok)
   ▼
/usr/local/lib/libakisp11.dylib (AKİS 6.8.13) + ARKSIGNER ARK-IMZA USB Token
```

## Kurulum Adımları
1. `bash scripts/3-eimza-safari-kur.sh` çalıştırın.
2. Açılan **Keychain Güven** penceresinde `UYAP Local E-Imza CA` sertifikasını onaylayın.
3. Mac App Store'dan ücretsiz **Userscripts** (`id1463298887`) eklentisini indirin:
   - Uygulamada *"Set Userscripts Directory"* → **`Belgeler / SafariUserscripts`** seçin.
   - **Safari > Ayarlar > Genişletmeler > Userscripts**'i açıp `avukat.uyap.gov.tr` (veya tüm siteler) için **Her Zaman İzin Ver** seçin.
4. `avukat.uyap.gov.tr` sayfasını yenileyip **Adalet E-İmza ile Giriş**'e tıklayın.

## Doğrulama Komutu
```bash
curl -sS -H "Origin: https://avukat.uyap.gov.tr" https://localhost:5977/api/v1/signature/getCertificates
```
Sertifika uyarısı olmadan `STATUS: SUCCESS` ve kart okuyucu bilginiz dönüyorsa her şey hazırdır.
