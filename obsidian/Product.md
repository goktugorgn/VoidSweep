# Ürün kapsamı ve kullanım

[Dashboard](Dashboard.md) · [Güncel durum](Status.md)

VoidSweep, seçtiğin Mac ve bağlı ağ klasörlerinde birebir fotoğraf ve video kopyalarını ve görsel olarak benzer fotoğraf, GIF, WebP ve videoları inceler. Bir NAS klasörünü tek başına tarayabilir ya da birden çok kaynak ekleyip bunların birleşiminde eşleşme arayabilirsin. SMB/NFS bağlantısını macOS üzerinden kur.

## Tara ve incele

1. **Klasör Ekle** ile kaynakları ekle ve **Tara**. Tarama alt klasörleri kapsar. **Okuma Sorunları** erişilemeyen veya okunamayan öğeleri gösterir.
2. **Medya Benzerliği** ayarı %10–%100 arasında çalışır ve uygulama açıldığında %90’dan başlar. **Hazır eşikler** tüm türler için %100, %90, %88 ve %86 sunar. Daha düşük değerler daha fazla aday getirir. Yüzde, eşleşmenin doğru olma olasılığını göstermez. %100 yalnızca aynı boyutta ve aynı SHA-256 özetiyle doğrulanan dosya kopyalarını gösterir. Daha düşük eşikler benzer fotoğraf, hareketli GIF, WebP ve video gruplarını da getirir.
3. Eşiği tarama sonrasında da değiştirebilirsin. İlk görsel karşılaştırma medya dosyalarının izlerini hazırlar. Sonraki ayarlamalar aynı oturumdaki izleri kullanır. **Birebir Sonuçlara Dön** görsel hazırlığı durdurup %100 sonuçlarını gösterir.
4. Sağ panel dosyanın biçimini, boyutunu, çözünürlüğünü ve değiştirilme tarihini gösterir. Okunabilir gömülü veriler varsa fotoğrafta çekim tarihi ve kamera bilgisi, videoda süre, kare hızı ve kodek de görünür. `Space` veya çift tıklama Quick Look’u açar.

Görsel skor, aynı görüntünün farklı çözünürlük ve biçimdeki sürümlerini karşılaştırmak için hesaplanan bir eşiktir. Düşük değer daha geniş bir aday kümesi verir. Her dosya en fazla bir sonuç grubunda görünür. Bir birebir kopya grubu görsel varyantlarla birleştiğinde üyeleri benzer grubun içinde gösterilir.

Hareketli GIF, WebP ve videolarda süre ve beş örnek kare değerlendirilir. Tek kareli GIF ve WebP fotoğraf sayılır. Farklı çözünürlüklerdeki veya farklı biçimlerdeki hareketli içerikler eşleşebilir. Ses, ara sahneler ve GIF tekrar sayısı değerlendirilmez. Kırpılmış ya da zamanlaması değişmiş videolar gözden kaçabilir. Görseli çözülemeyen dosyalar birebir sonuçlarda kalabilir.

## Yeniden başlatma ve yerel kayıtlar

- **Tara** kaynakları yeniden listeler. Her tamamlanmış dosya özeti veya görsel iz yerel indekse ayrı ayrı kaydedilir. Kayıtlı analizlerin kaçının kullanıldığı sonuç bölümünde gösterilir. İndeks açılamazsa tarama yeni hesaplarla sürer.
- Uygulamayı yeniden açtığında **Son tarama → Klasörleri Geri Getir** ile son klasörleri ve eşiği çağır. Bağlantı kesildiyse aynı paylaşımı aynı konuma bağla. Listeyi kontrol edip **Tara** ile devam et. Yarım kalan dosya baştan okunur. **Klasörleri Unut** tercih kaydını kaldırır. Analiz indeksi ve taşıma geçmişi ayrı saklanır.

## Hangi kopya kalır?

Önizleme seçimi ve kaldırma işareti ayrı durumlardır. `Shift` aralık, `⌘` ayrı satırları seçer. **Seçileni İşaretle** seçili dosyaları taşıma adayı yapar ve her grupta en az bir kopyayı işaretsiz bırakır.

- **Otomatik İşaretle** benzer fotoğraf grubunda piksel sayısını önceliklendirir. Eşitlikte tanınan RAW veya kayıpsız biçim, bit derinliği ve değiştirilme zamanı değerlendirilir. Kalite sırası dosyanın ölçülebilen teknik özelliklerine dayanır.
- Benzer hareketli medya gruplarında da aynı kalite sırasıyla bir kopya korunur ve diğerleri işaretlenir. Kilitli kopyalar otomatik ve elle işaretlemeden korunur. Ses, kare hızı ve sıkıştırma kalitesi sıralamaya katılmaz. Taşımadan önce sonucu kontrol et.
- Birebir grupta en son değiştirilen dosya korunur. Tam eşitlikte sonuç sırasındaki ilk dosya kalır.
- **Bu Kopyayı Koru** seçilen yolu kilitler, gruptaki diğer kilitsiz ve hatasız dosyaları işaretler. Birden fazla kilit varsa hepsi korunur. **Kilidi Kaldır** kendi başına dosyayı işaretlemez. Kilitler eşik değişimi ve yeniden taramada sürer. Yol kaynak kapsamından çıkınca veya pencere oturumu kapanınca kilit kalkar.
- **Tüm İşaretleri Temizle** kilitleri bırakır ve kaldırma işaretlerini temizler. **İşareti Kaldır** seçili işaretleri temizler. **İşaretlemeyi Geri Al** son otomatik işlemin önceki işaretlerini geri getirir.
- Eşiği değiştirmek, kaynak listesini değiştirmek veya yeniden taramak mevcut işaretleri temizler. Satır seçimi ve işaretler oturum kapanınca kaybolur.

## Temizlik turları

Kaydırıcı sürüklenirken taşıma, silme ve işaretleme devre dışıdır. Yeni eşik veya işaretleme başladığında önceki işlem özeti kapanır. Taşıma, silme ve geri alma başladığında işaretler ve otomatik işaretlemeyi geri alma durumu sıfırlanır. İşlem başarısız olursa yeniden seçim gerekir. Hata veren hedefler aynı taramada otomatik seçimden çıkarılır.

**Kalıcı Olarak Sil** penceresi hedef yollarını, eşleşme türlerini, eşiği, sayıları ve boyutu gösterir. Benzer gruptan bir hedef bile varsa SİL veya SIL yazılmalıdır. Yalnız birebir gruplarda düğme onayı yeterlidir. Yalnız başarılı silmelerin mantıksal boyutu tahmini kazanıma girer. Dosya sistemi ve NAS anlık görüntüleri nedeniyle fiziksel alan farkı değişebilir. Kalıcı silme geri alınamaz.

## Taşı ve geri al

**İşaretlileri Taşı** ve ardından **Taşı** ile işlemi başlat. Hedef, dosyanın bulunduğu hacme göre seçilir.

| Konum | Hedef |
| --- | --- |
| Mac | macOS Çöp Sepeti |
| NAS, varsayılan çöp klasörü | Paylaşım kökündeki mevcut, yazılabilir `#recycle` klasörünün `VoidSweep` altı |
| NAS, özel çöp klasörü | **Klasör Seç** ile aynı paylaşımda gösterilen mevcut konumun `.VoidSweep-Recycle` altı |
| NAS, ayırma klasörü | Taranan ağ kökündeki `.VoidSweep-Quarantine` altı. Dosya ayrı bir bağlı paylaşım içindeyse o paylaşımın kökü kullanılır. |

Seçilen NAS hedefi ve özel klasör tercihi uygulama yeniden açıldığında korunur. **Varsayılanı Kullan** özel klasör tercihini temizler ve her paylaşımın kendi `#recycle` yoluna döner. Birden fazla paylaşım içeren taramada özel klasör sadece bulunduğu paylaşımın dosyalarını kabul eder. NAS kutusunun izinleri ve saklama süresi sunucu ayarlarına bağlıdır. Ayırma ve NAS çöp klasörleri paylaşımda yer kullanmaya devam eder.

**Taşıma Geçmişi → Geri Al** ile bir işlemi özgün konumuna döndür. Özgün yol doluysa mevcut dosya korunur ve kayıt yeniden denemek için kalır. Geri alma, taşınmış dosyaya, özgün klasöre ve özgün hacme erişim gerektirir. Uygulama kapatılıp açıldığında taşıma geçmişi kalır.

Tarama sonrası değişen dosyalar, gruptaki korunacak kopyası kaybolan dosyalar ve aynı adlı eşlikçisi bulunan öğeler sorun olarak gösterilir. Başarılı dosyalar geçmişe girer. Geçmişte okunamayan kayıt sayısı gösterilir ve diğer işlemler geri alınabilir. Kısmi işlemlerde kalan adaylar sonuçlarda incelenebilir.

## Sınırlar ve açık kararlar

- Şu anki görsel ölçüm farklı boyut ve biçimdeki aynı kareyi hedefler. Belirgin kadraj değişiklikleri ve seri çekimler ayrı değerlendirme ister.
- Önizleme ve teknik öznitelikler macOS’un ilgili biçimi okuyabilmesine bağlıdır. Gömülü bilgi eksikse önizleme paneli mevcut dosya bilgilerini gösterir.
- Live Photo ve RAW eşlikçilerinin birlikte taşınması, korunan kaynak klasörler ve Apple Photos arşivi sonraki ürün kararlarıdır.
- Doğrulanan SMB ve açık NFS senaryoları [Doğrulama](Validation.md) sayfasında kayıtlıdır.
