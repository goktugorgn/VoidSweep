# VoidSweep proje hafızası

[Dashboard](Dashboard.md) · [Güncel durum](Status.md) · [Kararlar](Decisions.md) · [Doğrulama](Validation.md)

VoidSweep, kullanıcının seçtiği klasörlerde medya kopyalarını bulur. Kullanıcı sonuçları inceler, hangi dosyaların kalacağına karar verir ve taşımayı ayrıca onaylar. Uygulama Mac üzerinde çalışır. SMB ve NFS paylaşımını macOS bağlar. Hedef, farklı Mac ve depolama yapılandırmalarında çalışan yerel bir uygulamadır. Yapay zekâ ve bulut analizi güncel kapsamın dışındadır.

## Oturumu devralırken

1. [Durum](Status.md) ile başlayıp `git status --short --branch` ve `git log -5 --oneline` çıktısını kontrol et. Aynı paket sürümünde birden fazla kaynak değişikliği olabilir. Karşılaştırmalarda commit kimliğini kullan.
2. Kullanıcıya görünen davranış için [Ürün](Product.md), durumun sahibi ve dosya yolları için [Mimari](Architecture.md), seçimlerin gerekçeleri için [Kararlar](Decisions.md) sayfasına bak.
3. [Geliştirme](Development.md) yerel komutları ve deneme adımlarını, [Doğrulama](Validation.md) gerçekten çalıştırılan kontrolleri içerir. [GitHub Actions](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain) sonucunu ilgili commit üzerinden doğrula.

## Değişiklikten teste

| Alan | Kodun başlangıç noktası | İlgili test ve korunacak davranış |
| --- | --- | --- |
| Dosya keşfi ve birebir karşılaştırma | [ExactDuplicateScanner](../Sources/VoidSweepCore/ExactDuplicateScanner.swift) | [ExactDuplicateScannerTests](../Tests/VoidSweepCoreTests/ExactDuplicateScannerTests.swift) · Örtüşen kökler, aynı boyutta farklı içerik, sembolik bağlantı, iptal ve erişim hataları |
| Kalıcı analiz ve okuma hızı | [ScanCache](../Sources/VoidSweepCore/ScanCache.swift), [AdaptiveReads](../Sources/VoidSweepCore/AdaptiveReads.swift) | [IndexTests](../Tests/VoidSweepCoreTests/IndexTests.swift) · Değişen dosya, hasarlı indeks, yarım kalan analiz, eşzamanlı indeks sorguları, görev sınırı ve sonuç sırası |
| Fotoğraf benzerliği | [PhotoFingerprint](../Sources/VoidSweepCore/PhotoFingerprint.swift), [PhotoSimilarityIndex](../Sources/VoidSweepCore/PhotoSimilarityIndex.swift) | [PhotoSimilarityTests](../Tests/VoidSweepCoreTests/PhotoSimilarityTests.swift) · Doğrudan referans eşleşmesi, tüm eşiklerde aday doğruluğu, kalite sırası ve önbellekten gruplama |
| GIF, WebP ve video | [MediaFingerprint](../Sources/VoidSweepCore/MediaFingerprint.swift) | [MotionTests](../Tests/VoidSweepCoreTests/MotionTests.swift) · Aynı hareketin GIF, WebP ve MP4 biçimleri, sabit WebP ve eski indeks kayıtları, farklı süre ve kareler, bozuk video, renk denetimi, aday yarıçapı ve otomatik işaretleme |
| Teknik bilgiler ve seçim | [MediaDetails](../Sources/VoidSweepCore/MediaDetails.swift), [ReviewMarks](../Sources/VoidSweepCore/ReviewMarks.swift) | [MediaReviewTests](../Tests/VoidSweepCoreTests/MediaReviewTests.swift) · Fotoğraf kimliği, EXIF, video yönü, süre ve 5.000 grupta koruma |
| Arayüz oturumu | [SweepModel](../Sources/VoidSweep/SweepModel.swift), [SweepWindow](../Sources/VoidSweep/SweepWindow.swift) | [SweepModelTests](../Tests/VoidSweepCoreTests/SweepModelTests.swift) · Seçim, kilitler, eşikler, iptal, çok turlu temizlik, kısmi hatalar, silme onayı, eski işlemler ve klasörleri geri yükleme. Pencereyi ayrıca [elle dene](Development.md#yerel-arayüz-denemesi). |
| Taşıma ve geri alma | [CleanupService](../Sources/VoidSweepCore/CleanupService.swift), [CleanupJournal](../Sources/VoidSweepCore/CleanupJournal.swift) | [CleanupServiceTests](../Tests/VoidSweepCoreTests/CleanupServiceTests.swift) · Son kopya, eşlikçi, hacim kimliği, özgün yol çakışması ve kısmi geri alma |

## Bir taramanın yaşam döngüsü

- **Başlatma.** Klasörleri geri getirmek son yolları ve eşiği yükler. Tarama kullanıcı **Tara** dediğinde başlar. Klasörler her defasında yeniden listelenir. Erişilemeyen bir kökün eski kayıtları sonuç olarak gösterilmez.
- **Birebir eşleşme.** Boyut elemesi sonrası yalnız eş boyutlu adaylar için SHA-256 gerekir. %100 eşiği burada durur. Bir dosyanın bulunması tüm içeriğinin okunduğu anlamına gelmez.
- **Görsel eşleşme.** Daha düşük eşiklerde sabit görüntüler ve hareketli içerikler kendi türleri içinde karşılaştırılır. Hareketli GIF, WebP ve video aynı gruba girebilir. Beş örnek kare arasındaki sahneler ve ses farklı olabilir. Otomatik işaretlemeden sonra taşıma kararı kullanıcıya aittir.
- **İnceleme.** Satır seçimi önizlemeyi belirler. İşaretler ayrı tutulur. Her grupta en az bir işaretsiz dosya kalır. Elle kilitlenen yollar eşik değişiminde korunur. Eşik değişimi mevcut işaretleri ve otomatik işaretlemeyi geri alma durumunu temizler.
- **Taşıma.** Onaydan sonra kaynak ve korunacak kopya yeniden doğrulanır. NAS hedefi aynı paylaşımda kalır. Özgün yol doluysa geri alma mevcut dosyanın üzerine yazmaz. Önceki taramanın işleminden geri gelen dosya için sonuçları yenilemek gerekir.

## Bir sorun çıktığında

| Belirti | İlk kontrol |
| --- | --- |
| İkinci tarama beklenenden uzun | İlk medya dosyasına kadar geçen süreyi, keşfi, SHA-256 karşılaştırmasını, görsel hazırlığı ve gruplamayı ayrı ölç. Aynı klasörleri ve eşiği kullandığını kontrol et. Yeniden kullanılan özet ve iz sayılarını karşılaştır. |
| Dosya değişmemiş görünüyor ama yeniden işleniyor | Hacim, bağlama yolu, dosya numarası, boyut, `mtime` ve `ctime` değerlerini incele. SMB üzerinde salt okumanın zaman alanlarına etkisi için [karar kaydına](Decisions.md) bak. |
| İndeks açılamıyor | Uygulama hesapları yeniden yapabilir. `Index/analysis.sqlite` geçmişten bağımsızdır. `Undo/` kullanıcı dosyalarını geri almak için gereklidir ve korunur. |
| Bir video %100’de var, benzer grupta yok | Kodek desteğini, süre farkını, kare skorlarını ve okuma sorunlarını kontrol et. Çözme hatasında doğrulanmış birebir grup korunur. |
| GitHub Actions yerelden farklı sonuç verdi | Aynı commit’in araç zincirini, başarısız adımını ve test adını kontrol et. H.264 testi için çözücü erişimini, paket için simgeyi, lisansı ve imzayı ayrı denetle. |

## Proje hafızasını canlı tutma

- Kullanıcının ürün tercihini ve kalıcı teknik gerekçeyi [Kararlar](Decisions.md) sayfasına kaydet. Uygulama davranışını [Ürün](Product.md) ve [README](../README.md) ile eşleştir.
- Dosya yerleşimi, indeks biçimi veya eşzamanlılık değiştiğinde [Mimari](Architecture.md) ile bu sayfadaki test bağlantılarını güncelle. Komut değişikliklerini [Geliştirme](Development.md) sayfasında tut.
- [Doğrulama](Validation.md) kaydında sürüm veya commit, ortam, örneklem, ölçülen aşamalar ve denenmeyen kapsam yer alsın. Kişisel arşiv dosya adları, kullanıcı tercihleri, indeks ve geri alma günlükleri depoya girmez.
- Güncel durum ve açık işleri [Durum](Status.md) sayfasında, kısa özeti [Dashboard](Dashboard.md) sayfasında tut. Eski ölçümleri tarihsel bağlamıyla koru.
