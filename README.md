# VoidSweep

VoidSweep, seçilen Mac veya bağlı SMB/NFS klasörlerindeki birebir fotoğraf ve video kopyalarını ve görsel olarak benzer fotoğrafları incelemek için yerel bir macOS uygulaması. Kopyaları tarar, önizler ve işaretlenenleri geri alınabilir şekilde taşır.

## Çalıştırma

Swift 6.4 ve macOS 27 SDK’sı veya üstü gerekir.

```sh
swift test --disable-xctest
./scripts/build-app.sh -c release
open dist/VoidSweep.app
```

Xcode kullanıyorsan paketi `Package.swift` üzerinden açıp `VoidSweep` çalıştırma hedefini seçebilirsin. Finder’dan açılan .app paketi için yukarıdaki paketleme komutunu kullan.

VoidSweep’te **Klasör Ekle** ile kaynakları seç ve **Tara** düğmesine bas. `Shift` ile aralık, `⌘` ile ayrı öğeler seçebilirsin. `Space` Quick Look’u açar. **Seçileni İşaretle** eylemi, önizleme seçiminden bağımsız olarak kaldırma adaylarını işaretler.

Önizleme paneli çözünürlük, biçim, dosya boyutu ve eldeki çekim bilgilerini gösterir. Videoda süre, kare hızı ve kodek de görünür. **Fotoğraf Benzerliği** ayarını %10–%100 arasında değiştirebilirsin. %100 yalnızca birebir dosya eşleşmelerini gösterir. Alt eşiklerde farklı çözünürlük veya biçimdeki fotoğraflar benzer gruplara katılır. Görsel izler bir kez hesaplanır ve kaydırıcı aynı tarama oturumundan yeniden sonuç üretir.

**Otomatik İşaretle**, benzer grupta daha yüksek piksel sayısını önceliklendirir. Eşit çözünürlükte biçim, bit derinliği ve değiştirilme tarihi değerlendirilir. Birebir gruplarda en son değiştirilen dosya korunur. **Bu Kopyayı Koru** ile grup kararını değiştirebilir veya otomatik işaretlemeyi tek adımda geri alabilirsin.

**İşaretlileri Taşı** yerel dosyaları Mac Çöp Sepeti’ne gönderir. NAS için paylaşımın çöp klasörünü veya aynı paylaşımda ayrı bir ayırma klasörünü seçebilirsin. Varsayılan çöp hedefi `#recycle`. Başka bir mevcut çöp klasörü seçmek için **Klasör Seç** düğmesini kullan. **Taşıma Geçmişi** her iki hedef için de özgün konuma geri alma sunar.

## Proje hafızası

Obsidian’da `obsidian/` klasörünü kasa olarak aç ve [Dashboard](obsidian/Dashboard.md) sayfasıyla başla. Aynı Markdown dosyaları Git üzerinden veya herhangi bir editörden okunabilir. Ajanlar için başlangıç noktası [AGENTS.md](AGENTS.md).
