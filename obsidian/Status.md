# Durum ve devir

[Dashboard](Dashboard.md) · [Proje hafızası](MemoryBank.md) · [Doğrulama](Validation.md) · 2026-12-17

## Güncel sürüm

**0.4.0, build 6** · [Kaynak geçmişi](https://github.com/goktugorgn/VoidSweep/commits/main/) · [main dalının testleri](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain)

- İlk 0.4.0 sürümünün kaynak tabanı `308053a`. Son değişikliklerde sürüm numarası korunarak `dist/VoidSweep.app` yeniden üretildi. Yerel paket arm64, minimum macOS 27.0 ve ad hoc imzalı.
- Klasör keşfi değişikliğiyle yerelde 47 test geçti. Satır kapsamı çekirdekte %94,8 ve uygulama modelinde %86,9. SwiftUI penceresi ayrıca elle denenmeli. [Ortam ve kapsam](Validation.md) · [H.264 denemesi](Development.md#kalıcı-indeks-ve-hareketli-medya)
- Kalıcı indeksle 1.000 sentetik JPEG iki ayrı süreçte tarandı. İlk tarama 252,7 ms, ikinci tarama 164,8 ms sürdü. Her iki çalışmada aynı sayıda grup ve sıfır sorun görüldü. Bu süreler yerel disk ve çekirdek için geçerlidir.

## Son değişiklikler

- **Klasör keşfi.** Aynı kökteki dosyalarda tekrarlanan yol işlemleri azaltıldı. macOS aynı kökü farklı biçimde verdiğinde yol standartlaştırması korunuyor.
- **Tekrar tarama.** SQLite indeksi tamamlanan dosya özetlerini ve görsel izleri saklıyor. Son klasörler ve eşik kullanıcı isteğiyle geri geliyor. Yeni tarama klasörleri yeniden listeliyor. İşaretler geri yüklenmiyor.
- **Performans.** Eşzamanlı okuma sayısı makine kaynaklarına, güç ve ısı durumuna ve işlerin tamamlanma hızına uyarlanıyor. Fotoğraf izi Accelerate ile hesaplanıyor. Yapay zekâ kullanılmıyor.
- **Eşleşme.** %100 boyut ve SHA-256 eşleşmesine ayrıldı. Daha düşük eşiklerde hareketli GIF ve videolar beş kare ve süre üzerinden karşılaştırılıyor. Ses analiz edilmiyor. Benzer hareketli medya gruplarını kullanıcı elle işaretliyor.
- **Koruma.** İnceleme ve taşıma onayı ayrı adımlar. Her grupta en az bir kopya kalıyor. Mac Çöp Sepeti ve aynı ağ paylaşımındaki hedefler için geri alma geçmişi, analiz indeksinden ayrı tutuluyor.

## Gerçek SMB ölçümü

[1.000 dosyalık salt okunur ölçümde](Validation.md) 820 görsel, 30 hareketli GIF ve 150 MP4 tarandı. Klasör keşfi ilk geçişte 17,15 saniyeden 5,75 saniyeye, tekrarda 20,93 saniyeden 9,93 saniyeye indi. Toplam süreler 232,33 sn ve 12,15 sn oldu. Dört geçişin grup üyelikleri ve skorları eşleşti. Önceki tam arşiv karşılaştırması kullanıcının süre tercihiyle durduruldu. Tam taramayı kendiliğinden başlatma.

## Açık doğrulamalar

1. **Arayüz ve medya.** [Yerel arayüz denemesinde](Development.md#yerel-arayüz-denemesi) klasörleri geri getirme, iptal, eşik değişimi ve işaretleri denetle. Gerçek GIF ve video çiftlerinde farklı kare hızları, süreler ve kodeklerle kaçan veya ilgisiz eşleşmeleri kaydet.
2. **Ağda geri alma.** [SMB ve NFS denemesini](Development.md#smb-ve-nfs-denemesi) yalnız yazma izni olan deneme paylaşımında sentetik dosyalarla yap. Kesintiden sonra aynı yola yeniden bağlanmayı ve kalan kayıtları kontrol et.

Eşlikçi dosyalar ve Apple Photos gibi ürün kararları için [sınırlar ve açık kararlar](Product.md#sınırlar-ve-açık-kararlar) bölümüne bak.
