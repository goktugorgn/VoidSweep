# Ürün kapsamı ve kullanım akışı

[Dashboard](Dashboard.md)

VoidSweep, Mac’te veya bir NAS paylaşımında seçilen klasörlerdeki fotoğraf kopyalarını incelemek için tasarlandı. Tipik kullanımda bir NAS alt klasörü tek başına taranır. Aynı oturuma birkaç kaynak eklendiğinde tarama o kaynakların birleşiminde eşleşme arar.

## Tarama ve temizlik

1. SMB/NFS paylaşımı gerekiyorsa macOS ile bağla. VoidSweep’te standart klasör seçicisinden yerel veya bağlı klasörleri ekle.
2. **Fotoğraf Benzerliği** ayarını %10–%100 aralığında seç ve **Tara** ile alt klasörleri de içeren bir oturum başlat. %100 birebir dosya eşleşmelerini gösterir. Daha düşük eşikler görsel olarak benzer fotoğrafları da gruplar. Varsayılan eşik %90’dır. Arayüz, keşif ve karşılaştırma aşamalarını gösterir. Okuma sorunları sonuçlardan incelenebilir.
3. Sonuç listesindeki fotoğraf ve video gruplarını incele. Sağ panel çözünürlük, biçim, dosya boyutu, değiştirilme tarihi ve gömülü çekim bilgilerini gösterir. Videoda okunabiliyorsa süre, kare hızı ve kodek de gösterilir. Değiştirilme tarihleri listede dosyalar arasında kıyaslanır. `Space` ya da çift tıklama Quick Look’u açar.
4. **Otomatik İşaretle** ile her grupta öncelikli dosyayı koru ve diğerlerini işaretle. Benzer grupta piksel sayısı önce gelir. Biçim, bit derinliği ve değiştirilme zamanı eşitlikleri çözer. Birebir grupta en son değiştirilen dosya korunur. Tam eşitlikte sonuç sırası kullanılır. **İşaretlemeyi Geri Al** önceki işaretlere dönmeyi sağlar. `Shift`, `⌘` ve **Seçileni İşaretle** ile elle toplu seçim de yapılabilir.
5. **Bu Kopyayı Koru** ile bir grupta korunacak dosyayı değiştir ya da **İşareti Kaldır** ile seçili işaretleri temizle. **Finder’da Göster** seçili dosyayı Finder’da bulur.
6. **İşaretlileri Taşı** ile onay ekranını aç. Yerel dosyalar Mac Çöp Sepeti’ne gider. NAS hedefi olarak **Paylaşımın Çöp Kutusu** veya **VoidSweep ayırma klasörü** seçilebilir.
7. **Taşıma Geçmişi → Geri Al** ile bir işlemin dosyalarını özgün konumlarına döndür. Özgün konum doluysa mevcut dosya korunur ve ilgili geri alma kaydı tekrar denemek için geçmişte kalır.

Önizleme seçimi ile işaretler ayrı durumlardır. Kaynak değişikliği ve yeni tarama önceki inceleme oturumunu sıfırlar. Taşıma Geçmişi, uygulama yeniden açıldığında da korunur.

**Paylaşımın Çöp Kutusu** varsayılan olarak bağlı paylaşımın kökündeki mevcut ve yazılabilir `#recycle` klasörünü kullanır. **Klasör Seç** ile farklı ad veya konumdaki mevcut çöp klasörünü gösterebilirsin. Özel hedefin dosyayla aynı bağlı paylaşımda bulunması gerekir. **Varsayılanı Kullan** ile `#recycle` davranışına dönülür.

VoidSweep dosyayı seçilen hedefin içindeki kendi alt klasörüne taşır ve özgün yolu geri alma kaydında tutar. Hedef bulunamaz veya izin verilmezse kaynak dosya yerinde kalır ve uygulama sorunu gösterir. NAS, çöp klasörünün izinlerini ve saklama süresini yönetir.

İsteğe bağlı ayırma klasörü, seçilen ağ kökünde `.VoidSweep-Quarantine` adıyla oluşturulur. Seçilen kökün altında ayrı bir ağ paylaşımı bağlandıysa o paylaşımın kökü kullanılır. İki hedef de aynı ağ paylaşımında saklama alanı kullanır. Geri alma, dosya kayıtlı hedefte erişilebilir olduğu sürece mümkündür.

Tarama sonrasında değişen fotoğraflar, korunacak kopyası artık bulunamayan gruplar ve aynı adlı MOV/MP4, XMP veya AAE eşlikçisi bulunan fotoğraflar taşıma sırasında sorun olarak gösterilir. Başarılı dosyalar geçmişe girer ve işaretli kalanlar sonuçlarda ayrı incelenebilir.

## Açık ürün kararları

- Görsel skor, aynı görüntünün farklı çözünürlük ve dosya biçimindeki sürümlerini bulmak için kullanılır. Düşük bir eşik daha geniş adaylar verir. Video eşleşmeleri birebirdir.
- Live Photo ve RAW eşlikçilerinin birlikte taşınabilmesi ileride değerlendirilecek. Şimdiki iş akışı, eşlikçili öğeleri kullanıcı incelemesine bırakıyor. Fotoğraf önizleme desteği macOS’un ilgili biçim ve RAW desteğine bağlı.
- Daha sonra değerlendirilecek başlıklar, hatırlanan kaynaklar ve tarama oturumları, korunan kaynak klasör ve Apple Photos arşivi.
