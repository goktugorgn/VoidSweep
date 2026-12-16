# Karar kaydı

[Dashboard](Dashboard.md)

## 2026-12-16 · İlk sürümde birebir eşleşme

Kullanıcı ilk sürümün birebir fotoğraf kopyalarıyla sınırlı olmasını seçti. Dosya boyutu eşleşmesi, parça parça SHA-256 ve okuma sırasında değişiklik tespiti uygulanıyor. Dosya adı eşleşme ölçütü olarak kullanılmıyor. Görsel benzerlik sırasında Vision feature print ve gerekiyorsa bir Core ML modeli, gerçek örneklerle kıyaslanacak. Neural Engine’in katkısı ancak o ölçümden sonra belirlenebilir.

## 2026-12-16 · macOS’a bağlı ağ klasörleri

Finder veya macOS ile bağlanan SMB ve NFS paylaşımları, standart klasör seçicisi üzerinden tarama kökü olur. Bu uygulama kararı kimlik doğrulama ve mount yönetimini macOS’a bırakır. Paylaşım izinleri, bağlantı kesintisi ve gerçek ağ performansı ayrı deneme gerektirir.

## 2026-12-16 · Yerel arayüz ve inceleme önce

Kullanıcı estetik ve yerleşim kararlarını devretti. SwiftUI’de üç bölmeli pencere seçildi. Sonuç listesinin yerel seçimi, kaldırma işaretlerinden ayrı tutuluyor. Quick Look ve Finder işlemleri macOS üzerinden çalışıyor. İlk kabul edilen dönüm noktası tarama ve inceleme. Dosya taşıma, geri alma ve eşlikçi dosya davranışı açık ürün kararı.

## 2026-12-16 · Geri alınabilir taşıma ve NAS hedefi

Kullanıcı, Mac’te Çöp Sepeti ve NAS’ta aynı paylaşımda saklama ile iki tarafta geri alma istedi. Synology DS223 kullandığını ve DSM Çöp Kutusu zaten açıksa bundan yararlanmak istediğini belirtti. Synology `#recycle` varsayılan hedef, ayrı `.VoidSweep-Quarantine` klasörü seçilebilir. Tercih cihazda saklanır.

NAS Çöp Kutusu için mevcut ve erişilebilir `#recycle` altına açık dosya taşıması seçildi. Böylece uygulama saklanan yolu bilir ve DSM’nin silme isteği için nasıl davranacağını varsaymadan geri alabilir. `#recycle` mevcut değilse ya da yazılamıyorsa sorun dosya bazında gösterilir. Uygulamanın kendi dizini `#recycle/VoidSweep` altında açılır.

Geri alma kaydı dosya bazında ve yereldir. Birden çok toplu işlem ayrı ayrı geri alınabilir. Aynı adlı mevcut özgün hedef korunur. Aynı adlı eşlikçi dosyaları olan fotoğraflar, çiftlerin nasıl taşınacağı ayrıca kararlaştırılana kadar işlem sonucunda kullanıcı incelemesine bırakılır.

## 2026-12-16 · Marka bağımsız ağ çöp klasörü

DS223 üzerindeki SMB testinde iki NAS hedefi de çalıştı. Kullanıcı bu özelliğin herhangi bir NAS markasında kullanılabilmesini istedi. Arayüzde hedef **Paylaşımın Çöp Kutusu** olarak adlandırıldı. Var olan `#recycle` varsayılan hedef olarak kullanılır. Farklı bir mevcut klasör dosya seçiciden gösterilebilir. Özel hedef için aynı bağlı paylaşım doğrulanır ve ayırma seçeneği de kullanılabilir. Önceki NAS hedefi tercihi 0.2.1’de korunur.

Özel hedefin yolu yerel tercih olarak saklanır ve sonraki taramalarda o klasör atlanır. Bu hedefin içinde VoidSweep’in kendi gizli alt klasörü bulunur.

## 2026-12-16 · Medya bilgileri ve otomatik işaretleme

Kullanıcı binlerce sonucu tek tek işaretlemek yerine her grupta en iyi ve en yeni dosyayı korumak istedi. Tarama birebir fotoğraf ve video kopyalarını içerir. Bir birebir grupta çözünürlük ve gömülü çekim zamanı eşit olduğundan otomatik seçim en yeni dosya değiştirilme zamanına dayanır. Eşitlikte mevcut sonuç sırasındaki ilk dosya korunur. Tek adım tüm grupların işaretlerini günceller. Önceki işaretler, yeni bir elle düzenleme veya dosya işlemi yapılana kadar geri alınabilir.

Video ve fotoğraf öznitelikleri, seçilen sonuç için arka planda okunur. Aynı medya türündeki birebir kopyalar başarılı okumanın sonucunu paylaşır. Videolarda yön dönüşümü çözünürlüğe uygulanır. Fotoğrafa eşlik eden video ve videoya eşlik eden fotoğraf taşıma sırasında korunur.

## 2026-12-16 · Görsel benzerlik ve kalite sırası

Kullanıcı aynı fotoğrafın farklı çözünürlük ve biçimdeki sürümlerini gruplamak için %10–%100 kaydırıcı istedi. %100 bayt düzeyindeki SHA-256 eşleşmelerine ayrıldı. %90 varsayılan görsel eşik. Algısal iz ve renk farkına dayalı skor yalnızca fotoğraflar için oluşturulur, tarama oturumunda saklanır ve eşik değişikliklerinde kullanılır. Gruplar en iyi referansa doğrudan eşleşme şartıyla kurulur.

Benzer gruplarda kalite sırası piksel sayısı, tanınan RAW/kayıpsız biçim, bit derinliği ve değiştirilme zamanı olarak seçildi. Bu ölçütler teknik özelliklerden hesaplanır. Birebir gruplarda önceki en son değiştirileni koruma davranışı sürer.

Derlenmiş yerel uygulama artık `dist/VoidSweep.app` altında paketlenir.

## 2026-12-16 · Swift Package Manager ve Obsidian

Boş projede SwiftPM seçildi. Başlangıç makinesinde Swift 6.4.2 ile macOS 27.2 SDK’sı Command Line Tools üzerinden erişilebilir durumdaydı. Swift kaynakları tek yerde kalır. Paket yapısı Xcode’a açılabilir ve yerel paketleme betiği Finder için ad hoc imzalı bir uygulama oluşturur. Dağıtım kimliği ve noter onayı, dağıtım kararı verildiğinde ele alınır.

`obsidian/` insan ve ajan için ortak proje hafızasıdır. Markdown bağlantıları Git web arayüzü, sıradan editörler ve Obsidian ile uyumludur. Ajan giriş noktası kök `AGENTS.md` dosyasıdır. Kişisel Obsidian pencere yerleşimi Git dışında tutulur.
