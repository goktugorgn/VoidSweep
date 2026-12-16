# VoidSweep Dashboard

Mac’te ve bağlı ağ paylaşımlarında birebir kopyalar ile benzer fotoğraf, GIF ve videoları bul, incele ve geri alınabilir biçimde taşı.

| Başlık | Güncel durum |
| --- | --- |
| Sürüm | **0.4.0**, build **6**. Yerel, ad hoc imzalı release paketi `dist/VoidSweep.app`. |
| İnceleme | %10–%100 medya benzerliği, kalıcı yerel indeks ve son klasörleri geri getirme. Benzer GIF ve videolar elle incelenir. |
| Temizlik | Mac Çöp Sepeti, mevcut NAS çöp klasörü veya aynı paylaşımda ayırma klasörü. Özgün konuma geri alma. |
| Son doğrulama | `524bae2` için yerelde 46 test, [GitHub Actions testleri ve release denetimi](https://github.com/goktugorgn/VoidSweep/actions/runs/49909069286) ve [CodeQL](https://github.com/goktugorgn/VoidSweep/actions/runs/49909068371) geçti. [Ölçümler](Validation.md) |
| Açık doğrulamalar | Yeni indeks ile gerçek NAS üzerinde tekrar tarama, GIF/video kalibrasyonu, NFS ve bağlantı kesintisi. |

## Proje hafızası

| Sayfa | İçerik |
| --- | --- |
| [Proje hafızası](MemoryBank.md) | Özellikten koda ve teste geçiş, tarama adımları ve sorun giderme |
| [Durum ve devir](Status.md) | Güncel sürüm, doğrulama özeti ve öncelikli işler |
| [Ürün kapsamı](Product.md) | Kullanım, eşleşme ve kalite kuralları, taşıma ve geri alma |
| [Mimari](Architecture.md) | Kod haritası, tarama, gruplama ve disk üzerindeki durum |
| [Karar kaydı](Decisions.md) | Kullanıcı tercihleri, teknik kararlar ve önceki sürüm bağlamı |
| [Geliştirme](Development.md) | Derleme, paketleme, test ve tekrar üretme adımları |
| [Doğrulama](Validation.md) | Sürüme ve ortama göre gerçek test sonuçları |

Projeyi devralırken kök [AGENTS.md](../AGENTS.md), [Durum](Status.md) ve güncel Git geçmişiyle başla. Ürünü açmak için [README](../README.md) veya [geliştirme adımlarını](Development.md) kullan.
