# Durum ve devir

[Dashboard](Dashboard.md) · 2026-12-16

## Devam noktası · 2026-12-16

`main` dalının uzak deposu [goktugorgn/VoidSweep](https://github.com/goktugorgn/VoidSweep). Güncel commit için `git log -1` ve `git status --short --branch` kullan. [Tests iş akışı](../.github/workflows/tests.yml) her push ve pull request için testleri, kapsam özetini ve release paketini kontrol ediyor. Son koşuyu [GitHub Actions](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml) üzerinden commit kimliğiyle kontrol et.

Geri alma kayıtlarının ayrıştırılması, önceki tarama işlemlerinin yalıtılması, taşıma öncesi son kopya kontrolü ve görsel indeks tamamlandı. Gerçek SMB taramasında görülen hatalı dosya değişikliği uyarısı fotoğraf okuma yolunda düzeltildi. Temiz derlemede 37 test geçti. Depo taşındığı için eski önbellek yolu hata verirse [yeni önbellek komutlarını](Development.md#yönetilen-çalışma-alanı) kullan.

Kullanıcının seçtiği `Media` paylaşımı salt okunur tarandı. 26,19 GB medya içinde yalnız 16 fotoğraf bulundu. [Ölçüm sonuçları](Validation.md) büyük fotoğraf arşivine genellenmemeli.

## Güncel taban

- Uygulama **0.4.0**, build **6**. İlk sürümün kaynak tabanı `308053a`. Son düzeltmelerle paket yeniden üretildi, sürüm numarası değişmedi.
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
