# Durum ve devir notu

[Dashboard](Dashboard.md) · Son güncelleme 2026-12-16

## Son tamamlanan çalışma

- VoidSweep 0.1.0 için SwiftPM paketi, tarama çekirdeği ve üç bölmeli macOS uygulaması kuruldu.
- Seçilen klasör ve alt klasörlerde aynı boyuttaki fotoğraf adayları SHA-256 ile taranıyor. Sonuçlar grup halinde listeleniyor. Quick Look, Finder’da gösterme ve seçimden bağımsız toplu işaretleme çalışıyor.
- Yerel .app paketi, ad hoc imzalı olarak `.build/VoidSweep.app` konumunda üretildi. Kök `AGENTS.md` ve Obsidian dashboard’u devir için başlangıç noktaları.

## Doğrulama

| Kontrol | Sonuç |
| --- | --- |
| Paket ve araçlar | macOS 27.2.1, Swift 6.4.2, SDK 27.2 ve Command Line Tools ile derlendi. |
| Çekirdek testleri | Dört Swift Testing testi geçti. Birleşen kaynaklar, aynı boyutta farklı içerik, eksik klasör, iptal ve grubun son kopyasını koruma kapsandı. |
| Uygulama paketi | `Info.plist` doğrulandı ve `codesign --verify --strict` geçti. macOS uygulamayı açtı. |
| Yerel arayüz | İki alt klasördeki üç PNG kopyası bir eşleşme grubu oldu. Farklı PNG gruba girmedi. Shift ile aralık, Command ile ayrı seçim, iki işaretli kopya ve Space ile Quick Look doğrulandı. |
| SMB/NFS ve 150 GB | Gerçek paylaşım, bağlantı kopması ve büyük arşivde performans ölçümü bekliyor. |

## Sıradaki iş

1. Kullanıcı bir NAS test klasörü gösterdiğinde, [geliştirme sayfasındaki](Development.md) küçük SMB/NFS denemesini yap ve protokol ile sonuçları kaydet.
2. Yaklaşık 150 GB arşivden ölçüm al. Önce klasör keşfini, ardından aynı boyut adaylarının karşılaştırma süresini kaydet. Kararları ölçüme göre ver.
3. Kullanıcı temizlik biçimini seçtiğinde geri alınabilir toplu taşıma akışını tasarla. Aynı paylaşım içindeki ayırma klasörü, çakışmalar, geri alma ve Live Photo/XMP bileşenleri için beklenen davranışı yaz.

## Devir kısa yolu

`AGENTS.md` ve [Dashboard](Dashboard.md) ile başla, güncel Git farklarını ve son kaydı kontrol et, sonra bu sayfanın **Sıradaki iş** bölümünden mevcut kullanıcı talebiyle uyumlu adıma geç. Gerçek NAS erişimi varsa kullanıcının seçtiği test kökünü kullan.
