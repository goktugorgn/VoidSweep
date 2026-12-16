# VoidSweep

VoidSweep, seçilen Mac veya bağlı SMB/NFS klasörlerindeki birebir fotoğraf kopyalarını incelemek için yerel bir macOS uygulaması. İlk sürüm dosyaları tarar, önizler ve kaldırma adaylarını işaretler.

## Çalıştırma

Swift 6.4 ve macOS 27 SDK’sı veya üstü gerekir.

```sh
swift test --disable-xctest
./scripts/build-app.sh
open .build/VoidSweep.app
```

Xcode kullanıyorsan paketi `Package.swift` üzerinden açıp `VoidSweep` çalıştırma hedefini seçebilirsin. Finder’dan açılan .app paketi için yukarıdaki paketleme komutunu kullan.

VoidSweep’te **Klasör Ekle** ile kaynakları seç ve **Tara** düğmesine bas. `Shift` ile aralık, `⌘` ile ayrı öğeler seçebilirsin. `Space` Quick Look’u açar. **Seçileni İşaretle** eylemi, önizleme seçiminden bağımsız olarak kaldırma adaylarını işaretler.

## Proje hafızası

Obsidian’da `obsidian/` klasörünü kasa olarak aç ve [Dashboard](obsidian/Dashboard.md) sayfasıyla başla. Aynı Markdown dosyaları Git üzerinden veya herhangi bir editörden okunabilir. Ajanlar için başlangıç noktası [AGENTS.md](AGENTS.md).
