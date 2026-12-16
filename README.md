# VoidSweep

VoidSweep, Mac’te veya macOS’a bağlı SMB/NFS paylaşımlarında seçtiğin klasörlerdeki fotoğraf ve video kopyalarını incelemek için yerel bir macOS uygulaması. Sonuçları önizleyebilir, korunacak kopyaları seçebilir ve işaretlenen dosyaları geri alınabilir şekilde taşıyabilirsin.

## Derle ve aç

Swift 6.4 ve macOS 27 SDK’sı gerekir. Yerel uygulamanın minimum hedefi macOS 27.0’dır. [Geliştirme komutları](obsidian/Development.md)

```sh
swift test --disable-xctest --no-parallel
./scripts/build-app.sh -c release
open dist/VoidSweep.app
```

Paketleme betiği Finder’dan açılabilen, ad hoc imzalı `dist/VoidSweep.app` dosyasını üretir. Xcode’da geliştirmek için `Package.swift` üzerinden paketi aç. Yönetilen çalışma alanı için önbellek ve Command Line Tools komutları [geliştirme notlarında](obsidian/Development.md#yönetilen-çalışma-alanı).

## Kullanım

1. **Klasör Ekle** ile kaynakları seç ve **Tara**. Birden çok kaynak aynı taramada karşılaştırılır.
2. **Fotoğraf Benzerliği** için varsayılan %90’dır. %100 yalnızca birebir fotoğraf ve video kopyalarını gösterir. Daha düşük eşikler, farklı çözünürlük veya biçimdeki benzer fotoğrafları da gruplar.
3. Önizlemede teknik bilgileri incele. `Space` ile Quick Look’u aç. **Otomatik İşaretle** her grupta bir kopyayı korur. **Bu Kopyayı Koru** ile grup kararını değiştirebilirsin.
4. **İşaretlileri Taşı** ile Mac Çöp Sepeti’ni veya uygun NAS hedefini kullan. **Taşıma Geçmişi → Geri Al** dosyaları özgün konumlarına döndürür.

[Ürün kapsamı, işaretleme kuralları ve ağ hedefleri](obsidian/Product.md)

## Proje hafızası

Obsidian’da `obsidian/` klasörünü kasa olarak aç ve [Dashboard](obsidian/Dashboard.md) sayfasıyla başla. Ajanlar için giriş noktası [AGENTS.md](AGENTS.md). Güncel sürüm ve sıradaki işler [Durum](obsidian/Status.md), geçmiş test kanıtları [Doğrulama](obsidian/Validation.md) sayfasında.
