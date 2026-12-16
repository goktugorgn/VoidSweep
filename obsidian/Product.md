# Ürün kapsamı ve kullanım akışı

[Dashboard](Dashboard.md)

VoidSweep, Mac’te veya bir NAS paylaşımında seçilen klasörlerdeki fotoğraf kopyalarını incelemek için tasarlandı. Tipik kullanımda bir NAS alt klasörü tek başına taranır. Aynı oturuma birkaç kaynak eklendiğinde tarama o kaynakların birleşiminde eşleşme arar.

## İlk çalışan sürüm

1. SMB/NFS paylaşımı gerekiyorsa macOS ile bağla. VoidSweep’te standart klasör seçicisinden yerel veya bağlı klasörleri ekle.
2. **Tara** ile alt klasörleri de içeren bir oturum başlat. Arayüz, keşif ve karşılaştırma aşamalarını gösterir. Okuma sorunları sonuçlardan incelenebilir.
3. Sonuç listesindeki grupları incele. Tek satır seçimi sağ panelde fotoğrafı, dosya yolunu, boyutu ve değiştirme tarihini gösterir. `Space` ya da çift tıklama Quick Look’u açar.
4. `Shift` ile aralık, `⌘` ile ayrı satırlar seç. **Seçileni İşaretle** ile birden çok adayı işaretle. Her grupta en az bir işaretsiz dosya kalır.
5. Gerekirse **İşareti Kaldır** ile inceleme kararını değiştir. **Finder’da Göster** seçili dosyayı Finder’da bulur.

Önizleme seçimi ile işaretler ayrı durumlardır. Kaynak değişikliği ve yeni tarama önceki inceleme oturumunu sıfırlar. Kaynaklar ve işaretler uygulama kapatılınca oturumla birlikte sona erer.

## Açık ürün kararları

- Temizlik için Mac’te sistem Çöp Sepeti, NAS’ta aynı paylaşım içinde ayırma klasörü ve orijinal konuma geri alma önerildi. Uygulamaya dosya taşıma eklenmeden önce bu akışı ve NAS izinlerini doğrula. Ayırma klasörü boşaltılana kadar disk kullanımı devam eder.
- Aynı boyutta fotoğrafları değil, aynı dosya içeriğini eşleştirmek ilk hedef. Yeniden kodlanmış, kırpılmış ve metadata’sı düzenlenmiş fotoğraflar için görsel benzerlik ayrı bir sonraki çalışma.
- Live Photo’nun video bileşeni ve RAW yanında bulunan XMP gibi yan dosyalar, taşıma iş akışı tasarlanırken ele alınacak. Fotoğraf önizleme desteği macOS’un ilgili biçim ve RAW desteğine bağlı.
- Daha sonra değerlendirilecek başlıklar, hatırlanan kaynaklar ve tarama oturumları, korunan kaynak klasör ve Apple Photos arşivi.
