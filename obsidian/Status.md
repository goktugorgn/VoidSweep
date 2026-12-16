# Durum ve devir

[Dashboard](Dashboard.md) · 2026-12-16

## Güncel taban

- Uygulama **0.4.0**, build **6**. Bu sürümün kaynak tabanı `308053a`. Sonraki dokümantasyon kayıtları için `git log -1` kullan.
- Yerel release paketi `dist/VoidSweep.app`. Paket, minimum macOS 27.0 hedefiyle bu Mac’te arm64 olarak üretildi. Uygulama simgesi paket içinde ve ad hoc imza doğrulandı.
- Güncel özellik kapsamı [Ürün](Product.md), veri ve iş akışı [Mimari](Architecture.md) sayfasında. Ayrıntılı test kanıtları [Doğrulama](Validation.md) sayfasında.

## Tamamlanan iş

- Birebir fotoğraf ve video taraması, %10–%100 görsel fotoğraf eşiği, oturumluk görsel iz önbelleği ve teknik medya önizlemesi çalışıyor. %100 yalnızca birebir dosya eşleşmelerini gösteriyor.
- Otomatik işaretleme benzer grupta teknik kaliteye göre, birebir grupta son değiştirilme zamanına göre bir dosya koruyor. Kullanıcı korunacak dosyayı değiştirebiliyor.
- Mac Çöp Sepeti, varsayılan veya özel NAS çöp klasörü ve aynı paylaşımda ayırma hedefi kullanılabiliyor. Taşıma Geçmişi uygulama yeniden açıldığında da geri alma kayıtlarını sunuyor.

## Sıradaki iş

1. Yetkili bir test kökünde yaklaşık 150 GB arşivi ölç. Birebir taramanın dosya keşfi ve karşılaştırma aşamalarını, ilk görsel iz hazırlığını ve önbellekten eşik değiştirme süresini ayrı kaydet. [Ölçüm adımları](Development.md#büyük-arşiv-ölçümü)
2. Bir NFS test paylaşımı erişilebilir olduğunda ayırma, geri alma ve bağlantı kesintisini test et. Aynı senaryoyu SMB’de bağlantı kopması ve aynı yola yeniden bağlanma için tekrarla. [Ağ testi](Development.md#smb-ve-nfs-denemesi)

Görsel kalibrasyon, eşlikçi dosyaları birlikte işleme, hatırlanan kaynaklar ve Apple Photos entegrasyonu için güncel kapsamı [Ürün](Product.md#sınırlar-ve-açık-kararlar) sayfasından kontrol et. Ağ testlerinde kullanıcının seçtiği kök ve sentetik dosyalarla mevcut çalışma verisini ayır.
