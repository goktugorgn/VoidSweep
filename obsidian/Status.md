# Durum ve devir

[Dashboard](Dashboard.md) · [Proje hafızası](MemoryBank.md) · [Doğrulama](Validation.md) · 2026-12-17

## Güncel sürüm

**0.4.0, build 6** · [Kaynak kodu 524bae2](https://github.com/goktugorgn/VoidSweep/commit/524bae2c0e3c85ad38761e685d67d71a2525290a) · [main dalının testleri](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain)

- İlk 0.4.0 sürümünün kaynak tabanı `308053a`. Son değişikliklerde sürüm numarası korunarak `dist/VoidSweep.app` yeniden üretildi. Yerel paket arm64, minimum macOS 27.0 ve ad hoc imzalı.
- [VoidSweep tests](https://github.com/goktugorgn/VoidSweep/actions/runs/49909069286) ve [CodeQL](https://github.com/goktugorgn/VoidSweep/actions/runs/49909068371) `524bae2` için başarılı. GitHub Actions üzerinde Swift testleri, kapsam özeti ve release paket kontrolü tamamlandı.
- Temiz yerel derlemede 46 test geçti. Satır kapsamı çekirdekte %94,8 ve uygulama modelinde %86,9. SwiftUI penceresi ayrıca elle denenmeli. [Ortam ve kapsam](Validation.md) · [H.264 denemesi](Development.md#kalıcı-indeks-ve-hareketli-medya)
- Kalıcı indeksle 1.000 sentetik JPEG iki ayrı süreçte tarandı. İlk tarama 252,7 ms, ikinci tarama 164,8 ms sürdü. Her iki çalışmada aynı sayıda grup ve sıfır sorun görüldü. Bu süreler yerel disk ve çekirdek için geçerlidir.

## Son değişiklikler

- **Tekrar tarama.** SQLite indeksi tamamlanan dosya özetlerini ve görsel izleri saklıyor. Son klasörler ve eşik kullanıcı isteğiyle geri geliyor. Yeni tarama klasörleri yeniden listeliyor. İşaretler geri yüklenmiyor.
- **Performans.** Eşzamanlı okuma sayısı makine kaynaklarına, güç ve ısı durumuna ve işlerin tamamlanma hızına uyarlanıyor. Fotoğraf izi Accelerate ile hesaplanıyor. Yapay zekâ kullanılmıyor.
- **Eşleşme.** %100 boyut ve SHA-256 eşleşmesine ayrıldı. Daha düşük eşiklerde hareketli GIF ve videolar beş kare ve süre üzerinden karşılaştırılıyor. Ses analiz edilmiyor. Benzer hareketli medya gruplarını kullanıcı elle işaretliyor.
- **Koruma.** İnceleme ve taşıma onayı ayrı adımlar. Her grupta en az bir kopya kalıyor. Mac Çöp Sepeti ve aynı ağ paylaşımındaki hedefler için geri alma geçmişi, analiz indeksinden ayrı tutuluyor.

## Açık doğrulamalar

1. **Kısa SMB ölçümü.** Önceki `0c0a992` koduyla 190.078 medya dosyası keşfedildi. Tam karşılaştırma kullanıcının süre tercihiyle durduruldu. [1.000 dosyalık eski ölçüm](Validation.md) yalnız seçilen örneği kapsıyor. Tam taramayı kendiliğinden başlatma. Yeni bir deneme istenirse aynı küçük örneklemin [ilk ve ikinci taramasını](Development.md#büyük-arşiv-ölçümü) salt okunur karşılaştır.
2. **Arayüz ve medya.** [Yerel arayüz denemesinde](Development.md#yerel-arayüz-denemesi) klasörleri geri getirme, iptal, eşik değişimi ve işaretleri denetle. Gerçek GIF ve video çiftlerinde farklı kare hızları, süreler ve kodeklerle kaçan veya ilgisiz eşleşmeleri kaydet.
3. **Ağda geri alma.** [SMB ve NFS denemesini](Development.md#smb-ve-nfs-denemesi) yalnız yazma izni olan deneme paylaşımında sentetik dosyalarla yap. Kesintiden sonra aynı yola yeniden bağlanmayı ve kalan kayıtları kontrol et.

Eşlikçi dosyalar ve Apple Photos gibi ürün kararları için [sınırlar ve açık kararlar](Product.md#sınırlar-ve-açık-kararlar) bölümüne bak.
