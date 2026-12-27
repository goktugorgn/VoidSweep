# Mimari

[Dashboard](Dashboard.md)

## Kod haritası

| Konum | Sorumluluk |
| --- | --- |
| `Package.swift` | macOS 27 hedefi, çalıştırılabilir uygulama, çekirdek ve test hedefleri |
| `Sources/VoidSweep/VoidSweepApp.swift` | Tek ana pencere ve uygulama giriş noktası |
| `Sources/VoidSweepCore/ExactDuplicateScanner.swift` | Klasör keşfi, boyuta göre aday seçimi, SHA-256, sorun ve ilerleme kaydı |
| `Sources/VoidSweepCore/ScanCache.swift` | Yerel SQLite indeksi, dosya ve hacim kimliğiyle kayıt doğrulama |
| `Sources/VoidSweepCore/AdaptiveReads.swift` | Tamamlanan iş hızına, okuma hatalarına ve cihaz kaynaklarına göre eşzamanlı görev sınırı |
| `Sources/VoidSweepCore/MediaFingerprint.swift` | Tek görsel ve zaman örneklemeli GIF/WebP/video izleri |
| `Sources/VoidSweepCore/PhotoSource.swift` | Görsel iz ve fotoğraf öznitelikleri için doğrulanmış dosyadan salt okunur Image I/O kaynağı |
| `Sources/VoidSweepCore/PhotoFingerprint.swift` | EXIF yönü uygulanmış küçük görsel, algısal piksel izi ve kalite bilgisi |
| `Sources/VoidSweepCore/PhotoSimilarityIndex.swift` | Bellekteki izleri eşiğe göre doğrudan referans kopyalar etrafında gruplama |
| `Sources/VoidSweepCore/ScanModels.swift` | Medya dosyası, eşleşme grubu, sonuç, ilerleme ve dosya sorunları |
| `Sources/VoidSweepCore/MediaKind.swift` | Fotoğraf ve video türü belirleme |
| `Sources/VoidSweepCore/MediaDetails.swift` | Image I/O ve AVFoundation ile seçili medyanın teknik bilgileri |
| `Sources/VoidSweep/MediaInspector.swift` | Teknik özniteliklerin sunumu ve korunacak kopyayı seçme |
| `Sources/VoidSweepCore/ReviewMarks.swift` | İnceleme işaretleri ve grupta en az bir işaretsiz dosyanın korunması |
| `Sources/VoidSweepCore/FileSnapshot.swift` | Tarama, taşıma ve geri alma için dosya kimliği |
| `Sources/VoidSweepCore/CleanupService.swift` | İşaretlileri taşıma, geri alma ve dosya bazında hata sonuçları |
| `Sources/VoidSweepCore/CleanupLocations.swift` | Disk ve bağlı paylaşım kimliği, hedef doğrulama ve dosya taşıma |
| `Sources/VoidSweepCore/CleanupJournal.swift` | Uygulama kapandıktan sonra da kalan geri alma kayıtları |
| `Sources/VoidSweep/SweepModel.swift` | Klasör seçimi, arka plan taraması, iptal, sonuç oturumu ve listede seçili fotoğraf |
| `Sources/VoidSweep/SweepWindow.swift` | Kaynaklar, gruplu sonuç listesi, önizleme, Quick Look ve hata paneli |
| `Sources/VoidSweep/ThumbnailView.swift` | Görünür öğeler için Quick Look küçük görseli ve bellek önbelleği |
| `scripts/build-app.sh`, `scripts/Info.plist` | Yerel `.app` paketi, sürüm bilgisi, simge kaydı ve ad hoc imza |
| `VoidSweep.png`, `scripts/VoidSweep.icns` | Özgün uygulama görseli ve macOS için standart ve Retina boyutlarını içeren simge kaynağı |
| `Tests/VoidSweepCoreTests/` | Birebir tarama, görsel benzerlik, medya öznitelikleri, işaretleme, taşıma ve geri alma testleri |

## Oturum ve kalıcı durum

| Veri | Yaşam süresi |
| --- | --- |
| Sonuçlar, satır seçimi ve işaretler | Ana pencerenin `SweepModel` oturumunda tutulur. |
| Son tarama kaynakları ve eşiği | Yerel tercihlerde `lastScanRoots` ve `lastScanThreshold`. Uygulama boş liste ve %90 ile açılır. Geri yükleme ve tarama ayrı kullanıcı işlemleridir. |
| Tamamlanan SHA-256 hesapları ve görsel izler | `~/Library/Application Support/VoidSweep/Index/analysis.sqlite` içinde tutulur. Tamamlanmayan dosya bir sonraki taramada baştan okunur. |
| Gruplama indeksi ve teknik öznitelikler | Tarama oturumu boyunca bellekte tutulur. Quick Look küçük görselleri ayrıca fiziksel belleğin 1/256’sına göre 32–192 MiB arasında maliyet sınırı ayarlanan bir `NSCache` kullanır. |
| NAS hedefi ve özel çöp klasörü | `com.voidsweep.app` tercihlerinde `nasCleanupDestination` ve `nasRecycleFolder`. Paylaşım çöpünün eski `synologyRecycle` değeri tercih uyumluluğu için korunur. |
| Taşıma ve geri alma kayıtları | `~/Library/Application Support/VoidSweep/Undo/` altında dosya başına kayıt. Uygulama yeniden açılınca okunur. |

`SweepModel` ana aktörde çalışır. Tarama ve görsel gruplama ayrı görevlerde, taşıma ve geri alma `CleanupService` aktöründe yürür. Model işlem kimlikleriyle iptal edilmiş veya artık geçerli olmayan arka plan sonuçlarını süzer.

## Dosya tarama akışı

- Kullanıcının seçtiği klasörler, uygulamanın tarama sınırıdır. Arka plan taraması kökleri standartlaştırır, aynı URL’yi bir kere sayar ve klasörleri alt klasörleriyle dolaşır.
- Standartlaştırılmış kök ile aynı yol önekini taşıyan girdiler için dizin gezicisinin mutlak URL’si kullanılır. Kökün farklı yazıldığı yollarda (örneğin `/var` ve `/private/var`) standartlaştırma korunur. Özel çöp klasörünün yol bileşenleri tarama başında bir kez hazırlanır. Dışlama karşılaştırması bileşen sınırlarını korur. Klasör listesi her taramada yeniden okunur.
- Dosyanın uzantısını UTType ve bilinen kamera RAW uzantıları üzerinden değerlendirir. Normal, boş olmayan fotoğraf ve video dosyalarını aday kabul eder. Gizli girişler, paket içi dosyalar, `@eaDir`, Çöp Sepeti ve ayırma klasörleri ile tarama içinde karşılaşılan sembolik bağlantılar kapsam dışıdır. Ayarlanmış özel NAS çöp klasörü de atlanır. Tarama dosya içeriğine yazmaz.
- Önce boyutları toplar. Aynı boyuttaki kümeleri CryptoKit SHA-256 ile, 1 MiB’lık bloklar halinde okur. Açılan dosyanın ve yoldaki son konumun kimlik, boyut ve zaman bilgileri okuma etrafında doğrulanır. Birebir grupların anahtarı bayt boyutu ve SHA-256 özetidir. Medya adayları görsel tarama için oturumda tutulur.
- Tamamlanan sonuçlar toplu olarak ana aktöre gelir. İlerleme sınırlandırılmış sıklıkta yayınlanır. Sorun sayısı tam, sorun ayrıntıları en fazla ilk 250 kayıt kadardır. Tek dosya okuma sorunu, diğer kaynaklardaki doğru sonuçların gösterilmesini engellemez.
- İptal klasör girişleri ve okuma blokları arasında kontrol edilir. İşletim sisteminin beklettiği ağ okuması bitene kadar iptal bekleyebilir. Klasör keşfi sıralıdır. Özet ve görsel iz aşamalarında görev grubu tek okuyucuyla başlar. İş tamamlama hızına göre genişler, yavaşlamada ve hatada daralır. İşlemci sayısı, fiziksel bellek, düşük güç ve ısıl durum başlangıçtaki üst sınırı belirler. En çok altı eşzamanlı görev kullanılır. Görsel hazırlıkta hız düşüşüne göre görev sayısını azaltmak için art arda iki ölçümde aynı referans hızın %80’inin altında kalınması gerekir. Okuma hatasında sınır hemen yarıya iner. Ölçüm aralığındaki tüm işler doğrulanmış indeks kayıtlarından karşılandıysa görev sınırı donanım üst sınırına kadar iki katına çıkar. Sonraki medya okumasının hızı bu hızlı aralıkla karşılaştırılmaz.
- `ScanCache` aktörü SQLite WAL ile her biten hesabı kaydeder. Hacim, dosya yolu ve hesap türünün özeti kayıt anahtarıdır. Dosya numarası, boyut, değiştirilme zamanı ve durum değişim zamanı nanosaniyeleriyle karşılaştırılır. Ağ hacimlerinde aynı kaynak ve bağlama yolu kullanılır. Kayıt bütünlük kontrolünden geçmezse dosya yeniden okunur. Her açık indeks aynı hazırlanmış SQLite sorgusunu yeniden kullanır. Aktör satır verisini kopyalayıp sorguyu sıfırlar ve parametreleri temizler. Sınırlı sayıda görev bütünlük denetimini ve JSON çözümünü paralel yürütür. İndeks açılmazsa tarama önbelleksiz devam eder. Klasör listesi, medya içeriği ve işaretler veritabanına yazılmaz.

## Görsel benzerlik

- `PhotoSource.swift`, fotoğrafı salt okunur ve `O_NOFOLLOW` ile açar. Dosya tanıtıcısının kimliği tarama kaydıyla eşleşirse Image I/O, `CGDataProvider` üzerinden istenen konumlardaki baytları `pread` ile okur. Bu yöntem hem iz hem teknik bilgi okumasında kullanılır. İşlemden önce ve sonra yoldaki dosyanın kimliği, boyutu, `mtime` ve `ctime` değerleri denetlenir.
- Kaydırıcı ve `SimilarityPreset` menüsü aynı `SweepModel.setSimilarityThreshold` yolunu kullanır. Hazır değerler iz hesaplamasını ve indeks anahtarlarını değiştirmez.
- Uygulama %100’de yalnızca birebir grupları döndürür. Daha düşük bir eşikte Image I/O, yön bilgisi uygulanmış en çok 128 piksellik küçük görsel üretir. Beyaz zemin üzerine 32 × 32 sRGB’ye indirgenen örnekten Accelerate vDSP matris çarpımıyla 63 bit DCT izi ve 8 × 8 renk özeti çıkar. Birebir grup başına okunabilen tek bir temsilci yeterlidir. Desteklenen biçimleri görüntülerde Image I/O, videolarda AVFoundation ve sistemin kullanabildiği çözücüler belirler.
- Skor, ağırlıklı Hamming uzaklığı ile ortalama renk farkını kullanır. En-boy oranlarının logaritmik farkı 0,18’i aşarsa skor sıfırdır. Görsel skor en fazla %99’dur. Bu ölçek uygulamaya özgüdür ve olasılık olarak kalibre edilmemiştir. Tek kareli GIF ve WebP sabit görüntü olarak işlenir.
- Hareketli GIF ve WebP için biçime özgü kare gecikmeleri, video için AVFoundation süre ve yön bilgisi kullanılır. Sürenin %10, %30, %50, %70 ve %90 noktalarından örnek alınır. İki süre arasında en fazla 150 ms veya uzun sürenin %8’i kadar fark kabul edilir, büyük olan sınır geçerlidir. İlk karenin Hamming uzaklığı, sabit ve hareketli içerikler için ayrı aday indekslerinde kullanılır. Ham puan beş kare puanının en küçüğüdür. 76–89 arasındaki ham puan, her karede en-boy oranlarının logaritmik farkı en fazla 0,03 ve 8 × 8 RGB ızgarasındaki mutlak kanal farkları ortalama en fazla 3, tek tek en fazla 16 ise 10 puana kadar yükseltilir. Düzeltilen puan 90’ı geçmez. Hareketli aday yarıçapı bu düzeltmenin kabul edebileceği en düşük ham puana göre hesaplanır. Örnekler ve saklanan izler değişmez. Aynı GIF veya WebP karesi birden çok örnekleme anını kapsadığında o kare bir kez işlenir ve izi ilgili konumların her birine yazılır. Ses karşılaştırılmaz. Sabit ve hareketli izler ayrı tutulur.
- Adaylar kalite sırasıyla ele alınır. Hamming indeksi en çok dört bit farkta izin verilen farktan bir fazla ayrık blok kullanır. En az bir blok eşleşmelidir. Daha geniş aralıkta iz dizisini doğrudan karşılaştırır. Birden çok referans uygunsa önce doğrudan skoru daha yüksek olan, sonra kalite sırasındaki ilk referans seçilir. Dolaylı eşleşme grupları zincir halinde birleştirmez. Bir dosya aynı anda yalnızca bir grupta bulunur.
- Kaydırıcı hazır görsel izleri kullanır. Eşik değişince mevcut işaretler ve otomatik işaretleme geri alma durumu temizlenir. Taşıma ve geri alma mevcut görsel izlerle grupları günceller. Görsel aşama başarısız olursa uygulama durumu bildirip %100 sonuçlarına döner.

## İnceleme ve güvenilirlik

Liste satırlarının kimliği dosya URL’sidir. İnceleme seçimi, işaretleme durumu ve önizleme birbirinden ayrıdır. Tam grubun işaretlenmesi istenirse görüntü sırasındaki ilk işaretsiz öğe korunur. **Otomatik İşaretle** benzer fotoğraf ve hareketli medya gruplarında önce piksel sayısına, ardından tanınan RAW/kayıpsız biçimlere, bit derinliğine ve değiştirilme zamanına bakar. Birebir grupta değiştirilme zamanı kullanılır. İşaretleme sırasında ağdan yeni bilgi okunmaz. `ReviewMarks.locked` elle korunan yolları otomatik tercihlerden ayrı tutar. Yeniden gruplamada kilitler aktarılır. Kaynaklar değiştiğinde yalnızca kapsamda kalan kilitler tutulur.

`SweepModel` sürükleme sırasında işlem girişlerini kapatır. `DeletionPlan` onay anında inceleme kimliği, eşik ve hedef kümesiyle doğrulanır. Benzer gruplardaki tüm hedefler ek onay gerektirir. İşlem başlangıcında işaretler tüketilir. `failedTargets` tamamlanmamış hedefleri aynı taramanın otomatik seçiminden çıkarır. Başarılı işlem baytları sonuçlar yenilenmeden önce mevcut dosyalardan hesaplanır.

Sağ panel öznitelikleri istek üzerine arka planda okur. Okunan dosyanın anlık kimliği tarama kaydıyla karşılaştırılır. Başarılı bilgiler birebir grupta özet ve medya türüne göre, benzer grupta dosya URL’sine göre yeniden kullanılır. Dosya değiştirilme zamanı her kopya için kendi dosya sisteminden gelir.

## Taşıma ve geri alma

- `CleanupService` işleri ana aktör dışında yürütür. Taşınacak medya ve en az bir işaretsiz kopyası, taşıma öncesi tarama anındaki dosya kimliğiyle doğrulanır. Eşlikçi tespiti aynı dizinde dosya adına ve bilinen uzantılara bakar. Olası eşlikçi bulunduğunda ilgili dosya taşınmaz.
- Yerel hedef `FileManager.trashItem` ile bulunur. NAS hedefi, bağlı hacim kimliği kullanılarak aynı paylaşımda ayrılır. Varsayılan çöp hedefi `#recycle/VoidSweep`. Özel çöp klasörü mevcut bir dizin olmalı ve aynı bağlı hacimde açılmalıdır. VoidSweep burada `.VoidSweep-Recycle` altında çalışır. Benzersiz alt klasörler aynı adlı dosyaların çakışmasını önler. Hacim destekliyorsa `renamex_np` hedefi atomik olarak korur. Diğer hacimlerde her iki yolun aynı bağlı hacimde olduğu tekrar kontrol edilir ve Foundation taşıma API’si kullanılır.
- Her dosyanın özgün yolu, kimliği, hedefi ve toplu işlem kimliği `~/Library/Application Support/VoidSweep/Undo/` içinde atomik JSON kaydında saklanır. NAS hedefi harekete geçmeden bilinir ve kayda yazılır. Yerelde Çöp Sepeti URL’si macOS dönüşünde kaydedilir. Süreç tam bu iki adım arasında kapanırsa hedefin bulunması için Finder gerekebilir. Günlük kilidi, aynı uygulama verisiyle eşzamanlı dosya taşıma girişimlerini sıralar.
- Geri alma özgün klasörü ve bağlı hacmi doğrular. Hedefteki dosya kaybolmuş, değişmiş veya özgün yol başka bir dosya tarafından kullanılıyorsa sorun bildirilir ve kayıt yeniden deneme için kalır. Önceki bir geri alma dosyayı zaten yerine koyduysa doğrulanan kayıt kapatılabilir. NAS yeniden bağlanırken aynı bağlama yolu ve paylaşım kimliği gerekir. Başarılı ağ geri alması yalnızca uygulamanın ilgili boş alt klasörünü kaldırır.
- Başarılı taşımalar mevcut incelemeden düşer. Yalnız mevcut taramanın işlem kimliğiyle geri alınan dosyalar yeniden görünür. Kayıt adı ve içindeki kimlik eşleşmelidir. Okunamayan kayıtlar ayrı sayılır ve korunur. Daha sonraki bir taramaya dönüldüyse sonuçları yenilemek için tekrar tarama yapılır.
