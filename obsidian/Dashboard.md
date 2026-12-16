# VoidSweep Dashboard

> **Amaç** · Mac ve SMB/NFS paylaşımlarındaki fotoğraf arşivlerinde birebir kopyaları bulmak, karşılaştırmak ve Finder alışkanlıklarıyla topluca incelemek.

| Başlık | Durum |
| --- | --- |
| Hedef arşiv | Yaklaşık 150 GB. Birden çok klasör, JPEG/HEIC ve çeşitli RAW dosyaları. |
| İlk dönüm noktası | Seçilen klasörleri ve alt klasörleri tara, birebir grupları göster, önizle ve işaretle. |
| Temizlik | 0.2.0 · Mac Çöp Sepeti, Synology `#recycle` veya isteğe bağlı ayırma klasörü. Taşıma Geçmişi’nden geri alma. |
| Teknoloji | Swift 6.4, SwiftUI, AppKit, Quick Look, CryptoKit ve Swift Package Manager. |

## Nereden başlamalı?

- [Durum ve devir notu](Status.md) yapılmış işi, doğrulamaları ve sıradaki adımı gösterir.
- [Ürün kapsamı ve kullanım akışı](Product.md) ilk dönüm noktasını ve açık ürün kararlarını anlatır.
- [Mimari](Architecture.md) kod haritasını, veri akışını ve davranış kurallarını gösterir.
- [Karar kaydı](Decisions.md) tercihlerimizi ve gerekçelerini saklar.
- [Geliştirme ve doğrulama](Development.md) derleme, paketleme, test ve NAS deneme adımlarını içerir.

## Devralırken

Önce [Durum ve devir notu](Status.md) ile [Karar kaydı](Decisions.md) dosyalarını oku. Sonra ilgili kapsam ve mimari sayfasından kodu bul. Çalışma sonunda durum, doğrulamalar ve sıradaki eylem kaydını güncelle. Ürün kararları değiştiğinde ilgili sayfaları birlikte güncelle.
