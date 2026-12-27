# Durum ve devir

[Dashboard](Dashboard.md) · [Proje hafızası](MemoryBank.md) · [Doğrulama](Validation.md) · `e409c6a` tabanı

## Güncel sürüm

**0.4.0, build 6** · [Kaynak geçmişi](https://github.com/goktugorgn/VoidSweep/commits/main/) · [main dalının testleri](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain)

- İlk 0.4.0 sürümünün kaynak tabanı `308053a`. Son değişikliklerde sürüm numarası korunarak `dist/VoidSweep.app` yeniden üretildi. Yerel paket arm64, minimum macOS 27.0 ve ad hoc imzalı.
- Temiz yerel derlemede 65 test geçti. Satır kapsamı çekirdekte %95,2 ve uygulama modelinde %89,2. SwiftUI penceresi ayrıca elle denenmeli. [Ortam ve kapsam](Validation.md) · [H.264 denemesi](Development.md#kalıcı-indeks-ve-hareketli-medya)
- Kalıcı indeksle 1.000 sentetik JPEG iki ayrı süreçte tarandı. İlk tarama 252,7 ms, ikinci tarama 164,8 ms sürdü. Her iki çalışmada aynı sayıda grup ve sıfır sorun görüldü. Bu süreler yerel disk ve çekirdek için geçerlidir.

## Son değişiklikler

- **Temizlik turları.** Elle kilitler, hatalı işlemlerin ayrılması, toplu işaret temizleme, benzer gruplar için yazılı silme onayı ve başarılı boyut özeti eklendi. [Yerel testler](Validation.md) geçici dosyalar kullandı.

- **Hareketli medya.** [Salt okunur karşılaştırmada](Validation.md) %90 eşiğinde kontrollü hareketli örneklerde 48 kaçırma 36’ya indi. Gerçek grup üyelikleri aynı kaldı. **Otomatik İşaretle** hareketli gruplarda da tek kopya koruyor. Ses ve ara kareler hâlâ kontrol edilmeli.

- **Benzerlik.** [Aynı 1.000 dosyada kalibrasyon](Validation.md) sonrası %90 varsayılanı korundu. Hazır eşiklerden %88 ve %86 da seçilebiliyor. Gerçek çiftlerin insan değerlendirmesi bekliyor.

- **İndeks okuma.** SQLite sorgusu bağlantı başına bir kez hazırlanıyor. Doğrulama ve JSON çözme paralel yürütülüyor. Tamamı indeksten gelen ölçüm aralıklarında görev sayısı donanım sınırına kadar daha hızlı artıyor.

- **WebP.** Tek kareli WebP fotoğraflarla, animasyonlar GIF ve videolarla karşılaştırılıyor. Eski WebP görsel kayıtları ilk taramada yeniden hesaplanıyor. Diğer geçerli kayıtlar korunuyor.
- **Görsel hazırlık.** Geçici yavaşlamalarda eşzamanlı görev sayısı hemen azaltılmıyor. Okuma hatasında sınır hemen düşüyor.
- **Klasör keşfi.** Aynı kökteki dosyalarda tekrarlanan yol işlemleri azaltıldı. macOS aynı kökü farklı biçimde verdiğinde yol standartlaştırması korunuyor.
- **Tekrar tarama.** SQLite indeksi tamamlanan dosya özetlerini ve görsel izleri saklıyor. Son klasörler ve eşik kullanıcı isteğiyle geri geliyor. Yeni tarama klasörleri yeniden listeliyor. İşaretler geri yüklenmiyor.
- **Performans.** Eşzamanlı okuma sayısı makine kaynaklarına, güç ve ısı durumuna ve işlerin tamamlanma hızına uyarlanıyor. Fotoğraf izi Accelerate ile hesaplanıyor. Yapay zekâ kullanılmıyor.
- **Eşleşme.** %100 boyut ve SHA-256 eşleşmesine ayrıldı. Daha düşük eşiklerde hareketli GIF, WebP ve videolar beş kare ve süre üzerinden karşılaştırılıyor. Ses analiz edilmiyor. Otomatik işaretleme hareketli medya gruplarında da teknik kaliteye göre bir kopya koruyor.
- **Koruma.** İnceleme ve taşıma onayı ayrı adımlar. Her grupta en az bir kopya kalıyor. Mac Çöp Sepeti ve aynı ağ paylaşımındaki hedefler için geri alma geçmişi, analiz indeksinden ayrı tutuluyor.

## Gerçek SMB ölçümü

[Aynı 1.000 dosyada](Validation.md) ilk tarama 137,54 sn, ikinci tarama 7,81 sn sürdü. Tekrarın 7,73 saniyesi klasör keşfine gitti. Sıcak önbellekle altışar denemede görsel izleri doğrulama ve yükleme medyanı 75,17 ms’den 21,90 ms’ye indi. NAS ilk girdiyi verene kadar beklenen süre hâlâ değişiyor. Önceki tam arşiv karşılaştırması kullanıcının süre tercihiyle durduruldu. Tam taramayı kendiliğinden başlatma.

## Açık doğrulamalar

1. **Arayüz ve medya.** [Yerel arayüz denemesinde](Development.md#yerel-arayüz-denemesi) klasörleri geri getirme, iptal, eşik değişimi ve işaretleri denetle. Gerçek GIF, WebP ve video çiftlerinde farklı kare hızları, süreler ve kodeklerle kaçan veya ilgisiz eşleşmeleri kaydet.
2. **Ağda geri alma.** [SMB ve NFS denemesini](Development.md#smb-ve-nfs-denemesi) yalnız yazma izni olan deneme paylaşımında sentetik dosyalarla yap. Kesintiden sonra aynı yola yeniden bağlanmayı ve kalan kayıtları kontrol et.

Eşlikçi dosyalar ve Apple Photos gibi ürün kararları için [sınırlar ve açık kararlar](Product.md#sınırlar-ve-açık-kararlar) bölümüne bak.
