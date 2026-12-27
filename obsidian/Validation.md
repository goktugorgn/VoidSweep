# Doğrulama kaydı

[Dashboard](Dashboard.md) · [Tekrar etme adımları](Development.md)

## Temizlik turları · 0.4.0 build 6

`e409c6a` tabanındaki yerel değişiklikler macOS 27.3.1 arm64 ve Swift 6.4.4 ile temiz derlemede sınandı. 65 test geçti. Satır kapsamı çekirdekte %95,2 ve uygulama modelinde %89,2. Release paketinin imzası, Info.plist, lisans, çalıştırılabilir dosyası ve simgesi kontrol edildi. Önceki commit’in [test](https://github.com/goktugorgn/VoidSweep/actions/runs/52122134952) ve [CodeQL](https://github.com/goktugorgn/VoidSweep/actions/runs/52122134570) koşuları geçti. Bu ölçüm yeni yerel sürüme aittir.

- Sentetik dosyalar ve geçici bir çöp klasörüyle kısmi taşıma, aynı hedefte izin hatası, tekrar deneme, eşik değişimi, geri alma, kalıcı silme ve yeniden tarama aynı oturumda geçti. Gerçek NAS kullanılmadı.
- Elle kilitlenen düşük çözünürlüklü kopya, birden çok kilit, toplu temizleme, kaynak değişimi, sürükleme sırasında işlem engeli ve eski onayın reddi doğrulandı.
- Değiştirilmiş hedef silinmedi. Karma seçimde boş onay işlemi başlatmadı. Yazılı onaydan sonra eşlikçisi olan dosya korundu. Yalnızca başarıyla silinen 2 bayt sayıldı.
- Geçici proje kopyasında SwiftUI silme penceresi hareketli medya seçimiyle `NSHostingView` içinde 490 × 481 punto ölçüldü. Yerleşim belirsizliği saptanmadı. Bu ayrı deneme test kapsamına dahil değil. Pencere elle tıklanmadı.

## Hareketli medya ve otomatik işaretleme · 0.4.0 build 6

`39624c4` tabanındaki yerel değişiklikler macOS 27.3.1 arm64 ve Swift 6.4.4 ile sınandı. Önceki commit’in [macOS testleri](https://github.com/goktugorgn/VoidSweep/actions/runs/52120730801) ve [CodeQL denetimleri](https://github.com/goktugorgn/VoidSweep/actions/runs/52120731609) geçmişti. Yeni sürümün temiz yerel derlemesinde 61 test geçti. Çekirdek satır kapsamı %95,0 ve model kapsamı %87,8. SwiftUI elle denenmedi. Release paketinin imzası, Info.plist, simge, lisans ve çalıştırılabilir dosyası doğrulandı.

### Salt okunur SMB kontrolü

Aynı 1.000 dosyanın yol ve boyut özeti doğrulandı. Ölçüm sürecinin bağlı birimlere yazması engellendi. 993 benzersiz kaynağın 30’u hareketli GIF, 7’si animasyonlu WebP, 150’si MP4 idi. Okuma hatası yoktu. %100’de 7, %90’da 16 grubun üyelik ve skor özetleri önceki ölçümle aynıydı. %45–99 arasındaki 55 eşikte gerçek çiftlerin gruplara katılımı değişmedi. %86, %88 ve %90’da gerçek hareketli medya grubu çıkmadı. İnsan etiketli gerçek kopyalarla doğrulama açık.

Otomatik işaretleme yalnızca bellekte denendi. 55 eşikte her grubun ilk sıradaki kopyası korundu. %90’da 16 kopya korundu, 16 işaretlendi. %88’de 19 korundu, 19 işaretlendi. %86’da 20 korundu, 21 işaretlendi. Taşıma ve silme yapılmadı. Yerel sentetik testte 240 × 160 MP4 kopyalarından biri korundu, diğer MP4 ve 120 × 80 GIF işaretlendi. WebP ve MP4 grubunda geri alma ve eşik değişimi sınandı.

### Kontrollü hareketli örnekler

Aşağıdaki kalibrasyonun aynı kaynak ayrımı ve kare dönüşümleri kullanıldı. Kontrol kümesindeki 62 hareketli kaynağın ikişer sıkıştırılmış sürümünde kaçırılan çiftler aşağıda. Her hücre eski ve yeni sonuçları gösterir.

| Tür | Pozitif | %90 | %88 | %86 |
|---|---:|---:|---:|---:|
| GIF | 20 | 7 → 4 | 4 → 2 | 4 → 2 |
| Animasyonlu WebP | 4 | 3 → 2 | 3 → 2 | 2 → 1 |
| MP4 | 100 | 38 → 30 | 24 → 18 | 14 → 10 |
| Toplam | 124 | 48 → 36 | 31 → 22 | 20 → 13 |

Üç eşikte de 62 hareketli karşı örnekte yanlış eşleşme 0 kaldı. [55 eşiğin önceki ve yeni sayıları](MotionCalibration.csv) kalibrasyon ve kontrol kümelerini ayrı gösterir. Tek negatif dönüşüm türü, az sayıda animasyonlu WebP ve önceden kullanılan kontrol kümesi genellemeyi sınırlar. Karelerin JPEG sıkıştırması tam video kodlama testi değildir. Sabit görsellerin kontrol puanları değişmedi.

## Benzerlik kalibrasyonu · 0.4.0 build 6

`4648b38` tabanında macOS 27.3.1 arm64 ve Swift 6.4.4 ile geçici ölçüm aracı çalıştırıldı. SMB üzerinde yazma engellendi. Önceki yol ve boyut özeti aynıydı. 5.738.538.905 baytlık örneklemde 787 fotoğraf, 26 sabit WebP, 7 animasyonlu WebP, 30 hareketli GIF ve 150 MP4 vardı. Okuma sorunu çıkmadı. %100’de 7 ve %90’da 16 grubun üyelik ve puan özetleri önceki ölçümle eşleşti.

Hazır eşiklerin eklenmesinden sonra temiz yerel derlemede 59 test geçti. Çekirdek kapsamı %94,9 ve model kapsamı %87,8. SwiftUI menüsü elle denenmedi. Release paketinin imzası, Info.plist, simge, çalıştırılabilir dosyası ve lisansı doğrulandı.

### Arşivdeki çiftler

Birebir kopyalar birleştirildikten sonra 806 sabit ve 187 hareketli temsilci kendi sınıflarında karşılaştırıldı. 341.806 çift için uygulama puanından ayrı olarak 64 × 64 örneklerde RGB ortalama mutlak hatası ve 8 × 8 bloklarda parlaklık SSIM ortalaması kullanıldı. Her karede hata ≤10 ve SSIM ≥0,90 ise süreleri uyumlu çiftler yakın sayıldı. En yüksek hata ≥25 ve en düşük SSIM ≤0,55 ise veya süre farkı uzun sürenin en az %25’i ise uzak sayıldı. Süre oranı hesabında payda en az 1,875 saniye. Diğer çiftler belirsiz. Gruplarda aynı temsilciye ait kopyalar hariç tüm çiftler sayıldı.

| Eşik | Yakın bulunan | Yakın kaçan | Belirsiz bulunan | Uzak bulunan |
|---|---:|---:|---:|---:|
| %90 | 8 | 2 | 1 | 0 |
| %88 | 10 | 0 | 2 | 0 |
| %86 | 10 | 0 | 5 | 0 |

Bu üç eşikte birebir gruplar dışındaki sonuçlar fotoğraflardı. İnsan etiketleri olmadığı için gerçek hata oranları bilinmiyor. Özellikle hareketli içeriklerde aynı beş kareye dayanan iki yöntem de aradaki değişimleri kaçırabilir.

### Kontrollü örnekler

Yola göre sıralanan her türde her üçüncü temsilci kontrole ayrıldı. 663 kaynak kalibrasyonda, 330 kaynak kontrolde kullanıldı. Her kaynağın küçük görseli veya beş karesi bellekte JPEG 0,85 ile ve ayrıca boyutlar üçte ikiye indirilerek JPEG 0,65 ile sıkıştırıldı. İki sürüm de eşleşmeli. Karşı örnekte görüntünün merkezinde toplam alanın dörtte biri siyah ve beyaz bloklarla kaplandı. Hareketli içerikte yalnız son örnek kare kapatıldı. Bu değişim eşleşmemeli. Beş karede en düşük puan kullanıldı. Bu deney gerçek video kodlama, zaman kayması veya ses farklarını sınamaz.

| Kontrol | Pozitif | Negatif | Kaçan %90 | Kaçan %88 | Kaçan %86 |
|---|---:|---:|---:|---:|---:|
| Fotoğraf | 520 | 260 | 91 | 53 | 35 |
| Sabit WebP | 16 | 8 | 1 | 0 | 0 |
| Animasyonlu WebP | 4 | 2 | 3 | 3 | 2 |
| GIF | 20 | 10 | 7 | 4 | 4 |
| MP4 | 100 | 50 | 38 | 24 | 14 |
| Toplam | 660 | 330 | 140 | 84 | 55 |

Üç eşikte de 330 karşı örnekte yanlış eşleşme yoktu. %86 kalibrasyonda 1.326 pozitifin 1.260’ını ve kontrolde 660 pozitifin 605’ini yakaladı. Format başına kalibrasyonda sıfır yanlış eşleşmeyle en az %95 yakalama sağlayan en yüksek değerler fotoğraf ve MP4 için %86, sabit WebP için %85, animasyonlu WebP için %80 ve GIF için %79 oldu. Küçük kümelerde bunlar keşif amaçlıdır. [Eşiklere göre toplu sayılar](Calibration.csv) %45–99 aralığında eğitim ve kontrol için doğru pozitif, kaçan, yanlış pozitif ve doğru negatif sayılarını içerir. AWEBP animasyonlu WebP’yi gösterir.

## 7b29281 · İkinci tarama ve SQLite sorguları

### 12,15 saniyeden 16,72 saniyeye çıkış

Önceki iki tarama çiftinde keşif 9,934 saniyeden 15,290 saniyeye çıktı. Görsel hazırlık ise 2,161 saniyeden 1,356 saniyeye indi. Toplam 4,562 saniyelik artışı keşifteki 5,356 saniyelik artış açıklıyor. Uzun ölçümde ilk medya girdisi 15,258 saniyede bildirildi. Ayrı ölçümde 4,872 saniyelik keşfin 4,791 saniyesi ilk alt klasörden girdi beklerken geçti. `FileManager`, `readdir` ve `getattrlistbulk` denemelerinde bekleme değişkendi. Ağ, sunucu ve macOS dizin önbelleği etkileri birbirinden ayrılmadı.

### Aynı 1.000 dosyada iki süreç

macOS 27.3.1 arm64, Swift 6.4.4, SDK 27.3, gerçek SMB, Swift `-O` ile ölçülen VoidSweepCore. Kesintiden önce 167/993 aşamasında kalan işlem ölçüme alınmadı. Yeniden bağlantı sonrası yeni bir yerel indeksle başlandı. Her tarama sürecinde `/Volumes` altına yazma engellendi. Dosya yol ve boyutlarının sıralı özeti önceki örnekle aynıydı. 787 diğer görsel, 33 WebP (7 hareketli), 30 hareketli GIF ve 150 MP4, toplam 5.738.538.905 bayt. Örnek seçimi keşif süresine dahildir.

| Ölçüm | Boş yerel indeks | Aynı indeksi açan ikinci süreç |
| --- | ---: | ---: |
| İlk medya girdisi bildirimi | 3,676 sn | 2,250 sn |
| Keşif (ilk bildirim dahil) | 10,102 sn | 7,733 sn |
| Birebir karşılaştırma | 0,746 sn | 0,011 sn |
| Görsel hazırlık | 126,680 sn | 0,063 sn |
| %90 gruplama | 10,21 ms | 3,79 ms |
| Toplam | 137,538 sn | 7,811 sn |
| Kullanılan özet / iz | 0 / 0 | 18 / 993 |
| Tepe bellek | 149 MiB | 17 MiB |

İkinci taramanın %99’u keşifte geçti. 16,715 sn ile 7,811 sn arasındaki farkın tamamı uygulama değişikliğine bağlanamaz. macOS, Swift sürümü, SMB oturumu ve önbellek koşulları aynı değildi. Önceki bağlantıya ait indeks anahtarları yeni oturumdakilerden farklıydı. Dosya kimliği ve zaman damgaları üzerinden karşılaştırılan 18 özet ve 993 görsel izin içerikleri aynıydı. İki taramada da sıfır sorun, %100’de 7 çift, %90’da 7 birebir ve 9 benzer grupta 32 dosya görüldü. Üyelikler ve skor özetleri önceki ölçümle eşleşti.

### Sıcak önbellekle karşılaştırma

Aynı Mac ve SMB oturumunda aynı dolu yerel indeks kullanıldı. Bir hazırlık taraması hariç tutuldu. İki sürüm ayrı süreçlerde altışar kez çalıştırıldı. Her çiftte sıra tersine çevrildi. 12 ölçümün hepsinde 18 özet ve 993 iz kullanıldı, üyelik ve skorlar eşleşti, okuma sorunu yoktu.

| Süre (medyan ve aralık) | 69a07f2 | 7b29281 |
| --- | ---: | ---: |
| Keşif | 36,42 ms (35,61–176,67) | 35,99 ms (35,78–696,59) |
| Görsel izleri doğrulama ve yükleme | 75,17 ms (74,43–333,20) | 21,90 ms (21,43–23,27) |
| Toplam | 168,79 ms (115,17–375,91) | 63,02 ms (62,07–725,19) |

Görsel iz aşamasının medyanı %70,9 kısaldı. Önceki macOS 27.2.1 oturumunda aynı yöntemle ölçülen 75,99 ms ve 22,63 ms de aynı yönde sonuç verdi. Bu seri, tüm arşivin veya uzun aradan sonraki ikinci taramanın süresini tahmin etmez.

### Yerel doğrulama

`7b29281` temiz derlemesinde 58 sıralı Swift testi geçti. Satır kapsamı çekirdekte %94,9 (1898/2000), SweepModel’de %87,6 (472/539). Testler eşzamanlı sorguları, eski ve yenilenen kayıtları, okuma hatalarını ve görev sınırını kapsadı. SwiftUI elle denenmedi. 0.4.0 build 6 yerel arm64 paketinin plist, çalıştırma izni, simge, lisans ve ad hoc imzası doğrulandı.

## 2026-12-17 · Görsel okuma ve WebP · 4de4b53 sonrası

macOS 27.2.1 arm64, Swift 6.4.2 ve gerçek SMB paylaşımı. Ön ölçümde eski kod, aynı örnek içinden seçilen 160 dosyanın görsel hazırlığında 46,01 saniyenin 27,99 saniyesini tek okuyucu sınırında geçirdi. 32 MP4, 10 GIF, 10 WebP ve 108 diğer görsel işlendi. Paralel işler arasında en fazla süreyi MP4 işlemleri aldı.

Düzeltilmiş çekirdek Swift `-O` ile ayrı bir ölçüm aracında çalıştırıldı. Tarama süreçlerinin `/Volumes` altına yazması engellendi. Önceki 1.000 dosyanın yol ve boyut özeti doğrulandı. 787 diğer görsel, 33 WebP, 30 GIF ve 150 MP4 vardı. İki ayrı süreçten ilki boş bir yerel indeks kullandı, ikincisi aynı indeksi yeniden açtı. Sistem ve NAS önbellekleri temizlenmedi. İşlem sırası, ön ölçümler ve ağ koşulları süreleri etkileyebilir.

| Aşama | Önceki ilk | Yeni ilk | Önceki tekrar | Yeni tekrar |
| --- | ---: | ---: | ---: | ---: |
| Keşif | 5,745 sn | 3,890 sn | 9,934 sn | 15,290 sn |
| Birebir karşılaştırma | 0,586 sn | 0,150 sn | 0,050 sn | 0,060 sn |
| Görsel analiz | 225,987 sn | 152,577 sn | 2,161 sn | 1,356 sn |
| %90 gruplama | 7,31 ms | 3,87 ms | 8,76 ms | 9,35 ms |
| Toplam | 232,326 sn | 156,622 sn | 12,153 sn | 16,715 sn |
| Tepe bellek | 118 MiB | 108 MiB | 21 MiB | 21 MiB |

İlk görsel analiz 73,41 saniye (%32,5) kısaldı. İkinci geçişte 18 özet ve 993 görsel izin tamamı kullanıldı. Bu kez klasör keşfi daha uzun sürdüğü için toplam tekrar süresi arttı. İki yeni geçişte de sorun sayısı sıfırdı.

Yerel SQLite kayıtlarının bütünlük değerleri denetlendi. Dosya kimlikleri üzerinden 18 SHA-256 özeti ve 993 görsel iz önceki sonuçla karşılaştırıldı. 780 diğer görüntü, 26 sabit WebP, 30 GIF ve 150 MP4 için tüm iz alanları ve 18 dosya özeti aynıydı. Yalnızca 7 hareketli WebP tek kareden beş kare ve süreye geçti. %100’de 7 çift, %90’da 7 birebir ve 9 benzer grupta 32 dosya bulundu. Grup üyelikleri ve skorların özetleri önceki iki geçişle eşleşti. Bu örnekte hareketli eşleşme çıkmadı. Eşleşme doğruluğu gerçek dosyalarda elle etiketlenmedi.

50 sıralı Swift testi geçti. Sentetik örneklerde WebP, GIF ve MP4 çapraz eşleşmesi, tek kareli WebP, eski WebP kaydının geçersiz kılınması, tekrarlanan kare zamanları ve görsel okuma sınırları sınandı. Satır kapsamı çekirdekte %94,9 (1810/1907), SweepModel’de %86,9 (445/512). SwiftUI penceresi elle denenmedi. Yerel 0.4.0 build 6 release paketinin plist, arm64, çalıştırma izni, simge, lisans ve ad hoc imza doğrulamaları geçti.

## 2026-12-17 · NAS klasör keşfi · 0.4.0 build 6 · 03a3034 sonrası

macOS 27.2.1 arm64, Swift 6.4.2, VoidSweepCore `-O`, gerçek SMB. Tanı amaçlı bir listelemede 8,408 saniyenin 8,185 saniyesi dosya yollarını standartlaştırmaya gitti. Aynı kök önekine sahip girdilerde dizin gezicisinin mutlak URL’si kullanıldı. İlk denemede tüm girdilere uygulanan kısayol, `/var` ile `/private/var` eşdeğerliğini bozdu. Bu deneme durduruldu ve aşağıdaki ölçümlere katılmadı. Düzeltmeden sonra 47 sıralı test geçti. Yeni test örtüşen kökleri, bağlantıları, özel karakterleri ve özel çöp klasörü sınırlarını kapsıyor. Satır kapsamı çekirdekte %94,8 (1781/1878), SweepModel’de %86,9 (445/512). SwiftUI elle denenmedi. 0.4.0 build 6 yerel release paketi yeniden derlendi. Plist, çalıştırma izni, arm64, simge, lisans ve ad hoc imza kontrolleri geçti.

Düzeltilmiş kodda önceki 820 görsel, 30 hareketli GIF ve 150 MP4’ün yol ve boyut listesinin SHA-256 özeti her iki geçişte doğrulandı. Tarama süreçlerinin `/Volumes` altına yazması engellendi. İlk süreç yeni ve boş bir yerel indeksle başladı, ikinci süreç aynı indeksi açtı. 18 SHA-256 adayı ve 993 görsel iz vardı. İkinci süreç bunların tamamını kullandı.

| Aşama | Önceki ilk | Yeni ilk | Önceki tekrar | Yeni tekrar |
| --- | ---: | ---: | ---: | ---: |
| Keşif ve seçim | 17,149 sn | 5,745 sn | 20,930 sn | 9,934 sn |
| Birebir karşılaştırma | 0,867 sn | 0,586 sn | 0,011 sn | 0,050 sn |
| Görsel hazırlık | 241,366 sn | 225,987 sn | 0,091 sn | 2,161 sn |
| %90 gruplama | 8,08 ms | 7,31 ms | 2,76 ms | 8,76 ms |
| Toplam | 259,390 sn | 232,326 sn | 21,034 sn | 12,153 sn |
| Tepe bellek | 115 MiB | 118 MiB | 20 MiB | 21 MiB |

Keşif ilk geçişte %66,5 ve tekrarda %52,5 kısaldı. Toplam süre sırasıyla %10,4 ve %42,2 azaldı. Tekrarda görsel hazırlık 2,07 saniye uzadı. İndeksteki kayıtların yeniden kullanılması dosya kimliği denetimlerini kaldırmıyor. Sistem ve NAS önbellekleri boşaltılmadı. Ön ölçümler ve ağ koşulları süreleri etkileyebilir. Sonuçlar tek bir örneklem ve iki ayrı ölçüm çiftiyle sınırlı.

Dört geçişte de %100 ve %90 için grup üyelikleri ve eşleşme skorlarının özetleri aynı kaldı. %100’de 7 çift, %90’da 7 birebir ve 9 benzer grupta 32 dosya vardı. 180 hareketli içerik işlendi, hareketli medya eşleşmesi ve okuma sorunu çıkmadı.

## 2026-12-17 · 03a3034 · SMB üzerinde kalıcı indeks

macOS 27.2.1 arm64, Swift 6.4.2, Swift `-O`, VoidSweepCore `524bae2`. İki ayrı süreçte aynı SMB paylaşımı tarandı. Ölçüm için derlenen geçici kopyada keşif klasör sırasıyla 820 diğer görsel, 30 GIF ve 150 MP4 ile sınırlandı. Tarama süreçlerinin `/Volumes` altına yazması engellendi. İlk süreç ayrı, boş bir yerel SQLite indeksi kullandı. İkincisi bu indeksi açtı. Sistem ve NAS önbellekleri boşaltılmadı.

İkinci işlemde 1.000 dosyanın yol ve boyut listesinin özeti ilk işlemle eşleşti. Toplam medya 5.738.538.905 bayt, eş boyutlu 18 SHA-256 adayı 31.570.298 bayttı. Ağ üzerinden aktarılan bayt sayısı ölçülmedi.

| Aşama | İlk tarama | İkinci tarama |
| --- | ---: | ---: |
| Keşif ve örnek seçimi | 17,149 sn | 20,930 sn |
| Birebir karşılaştırma | 0,867 sn | 0,011 sn |
| Görsel hazırlık | 241,366 sn | 0,091 sn |
| %90 gruplama | 8,08 ms | 2,76 ms |
| Toplam | 259,390 sn | 21,034 sn |
| Tepe bellek | 115 MiB | 20 MiB |
| İndeksten kullanılan özet / iz | 0 / 0 | 18 / 993 |

İki geçişte de 813 tek kareli ve 180 hareketli iz tüm dosyaları temsil etti. 30 GIF ve 150 MP4 için beşer kare işlendi. Her iki taramada sorun sayısı sıfırdı. %100’de 7 çift, %90’da 7 birebir ve 9 benzer grupta toplam 32 dosya bulundu. İki eşikte de grup üyelikleri ve skorların özetleri geçişler arasında aynıydı. Bu örnekte hareketli medya eşleşmesi görülmedi. Eşleşmeler elle değerlendirilmedi.

İkinci tarama %91,9 daha kısa sürdü. Sürenin %99,5’i klasör keşfine gitti. Bu tek ölçüm çifti bütün arşivin hızını veya önceki sürüme göre kazanımı göstermez. Önceki kod MP4 karelerini analiz etmiyordu.

## 2026-12-17 · 524bae2 · Kalıcı indeks ve hareketli medya · 0.4.0 build 6

[Kaynak kodu](https://github.com/goktugorgn/VoidSweep/commit/524bae2c0e3c85ad38761e685d67d71a2525290a) için [VoidSweep tests](https://github.com/goktugorgn/VoidSweep/actions/runs/49909069286) ve [CodeQL](https://github.com/goktugorgn/VoidSweep/actions/runs/49909068371) başarıyla tamamlandı. GitHub’ın `xcode-27` çalıştırıcısında Swift testleri, kapsam raporu, release derlemesi, plist, çalıştırma izni, simge, lisans ve imza kontrolleri geçti.

### Yerel doğrulama

macOS 27.2.1 arm64, Swift 6.4.2, SDK 27.2 ve Command Line Tools. Temiz derleme ve son tekrar dahil 46 sıralı Swift Testing testi geçti. Son satır kapsamı çekirdekte %94,8 (1769/1866), SweepModel'de %86,9 (445/512), SwiftUI ve girişte %0 (0/1857). Yerel release 0.4.0 build 6 paketinin arm64, minimum macOS 27.0, plist, çalıştırma izni, simge, lisans ve ad hoc imzası doğrulandı.

- Yönetilen ortamda H.264 kodlama ve çözme kullanılamadı. macOS erişimiyle oluşturulan sentetik H.264 MP4 test kaynağına eklendi. Çözücüye erişen testlerde aynı hareketin GIF ve MP4 sürümleri %90'da eşleşti. %100'de yalnız MP4 çiftinin kalması, sonradan farklılaşan GIF kareleri, süre farkı, tek kareli GIF, bozuk video ve elle işaretleme denetlendi.
- SQLite için geçici klasörün gerçek üst yolu çözüldü. Yeniden açma, aynı boy ve zamanda dosya değişimi, hasarlı veritabanı, kısmi iptal, erişilemeyen kökün geri gelmesi, uyarlanabilir okuma sınırları ve sonuç sıralaması test edildi. Bağlantı kesintisi yerel klasör adı değiştirilerek benzetildi.

Test dağılımı taşıma ve geri almada 16, birebir taramada 7, kalıcı indeks ve okuma hızında 5, medya incelemede 5, hareketli medyada 3, fotoğraf benzerliğinde 6 ve uygulama modelinde 4 testtir. [Kod ve test haritası](MemoryBank.md#değişiklikten-teste)

### Yerel indeks ölçümü

Yerel diskte Swift `-O` ile iki ayrı süreçte aynı 1.000 sentetik JPEG tarandı. 640 × 480 boyutlu 900 görsel ve 100 birebir kopya kullanıldı. Dosya üretimi sürelerin dışında kaldı. İşletim sistemi önbelleği boşaltılmadı. İki taramada da 100 birebir grup, %90'da toplam 206 grup ve sıfır sorun görüldü.

| Ölçüm | Boş indeks | İndeks yeniden açıldı |
| --- | ---: | ---: |
| Keşif | 104,9 ms | 100,2 ms |
| Birebir karşılaştırma | 19,3 ms | 11,5 ms |
| Görsel hazırlık | 125,3 ms | 50,1 ms |
| %90 gruplama | 3,2 ms | 3,0 ms |
| Toplam | 252,7 ms | 164,8 ms |
| Tepe bellek | 24 MiB | 19 MiB |
| İndeksten kullanılan özet / iz | 0 / 0 | 396 / 900 |

Bu sürümde gerçek SMB/NFS, büyük arşiv ve SwiftUI penceresi denenmedi. Aşağıdaki gerçek paylaşım ölçümleri önceki koda aittir. Sentetik JPEG deneyi ağ aktarımını veya video çözme süresini ölçmez.

## 2026-12-17 · 0c0a992 · Salt okunur SMB arşiv ölçümü

Synology DS223, SMB 3.1.1, macOS 27.2.1 arm64, Swift 6.4.2 ve SDK 27.2. Yerelde Swift `-O` ile derlenen çekirdeğe yalnız ölçüm için sayaçlar ve küçük testte örnek sınırı eklendi. Arayüz süreleri dahil değil. Ağın fiziksel bağlantı türü doğrulanmadı. NAS'ta taşıma, silme ve yazma yapılmadı.

Paylaşım keşfi 1.699,69 saniyede 190.078 medya dosyası (456,85 GB) buldu. Bunların 2.473'ü GIF, 19.580'i MP4. Aynı boyuttaki 53.893 dosya (50,78 GB) SHA-256 adayı oldu. Kullanıcının isteğiyle tam karşılaştırma durduruldu. Tüm arşivin kopya sayısı bilinmiyor.

Ayrı ölçümde klasör sırasına göre ilk 820 diğer görsel, 30 GIF ve 150 MP4 seçildi. Örnek 5,74 GB. Önbellekler boşaltılmadı. Örnek seçimi öncesinde aynı paylaşımda keşif yapıldı. Keşif 35,283 sn, 18 adayın (31,57 MB) SHA-256 karşılaştırması 1,504 sn, toplam birebir tarama 36,787 sn sürdü. 7 birebir çiftte 14 dosya bulundu. Fazladan kopyalar toplam 2.118.679 bayt. Örnekteki GIF ve MP4 dosyaları için eş boyutlu aday çıkmadı. Bu ölçümdeki eski kod GIF için yalnız ana kareyi kullanıyordu. MP4 yalnız birebir kontrole giriyordu.

850 görseli temsil eden 843 iz 88,573 saniyede hazırlandı. 30 GIF'in tamamı işlendi. İlk %90 gruplama 6,90 ms, hazır izlerle tekrar %90 5,84 ms, %75 4,21 ms ve %10 7,47 ms sürdü. Tüm ölçüm 125,389 saniye, tepe bellek 131 MiB, sorun sayısı sıfır. %90'da 7 birebir ve 10 benzer grupta toplam 48 dosya, %75'te 30 grupta 79 dosya çıktı. İki eşikte de GIF eşleşmedi. %10'da 27 GIF dahil 847 görsel 44 benzer gruba girdi. Bu geniş eşikte birebir çiftler benzer gruplara katıldı. Benzerlik sonuçları elle doğrulanmadı.

## 2026-12-16 · fb14542 · GitHub Actions

`main` dalına push ile başlayan [49896139403 numaralı koşu](https://github.com/goktugorgn/VoidSweep/actions/runs/49896139403) 3 dakika 13 saniyede başarıyla tamamlandı. GitHub'ın `xcode-27` çalıştırıcısında [macOS işi](https://github.com/goktugorgn/VoidSweep/actions/runs/49896139403/job/153769843549) kaynakları aldı, araç sürümlerini gösterdi, Swift Testing ve kapsam özetini çalıştırdı. Release paketinin plist, çalıştırma izni, simge, lisans ve imza kontrolleri geçti.

## 2026-12-16 · 0.4.0 build 6 · Commit öncesi tekrar

macOS 27.2.1 arm64, Swift 6.4.2, SDK 27.2 ve Command Line Tools ile yeni modül önbelleği ve yeni SwiftPM dizinlerinde 37 sıralı test geçti. xUnit ve kapsam özeti çekirdekte %93,7, SweepModel'de %86,3 ve SwiftUI ile uygulama girişinde %0 verdi. Temiz release paketinde çalıştırma izni, plist, simge, lisans, arm64 ve ad hoc imza doğrulandı.

İş akışındaki kabuk adımları `bash -n` ile doğrulandı. `actionlint` 1.7.12 yalnız `xcode-27` etiketini tanımadı. [GitHub'ın çalıştırıcı listesinde](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) bulunan bu etiket geçici yerel yapılandırmaya eklenince denetim geçti. Uzak çalıştırma sonuçları [Tests geçmişinde](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml) commit bazında izlenebilir.

## 2026-12-16 · b531555 üzerine SMB düzeltmesi ve temiz derleme

macOS 27.2.1 arm64, Swift 6.4.2, SDK 27.2 ve Command Line Tools. Taşınmış depo yolundaki eski Clang önbelleği `SwiftShims` hatası verdi. Yeni modül önbelleği ve ayrı SwiftPM derleme dizinleriyle önce 35, fotoğraf okuma düzeltmesinden sonra 37 sıralı Swift Testing testi geçti. Yeni testler yol değiştirildiğinde açık dosyadan okuma ve sembolik bağlantı reddini kapsıyor. xUnit ve SwiftPM özeti çekirdekte %93,7 (1360/1451), SweepModel'de %86,3 (409/474), SwiftUI ve girişte %0 (0/1802). Bağlayıcı arama yolu ve benzetilmiş Çöp Sepeti bookmark uyarıları testleri engellemedi.

Yerel release 0.4.0 build 6 temiz dizinden yeniden paketlendi. arm64, minimum macOS 27.0, plist, simge, lisans ve ad hoc imza doğrulandı. İş akışı YAML olarak ayrıştırıldı. Uzak depo tanımlı olmadığı için GitHub üzerinde koşulmadı.

### Synology DS223 · Gerçek SMB, salt okunur

Kullanıcının seçtiği `Media` paylaşımının tamamı Swift `-O` ile derlenen çekirdek ve normal tarama filtreleriyle tarandı. Yerel ölçüm kodu keşifte bayt toplamlarını, aşama sürelerini ve süreç tepe belleğini kaydetti. 20 medyanın mantıksal boyutu 26.193.578.935 bayt. Bunların 16'sı fotoğraf (9 JPEG, 7 PNG, toplam 7.391.080 bayt), 4'ü video. Aynı boyutlu 4 adayın SHA-256 için okunan toplamı yalnız 5.134 bayt. İki birebir grup bulundu.

İlk sürümde görsel iz hazırlığında 14 adayın tamamı değişmiş sayıldı. URL üzerinden Image I/O açılışında bildirilen `ctime` değişirken cihaz, inode, boyut ve `mtime` aynı kaldı. Salt okunur dosya tanıtıcısına geçince iki tekrarda da sorun sayısı sıfır oldu. Her iki tekrarda 16 fotoğrafın çözünürlüğü okundu ve kimlik kontrolleri geçti.

| Aşama | Düzeltme sonrası ilk ölçüm | Hemen sonraki tekrar |
| --- | ---: | ---: |
| Keşif | 720 ms | 150 ms |
| Birebir karşılaştırma | 13,68 ms | 0,47 ms |
| 14 görsel iz hazırlama | 482 ms | 81 ms |
| İlk %90 gruplama | 0,09 ms | 0,07 ms |
| Hazır izlerle %100, %90, %75, %10 | Her biri ≤0,02 ms | Her biri ≤0,02 ms |
| Tarama ve gruplama toplamı | 1,215 sn | 0,231 sn |
| Süreç tepe belleği | 26 MiB | 27 MiB |

%100 ve %90'da iki birebir grup (4 dosya), %75'te ayrıca bir benzer grup (toplam 6 dosya), %10'da üç benzer ve iki birebir grup (toplam 12 dosya) bulundu. Eşleşmeler görsel olarak sınıflandırılmadı. Sistem ve NAS önbellekleri boşaltılmadı. Fiziksel bağlantı türü bilinmiyor. Ölçüm arayüzü ve sonradan yapılan çözünürlük kontrolünü kapsamıyor. NAS'ta taşıma, geri alma veya bağlantı kesme yapılmadı.

## 2026-12-16 · b531555 üzerine yerel değişiklikler

macOS 27.2.1 arm64, Swift 6.4.2, SDK 27.2 ve Command Line Tools. Yönetilen ortam komutlarıyla başlangıçta 16, son durumda sıralı ve kapsam ölçümlü 35 Swift Testing testi geçti. xUnit ve SwiftPM raporundan satır kapsamı VoidSweepCore %93,7 (1301/1389), SweepModel %86,3 (409/474), SwiftUI ve giriş %0. Sentetik MOV, bozuk günlük, eski işlem, hedef hazırlanırken değişen korunan dosya, yol çakışması, iptal, eşik ve seçim testleri dahil. Çöp ve ağ taşıma benzetimdir. Yerel testte bookmark için sandbox uyarıları çıktı. Gerçek SMB/NFS, 150 GB arşiv ve arayüz denenmedi.

10.000 sentetik 63 bit izde Swift -O ile Hamming uzaklığı 4 için yalnız aday arama ve ekleme eski ağaçta 127 ms, yeni indekste 3,5 ms sürdü. Tek yerel ölçüm. %10–%99 adayları ayrı testte tam karşılaştırmayla doğrulandı.

Release 0.4.0 build 6 yeniden paketlendi. İmza, plist, simge, lisans ve arm64 çalıştırılabilir dosya doğrulandı. YAML ayrıştırıldı ve test özeti yerelde çalıştı. GitHub üzerinde koşulmadı.

## 2026-12-16 · 0.4.0

| Kontrol | Ortam ve gözlem |
| --- | --- |
| Yeniden derleme ve paket | macOS 27.2.1, Apple Swift 6.4.2, macOS 27.2 SDK ve Command Line Tools ile release derlendi. `dist/VoidSweep.app` sürüm 0.4.0, build 6 ve arm64. `Info.plist`, paket içindeki simge ve ad hoc imza doğrulandı. |
| Otomatik testler | 16 Swift Testing testi sıralı çalıştırmada geçti. Geçici yerel dosyalar ve ağ paylaşımı benzetimleri kullanıldı. |
| Görsel eşik ve kalite | İzole release penceresinde 640 × 480 PNG ile 240 × 180 JPEG %90’da üç dosyalı benzer gruba girdi. Otomatik seçim büyük PNG’yi korudu. %100’de yalnız iki birebir PNG kaldı. %10’a geçildiğinde benzer grup yeni tarama başlatmadan döndü. |

Otomatik testler; çok kaynaklı birebir tarama, aynı boyutta farklı içerik, eksik kaynak, iptal, EXIF ve yön bilgisi, 5.000 grupta otomatik işaretleme, kalite sırası, eşiğin %100 davranışı, çeşitli taşıma hataları, eşlikçi koruması ve geri alınan dosyanın önbellekten yeniden gruplanması gibi senaryoları kapsar.

## Önceki sürümlerdeki gerçek cihaz testleri

| Sürüm | Ortam | Doğrulanan |
| --- | --- | --- |
| 0.3.1 | Yerel macOS paketi | `VoidSweep.png` kaynak görselinden üretilen macOS simgesi, paket simge kaydı ve uygulama imzası. |
| 0.3.0 | Yerel masaüstü, sentetik PNG ve MOV | PNG için 320 × 220 ve 90° dönüşümlü MOV için 220 × 320 çözünürlük. Video süresi, kare hızı ve kodek. Tek işlemle iki gruptaki eski kopyaları işaretleme, işaretleri geri alma ve korunacak kopyayı değiştirme. |
| 0.2.1 | Synology DS223, `Media` paylaşımı, gerçek SMB | Varsayılan `#recycle`, aynı paylaşımda ayırma ve özel çöp klasöründe güncel taşıma çekirdeğiyle özgün yol, hedef, bayt eşitliği ve geri alma kaydının kapanması. |
| 0.2.0 | Synology DS223, `Media` paylaşımı, gerçek SMB | Arayüzden `#recycle` ve ayırmaya taşıma ve geri alma. Çöp klasörü erişilemezken hata bildirildi ve kaynak dosya yerinde kaldı. |
| 0.2.0 | Yerel Mac Çöp Sepeti | Sentetik PNG Çöp Sepeti’ne taşındı. Uygulama yeniden açıldıktan sonra dosya özgün konumuna bayt bayt aynı içerikle döndü. |

0.2.1’de özel hedefin taşıma ve geri alması gerçek SMB üzerinde çekirdekten doğrulandı. O oturumda yeni klasör seçicinin uçtan uca arayüz denemesi otomasyon zaman aşımına uğradı.

## Açık doğrulamalar

- SwiftUI penceresinde kaynakları geri getirme, eşik değişimi ve işaretleme. 5.000 grup testi hazır grupların işaretlenmesini ölçer.
- Gerçek fotoğraf, GIF ve video çiftlerinde eşik kalibrasyonu ve farklı kodeklerin denenmesi.
- Gerçek NFS üzerinde tarama, taşıma ve geri alma. SMB ve NFS bağlantısının işlem sırasında kesilmesi ve aynı yola yeniden bağlanma.
- Dağıtım kararı verilirse hedef Mac’lerde kurulum, dağıtım imzası ve noter onayı.

Yeni sonuç kaydına sürümü veya commit’i, macOS ve araç setini, kullanılan protokolü ve testi arayüzden mi çekirdekten mi yaptığını ekle.
