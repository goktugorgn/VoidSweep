# VoidSweep Dashboard

> **Amaç** · Mac ve SMB/NFS paylaşımlarındaki fotoğraf ve video arşivlerinde birebir kopyaları bulmak, karşılaştırmak ve Finder alışkanlıklarıyla topluca incelemek.

| Başlık | Durum |
| --- | --- |
| Hedef arşiv | Yaklaşık 150 GB. Birden çok klasör, JPEG/HEIC ve çeşitli RAW dosyaları. |
| İnceleme | 0.4.0 · %10–%100 fotoğraf benzerliği, ayrı birebir ve benzer gruplar, kaliteye göre otomatik işaretleme. |
| Hazır paket | `dist/VoidSweep.app` · İmzalı yerel release derlemesi. |
| Temizlik | 0.2.1 · Mac Çöp Sepeti, paylaşımın mevcut çöp klasörü veya isteğe bağlı ayırma klasörü. DS223 üzerindeki SMB taşıma ve geri alma doğrulandı. |
| Teknoloji | Swift 6.4, SwiftUI, AppKit, Quick Look, CryptoKit ve Swift Package Manager. |

## Nereden başlamalı?

- [Durum ve devir notu](Status.md) yapılmış işi, doğrulamaları ve sıradaki adımı gösterir.
- [Ürün kapsamı ve kullanım akışı](Product.md) ilk dönüm noktasını ve açık ürün kararlarını anlatır.
- [Mimari](Architecture.md) kod haritasını, veri akışını ve davranış kurallarını gösterir.
- [Karar kaydı](Decisions.md) tercihlerimizi ve gerekçelerini saklar.
- [Geliştirme ve doğrulama](Development.md) derleme, paketleme, test ve NAS deneme adımlarını içerir.

## Devralırken

Önce [Durum ve devir notu](Status.md) ile [Karar kaydı](Decisions.md) dosyalarını oku. Sonra ilgili kapsam ve mimari sayfasından kodu bul. Çalışma sonunda durum, doğrulamalar ve sıradaki eylem kaydını güncelle. Ürün kararları değiştiğinde ilgili sayfaları birlikte güncelle.
