# Karar kaydı

[Dashboard](Dashboard.md) · Güncel davranış için [Ürün](Product.md) ve [Mimari](Architecture.md)

## Temizlik turlarında açık seçim

Elle konulan kilit otomatik kaliteden önce gelir. Kilit bir oturumdaki dosya yoluna aittir. Yeniden gruplama birden fazla kilidi aynı gruba getirirse hiçbiri kaldırılmaz. Taşıma hatası kalıcı silme için hazır seçim bırakmamalıdır. İşlem başladığında işaretleri tüketiriz. Tekrar denemek için yeniden işaretleme gerekir.

Silme onayı gerçek grup türüne bağlıdır. Düşük eşikte de yalnızca birebir gruplar seçilmiş olabilir. Karma gruplarda yanlış silmeyi azaltmak için yazılı onay ve dosya listesi kullanılır. Diskte boşalan alanı başka süreçler ve dosya sistemi de etkilediğinden başarılı silmelerin boyutunu tahmin olarak gösteririz.

## Hareketli medya puanı ve otomatik işaretleme

Kullanıcının güncel tercihiyle **Otomatik İşaretle** tüm gruplara uygulanır. Benzer gruplarda referans seçimindeki kalite sırası kullanılır. Elle kilitlenmiş kopyalar önceliklidir. Ses ve diğer sahneler karşılaştırılmadığı için uyarı, işaretlemeyi geri alma ve ayrı işlem onayı korunur.

Sıkıştırma kaynaklı iz farkları için beş karenin tümünde renk ve oran yakınlığı aranır. Ham puanı çok düşük veya tek bir örnekte bile bu sınırları aşan adaylara ek puan verilmez. %91 ve üzeri aynı kalır. Karşılaştırma taramada kaydedilen aynı verileri kullandığından mevcut indeks kayıtları geçerlidir.

## Hazır benzerlik eşikleri

[Ölçümde](Validation.md) %88, piksel ve yapı ölçütlerine göre yakın olan tüm çiftleri getiren en yüksek eşikti. %86, kalibrasyonda değiştirilmiş karşı örnekleri kabul etmeden sıkıştırılmış örneklerin en az %95’ini yakalayan en yüksek eşikti. Daha düşük eşiklerde belirsiz çift sayısı arttı. Varsayılan %90 kaldı. Hareketli örnek sayısı ve insan etiketleri türe özgü bir karar için yetersiz. Kullanıcı tek bir ortak eşik seçer.

## Tekrar taramasında değişken bekleme · 7b29281

Önceki iki SMB tekrarında 4,56 saniyelik farkın kaynağı keşif aşamasıydı. Sürenin büyük bölümü ilk medya girdisinden önce geçti. Diğer dizin okuma yöntemlerinde de ilk alt klasörü bekleme süresi değişti. NAS, ağ ve macOS önbelleği etkileri ayrı ölçülmedi. Yeni, değişen ve silinen dosyaları fark edebilmek için her taramada klasörleri yeniden listeliyoruz.

İndeks isabetlerinde aynı sorguyu kullanıyoruz. SQLite satırını aktör içinde kopyaladıktan sonra doğrulama ve çözme işlerini ayrı görevlerde yapıyoruz. Tüm işlerin indeksten geldiği aralıklarda eşzamanlılık daha hızlı artıyor. Dosya kimliği, zamanlar, bütünlük ve okuma sonrası denetimler korunuyor. İndeks biçimi değişmedi.

## Görsel okuma hızı ve WebP · 2026-12-17

Fotoğraf, animasyon ve video hazırlığı farklı süreler alır. Tek bir uzun video işlemi, saniyede tamamlanan dosya sayısını geçici olarak düşürebilir. Görsel analizde eşzamanlılık sınırını azaltmadan önce yavaşlamayı iki ölçümde doğruluyoruz. Okuma hatasında hemen geri çekiliyoruz. Donanım ve güç sınırları, SHA-256 aşaması, görsel çözünürlüğü ve süre toleransı korunuyor.

Sabit WebP fotoğraf gibi değerlendirilir. Hareketli WebP için Image I/O’nun verdiği kare sürelerini kullanıyoruz. GIF ile aynı beş zaman noktasını koruyoruz. Bir kare birden çok zaman noktasını kapsadığında izini tekrar kullanıyoruz. Önceki tek karelik WebP kayıtlarının animasyonları gizlememesi için yalnız WebP görsel anahtarını `visual-webp-v2` yaptık. Eski SHA-256 ve diğer biçimlerin geçerli görsel kayıtları kullanılabilir.

## Klasör keşfinde dosya yolları · 2026-12-17

SMB ölçümünde her dosya için `standardizedFileURL` çağırmak keşif süresinin çoğunu aldı. Dizin gezicisi zaten standartlaştırılan kökün altındaki girdileri verir. Kök aynı biçimdeyse doğrudan mutlak URL kullanılır. Böylece yeni, silinen ve değişen dosyalar için dizini yeniden okuma davranışı korunur.

Tüm girdilerde bu dönüşümü kaldırmak macOS’un `/private/var` ve `/var` biçimlerini farklı dosyalar gibi değerlendirmesine yol açtı. Kökün yazımı farklı olduğunda standartlaştırmayı koruyoruz. Özel çöp klasörü denetimi, örtüşen kökler ve işaretlerin dosya kimliği aynı yol kurallarını kullanır. Taşıma öncesi dosya denetimleri değişmedi.

## Yerel analiz indeksi ve hareketli medya · 2026-12-17

Kullanıcı geniş donanım desteği, yarım kalan analizleri yeniden kullanma, uyarlanabilir paralellik ve GIF/video benzerliği istedi. Yapay zekâ bu aşamada kapsam dışında. Swift görev grupları, Accelerate, Image I/O ve AVFoundation ile cihaz üzerinde çalışıyoruz. Sabit bir Mac modeline veya bellek miktarına bağlı ayar yok.

Dosya sistemi her taramada değişmiş olabilir. Bu yüzden klasörler tekrar listelenir ve yalnızca kimliği doğrulanan dosyanın tamamlanmış hesabı SQLite üzerinden kullanılır. Kullanıcı son kaynakları geri yükleyip taramayı başlatır. Seçimler, işaretler ve geri alma günlüğü analiz indeksinden bağımsızdır.

Aynı konumlardaki beş karenin benzerliği tüm videonun ve sesin eşit olduğunu göstermez. Bu aşamadaki elle işaretleme kararı yukarıdaki otomatik işaretleme kararıyla güncellendi. %100 eşiği yalnız boyut ve SHA-256 eşleşmesine ayrılmıştır.

## SMB üzerinde fotoğraf okuma · 2026-12-16

Synology DS223 üzerinde Image I/O'nun URL tabanlı kaynağı açıldığında aynı dosyanın SMB üzerinden bildirilen `ctime` değeri değişti. Bu yüzden her görsel aday değişmiş sayıldı. Fotoğraf izi ve öznitelikleri için doğrulanmış salt okunur dosya tanıtıcısına bağlı bir `CGDataProvider` kullanıyoruz. Böylece `ctime` denetimi korunuyor ve dosyanın tamamını belleğe alma zorunluluğu oluşmuyor. [Gerçek paylaşım sonuçları](Validation.md)

## Geri alma ve görsel indeks · 2026-12-16

Aynı yol farklı taramalarda farklı dosyalara ait olabilir. Bu nedenle oturumdaki geri alma güncellemesi işlem kimliğiyle sınırlandı. Okunamayan kayıtlar diğer işlemleri engellemez. En çok dört bit farkta ayrık bloklarla aday arama, daha geniş aralıkta ardışık iz karşılaştırması kullanılıyor. Skor ve %100 kuralı korundu.

## MIT lisansı · 2026-12-16

Göktuğ Örgün’ün isteğiyle VoidSweep [MIT Lisansı](../LICENSE) ile sunuluyor. Telif bildirimi kaynak deponun kökünde, aynı lisans metni uygulama paketinin kaynaklarında yer alır. [README](../README.md) üzerinde lisans ve geliştirici rozetleri bulunur.

## 0.4.0 · Görsel benzerlik ve kalite sırası · 2026-12-16

Kullanıcı farklı çözünürlük ve biçimdeki aynı fotoğrafları bulmak ve %10–%100 arasında eşik seçmek istedi. %100 bayt düzeyindeki SHA-256 gruplarına ayrıldı. %90, açılıştaki varsayılan görsel eşik. Image I/O ile yönü düzeltilen küçük görseller üzerinden DCT izi ve renk farkı hesaplanıyor. Görsel izler oturumda saklanıyor ve eşik değiştiğinde tekrar kullanılıyor. Benzer gruptaki her varyantın referans dosyaya doğrudan eşleşmesi gerekiyor.

Benzer grupta kalite sırası piksel sayısı, tanınan RAW veya kayıpsız biçim, bit derinliği ve değiştirilme zamanı. Birebir gruplar en son değiştirilen dosyayı koruyor. Video karşılaştırması birebir içerikle sürüyor. Kullanıcı Apple Neural Engine’in katkısını değerlendirmeyi önerdi. Mevcut algoritma Image I/O ve Swift hesaplaması kullanıyor. Vision feature print veya Core ML, gerçek fotoğraf örnekleri ve süre ölçümleriyle kıyaslanabilecek seçenekler.

Kullanıcı hazır `.app` paketini `dist/` altında istedi. Paketleme betiği `dist/VoidSweep.app` üretiyor. Yerel derleme ad hoc imzalı.

## 0.3.1 · Uygulama simgesi · 2026-12-16

Kullanıcının verdiği `VoidSweep.png` özgün kaynak olarak saklanıyor. macOS için dönüştürülmüş `scripts/VoidSweep.icns` paketlemede kullanılıyor.

## 0.3.0 · Medya önizleme ve toplu işaretleme · 2026-12-16

Kullanıcı binlerce sonucu tek tek işaretlemek yerine her grupta en iyi ve en yeni dosyayı korumak istedi. İlk uygulamada birebir grupların teknik özellikleri aynı olduğu için dosya değiştirilme zamanı kullanıldı. Önizleme seçimi ve taşıma işaretleri ayrı kaldı. Kullanıcı otomatik işaretlemeyi geri alabiliyor veya grupta korunacak dosyayı elle değiştirebiliyor.

Teknik bilgiler seçilen sonuç için arka planda okunuyor. Videoda yön dönüşümü çözünürlüğe uygulanıyor. Eşlikçi olabilecek aynı adlı fotoğraf, video ve yan dosyalar taşıma sırasında korunuyor.

## 0.2.1 · Marka bağımsız ağ hedefi · 2026-12-16

Kullanıcı bir Synology DS223 kullandığını, uygulamanın farklı NAS markalarında da çalışması gerektiğini belirtti. **Paylaşımın Çöp Kutusu** mevcut `#recycle` klasörünü varsayılan olarak kullanır. Farklı bir mevcut çöp klasörü de gösterilebilir. Özel hedef için aynı bağlı hacim doğrulanır. Kullanıcının hedef ve klasör tercihi yerelde saklanır.

## 0.2.0 · Taşıma ve geri alma · 2026-12-16

Kullanıcı yerelde Mac Çöp Sepeti, NAS’ta mevcut paylaşım çöp klasörü veya aynı paylaşımda isteğe bağlı ayırma ve her hedef için geri alma istedi. NAS’ta VoidSweep’in hedefe doğrudan taşıması, hedef yolu taşıma başlamadan geri alma kaydına yazmasına olanak verir. Hedef yoksa veya kullanılamıyorsa dosya bazında sorun bildirilir. Taşıma Geçmişi işlemleri ayrı gruplar halinde tutar. Özgün konumda bulunan aynı adlı başka bir dosya korunur.

## 0.1.0 · Başlangıç kapsamı ve proje yapısı · 2026-12-16

İlk dönüm noktası kullanıcının seçtiği klasörlerde birebir fotoğraf kopyalarını bulma, önizleme ve işaretlemeydi. Tarama, dosyaları adlarından bağımsız olarak boyut ve SHA-256 özetiyle karşılaştırır. Kullanıcı görsel tasarımı devretti ve SwiftUI’nin üç bölmeli yerleşimiyle Finder tarzı seçim uygulandı.

Finder veya macOS üzerinden bağlı SMB/NFS paylaşımları standart klasör seçicisinde kaynak olur. Kimlik doğrulama ve paylaşım bağlama macOS’a bırakılır. SwiftPM, bağımlılıksız proje ve Command Line Tools ile derlenebilirlik için seçildi. Yerel uygulama paketi SwiftPM çıktısından oluşturulur. Başka Mac’lere dağıtım için kimlik ve noter onayı ayrı ürün kararıdır.

`obsidian/` insan ve ajan için ortak proje hafızası olarak Git’te tutulur. Kökteki `AGENTS.md` devir girişidir. Kişisel Obsidian pencere durumu yerelde tutulur.
