# Durum ve devir notu

[Dashboard](Dashboard.md) · Son güncelleme 2026-12-16

## Son tamamlanan çalışma

- VoidSweep 0.2.0, birebir kopyaları tarıyor, Quick Look ile önizliyor ve işaretlenen dosyaları geri alınabilir şekilde taşıyor.
- Mac dosyaları sistem Çöp Sepeti’ne gider. NAS için varsayılan hedef mevcut Synology `#recycle`; aynı paylaşımda ayrı ayırma klasörü seçilebilir. Kullanıcı Synology DS223 modelini doğruladı.
- **Taşıma Geçmişi**, tamamlanan ve sonucu belirsiz dosya hareketlerinin kaydını saklar. Sonradan dolan özgün konumların üzerine yazılmaz. Sorunlu dosyalar ayrı ayrı gösterilir.
- Yerel .app paketi ad hoc imzalı olarak `.build/VoidSweep.app` konumunda üretildi. Kök `AGENTS.md` ve Obsidian dashboard’u devir için başlangıç noktaları.

## Doğrulama

| Kontrol | Sonuç |
| --- | --- |
| Paket ve araçlar | macOS 27.2.1, Swift 6.4.2, SDK 27.2 ve Command Line Tools ile derlendi. |
| Çekirdek testleri | Dokuz Swift Testing testi geçti. Önceki tarama senaryolarına iki NAS hedefi, eksik `#recycle`, değişen dosya, kayıp korunan kopya, eşlikçi dosya, kısmi işlem, geri alma çakışması ve yarıda kesilen işlemin günlüğünden geri alma eklendi. NAS testleri yerel geçici dizinlerde bir paylaşımı simüle ediyor. |
| Uygulama paketi | `Info.plist` ve `codesign --verify --strict` doğrulandı. |
| Yerel arayüz | Bir test PNG’si işaretlenerek gerçek Mac Çöp Sepeti’ne taşındı. Uygulama kapatılıp yeniden açıldıktan sonra Taşıma Geçmişi’nden geri alındı. Özgün dosya ve korunan kopya bayt bayt aynı. |
| Synology DS223 ve 150 GB | Bu geliştirme oturumunda SMB/NFS paylaşımı bağlı değildi. Gerçek izinler, kesinti davranışı ve performans ölçümü bekliyor. |

## Sıradaki iş

1. Kullanıcı bir NAS test klasörü gösterdiğinde [geliştirme sayfasındaki](Development.md) küçük denemeyi yap. Protokolü, `#recycle` izinlerini, her iki hedefin taşıma ve geri alma sonuçlarını kaydet.
2. Yaklaşık 150 GB arşivden ölçüm al. Önce klasör keşfini, ardından aynı boyut adaylarının karşılaştırma süresini kaydet.
3. Kullanıcı ihtiyaç duyarsa Live Photo ve RAW eşlikçilerinin birlikte taşınmasını tasarla. Mevcut sürüm aynı adlı eşlikçili öğeleri ayrı inceleme için gösterir.

## Devir kısa yolu

`AGENTS.md` ve [Dashboard](Dashboard.md) ile başla, güncel Git farklarını ve son kaydı kontrol et, sonra bu sayfanın **Sıradaki iş** bölümünden mevcut kullanıcı talebiyle uyumlu adıma geç. Gerçek NAS erişimi varsa kullanıcının seçtiği test kökünü kullan.
