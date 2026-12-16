# Doğrulama kaydı

[Dashboard](Dashboard.md) · [Tekrar etme adımları](Development.md)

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

- Kalıcı indeksle aynı küçük SMB örnekleminin ilk ve ikinci taraması. [Ölçüm adımları](Development.md#büyük-arşiv-ölçümü)
- SwiftUI penceresinde kaynakları geri getirme, eşik değişimi ve işaretleme. 5.000 grup testi hazır grupların işaretlenmesini ölçer.
- Gerçek fotoğraf, GIF ve video çiftlerinde eşik kalibrasyonu ve farklı kodeklerin denenmesi.
- Gerçek NFS üzerinde tarama, taşıma ve geri alma. SMB ve NFS bağlantısının işlem sırasında kesilmesi ve aynı yola yeniden bağlanma.
- Dağıtım kararı verilirse hedef Mac’lerde kurulum, dağıtım imzası ve noter onayı.

Yeni sonuç kaydına sürümü veya commit’i, macOS ve araç setini, kullanılan protokolü ve testi arayüzden mi çekirdekten mi yaptığını ekle.
