# Mimari

[Dashboard](Dashboard.md)

## Kod haritası

| Konum | Sorumluluk |
| --- | --- |
| `Package.swift` | macOS 27 hedefi, çalıştırılabilir uygulama, çekirdek ve test hedefleri |
| `Sources/VoidSweepCore/ExactDuplicateScanner.swift` | Klasör keşfi, boyuta göre aday seçimi, SHA-256, sorun ve ilerleme kaydı |
| `Sources/VoidSweepCore/ScanModels.swift` | Fotoğraf, eşleşme grubu, sonuç, ilerleme ve dosya sorunları |
| `Sources/VoidSweepCore/ReviewMarks.swift` | İnceleme işaretleri ve grupta en az bir işaretsiz dosyanın korunması |
| `Sources/VoidSweep/SweepModel.swift` | Klasör seçimi, arka plan taraması, iptal, sonuç oturumu ve listede seçili fotoğraf |
| `Sources/VoidSweep/SweepWindow.swift` | Kaynaklar, gruplu sonuç listesi, önizleme, Quick Look ve hata paneli |
| `Sources/VoidSweep/ThumbnailView.swift` | Görünür öğeler için Quick Look küçük görseli ve bellek önbelleği |
| `scripts/build-app.sh` | Yerel .app oluşturma ve ad hoc imza |
| `Tests/VoidSweepCoreTests/` | Birebir kopya, sorun, iptal ve işaretleme testi |

## Dosya tarama akışı

- Kullanıcının seçtiği klasörler, uygulamanın tarama sınırıdır. Arka plan taraması kökleri standartlaştırır, aynı URL’yi bir kere sayar ve klasörleri alt klasörleriyle dolaşır.
- Dosyanın uzantısını UTType ve bilinen kamera RAW uzantıları üzerinden değerlendirir. Normal, boş olmayan fotoğraf dosyalarını aday kabul eder. Gizli girişler, paket içi dosyalar ve tarama içinde karşılaşılan sembolik bağlantılar kapsam dışıdır. Tarama dosya içeriğine yazmaz.
- Önce boyutları toplar. Aynı boyuttaki kümelerde her dosyayı bir defada en fazla 1 MiB okuyarak ayrı ayrı hash’ler. Açılan dosyanın ve yoldaki son konumun kimlik, boyut ve zaman bilgileri okuma etrafında doğrulanır. Eşleşme, SHA-256 özeti üzerinden yapılır.
- Tamamlanan sonuçlar toplu olarak ana aktöre gelir. İlerleme sınırlandırılmış sıklıkta yayınlanır. Sorun sayısı tam, sorun ayrıntıları en fazla ilk 250 kayıt kadardır. Tek dosya okuma sorunu, diğer kaynaklardaki doğru sonuçların gösterilmesini engellemez.
- İptal klasör girişleri ve okuma blokları arasında kontrol edilir. İşletim sisteminin beklettiği ağ okuması bitene kadar iptal bekleyebilir. İlk sürümde okuma sıralıdır. Gerçek NAS ölçümü, paralellik veya parça imzasına ihtiyaç olup olmadığını belirleyecek.

## İnceleme ve güvenilirlik

Liste satırlarının kimliği dosya URL’sidir. İnceleme seçimi, işaretleme durumu ve önizleme birbirinden ayrıdır. Tam grubun işaretlenmesi istenirse görüntü sırasındaki ilk işaretsiz öğe korunur. Bir gruptaki korunacak dosyayı değiştirmek için önce yeni korunacak dosyanın işareti kaldırılır.

Tarama sonuçları bir anlık gözlemdir. İleride dosya değiştiren bir işlem eklenirse, yol ve dosya kimliği işlemden hemen önce doğrulanmalıdır. NAS bağlantısı kesintisi, yetki hatası, hedef çakışması ve kısmi toplu işlem sonuçlarının ayrı ayrı kaydedilmesi gerekir. Geri alma özgün hedefle çakışırsa var olan dosyanın üzerine yazılmamalıdır.
