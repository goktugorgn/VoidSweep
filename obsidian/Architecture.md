# Mimari

[Dashboard](Dashboard.md)

## Kod haritası

| Konum | Sorumluluk |
| --- | --- |
| `Package.swift` | macOS 27 hedefi, çalıştırılabilir uygulama, çekirdek ve test hedefleri |
| `Sources/VoidSweepCore/ExactDuplicateScanner.swift` | Klasör keşfi, boyuta göre aday seçimi, SHA-256, sorun ve ilerleme kaydı |
| `Sources/VoidSweepCore/ScanModels.swift` | Fotoğraf, eşleşme grubu, sonuç, ilerleme ve dosya sorunları |
| `Sources/VoidSweepCore/ReviewMarks.swift` | İnceleme işaretleri ve grupta en az bir işaretsiz dosyanın korunması |
| `Sources/VoidSweepCore/FileSnapshot.swift` | Tarama, taşıma ve geri alma için dosya kimliği |
| `Sources/VoidSweepCore/CleanupService.swift` | İşaretlileri taşıma, geri alma ve dosya bazında hata sonuçları |
| `Sources/VoidSweepCore/CleanupLocations.swift` | Disk ve bağlı paylaşım kimliği, hedef doğrulama ve dosya taşıma |
| `Sources/VoidSweepCore/CleanupJournal.swift` | Uygulama kapandıktan sonra da kalan geri alma kayıtları |
| `Sources/VoidSweep/SweepModel.swift` | Klasör seçimi, arka plan taraması, iptal, sonuç oturumu ve listede seçili fotoğraf |
| `Sources/VoidSweep/SweepWindow.swift` | Kaynaklar, gruplu sonuç listesi, önizleme, Quick Look ve hata paneli |
| `Sources/VoidSweep/ThumbnailView.swift` | Görünür öğeler için Quick Look küçük görseli ve bellek önbelleği |
| `scripts/build-app.sh` | Yerel .app oluşturma ve ad hoc imza |
| `Tests/VoidSweepCoreTests/` | Birebir kopya, sorun, iptal ve işaretleme testi |

## Dosya tarama akışı

- Kullanıcının seçtiği klasörler, uygulamanın tarama sınırıdır. Arka plan taraması kökleri standartlaştırır, aynı URL’yi bir kere sayar ve klasörleri alt klasörleriyle dolaşır.
- Dosyanın uzantısını UTType ve bilinen kamera RAW uzantıları üzerinden değerlendirir. Normal, boş olmayan fotoğraf dosyalarını aday kabul eder. Gizli girişler, paket içi dosyalar, Çöp Sepeti ve ayırma klasörleri ile tarama içinde karşılaşılan sembolik bağlantılar kapsam dışıdır. Ayarlanmış özel NAS çöp klasörü de atlanır. Tarama dosya içeriğine yazmaz.
- Önce boyutları toplar. Aynı boyuttaki kümelerde her dosyayı bir defada en fazla 1 MiB okuyarak ayrı ayrı hash’ler. Açılan dosyanın ve yoldaki son konumun kimlik, boyut ve zaman bilgileri okuma etrafında doğrulanır. Eşleşme, SHA-256 özeti üzerinden yapılır.
- Tamamlanan sonuçlar toplu olarak ana aktöre gelir. İlerleme sınırlandırılmış sıklıkta yayınlanır. Sorun sayısı tam, sorun ayrıntıları en fazla ilk 250 kayıt kadardır. Tek dosya okuma sorunu, diğer kaynaklardaki doğru sonuçların gösterilmesini engellemez.
- İptal klasör girişleri ve okuma blokları arasında kontrol edilir. İşletim sisteminin beklettiği ağ okuması bitene kadar iptal bekleyebilir. İlk sürümde okuma sıralıdır. Gerçek NAS ölçümü, paralellik veya parça imzasına ihtiyaç olup olmadığını belirleyecek.

## İnceleme ve güvenilirlik

Liste satırlarının kimliği dosya URL’sidir. İnceleme seçimi, işaretleme durumu ve önizleme birbirinden ayrıdır. Tam grubun işaretlenmesi istenirse görüntü sırasındaki ilk işaretsiz öğe korunur. Bir gruptaki korunacak dosyayı değiştirmek için önce yeni korunacak dosyanın işareti kaldırılır.

## Taşıma ve geri alma

- `CleanupService` işleri ana aktör dışında yürütür. Fotoğraf ve en az bir işaretsiz kopyası, taşıma öncesi tarama anındaki dosya kimliğiyle doğrulanır. Eşlikçi tespiti aynı dosya kök adındaki MOV, MP4, XMP ve AAE’ye bakar.
- Yerel hedef `FileManager.trashItem` ile bulunur. NAS hedefi, bağlı hacim kimliği kullanılarak aynı paylaşımda ayrılır. Varsayılan çöp hedefi `#recycle/VoidSweep`. Özel çöp klasörü mevcut bir dizin olmalı ve aynı bağlı hacimde açılmalıdır. VoidSweep burada `.VoidSweep-Recycle` altında çalışır. Benzersiz alt klasörler aynı adlı dosyaların çakışmasını önler. Hacim destekliyorsa `renamex_np` hedefi atomik olarak korur. Diğer hacimlerde her iki yolun aynı bağlı hacimde olduğu tekrar kontrol edilir ve Foundation taşıma API’si kullanılır.
- Her dosyanın özgün yolu, kimliği, hedefi ve toplu işlem kimliği `~/Library/Application Support/VoidSweep/Undo/` içinde atomik JSON kaydında saklanır. NAS hedefi harekete geçmeden bilinir ve kayda yazılır. Yerelde Çöp Sepeti URL’si macOS dönüşünde kaydedilir. Süreç tam bu iki adım arasında kapanırsa hedefin bulunması için Finder gerekebilir. Günlük kilidi, aynı uygulama verisiyle eşzamanlı dosya taşıma girişimlerini sıralar.
- Geri alma özgün klasörü ve bağlı hacmi doğrular. Hedefteki dosya kaybolmuş, değişmiş veya özgün yol dolmuşsa dosya bazında sorun kaydı kalır. Yeniden bağlanan NAS aynı mount yolunda ve aynı paylaşım kimliğiyle erişilebilir olmalıdır.
- Başarılı taşımalar mevcut incelemeden düşer. Aynı tarama oturumu içinde geri alınan dosyalar yeniden görünür. Daha sonraki bir taramaya dönüldüyse sonuçları yenilemek için tekrar tarama yapılır.
