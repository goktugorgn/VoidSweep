# VoidSweep Dashboard

Mac’te ve bağlı ağ paylaşımlarında birebir fotoğraf ve video kopyalarını ve benzer fotoğrafları bul, incele ve geri alınabilir biçimde taşı.

| Başlık | Güncel durum |
| --- | --- |
| Sürüm | **0.4.0**, build **6**. Yerel, ad hoc imzalı release paketi `dist/VoidSweep.app`. |
| İnceleme | %10–%100 fotoğraf benzerliği, birebir ve benzer gruplar, teknik önizleme ve kaliteye göre otomatik işaretleme. |
| Temizlik | Mac Çöp Sepeti, mevcut NAS çöp klasörü veya aynı paylaşımda ayırma klasörü. Özgün konuma geri alma. |
| Son doğrulama | Temiz derlemede 37 test geçti. [GitHub Actions](https://github.com/goktugorgn/VoidSweep/actions/runs/49896139403) test, kapsam ve release paket denetimlerini geçti. Synology DS223 üzerinde 20 medya dosyasıyla iki gerçek SMB taraması hatasız tamamlandı. |
| Açık doğrulamalar | Yaklaşık 150 GB arşivde performans, gerçek NFS ve bağlantı kesintisi. |

## Proje hafızası

| Sayfa | İçerik |
| --- | --- |
| [Durum ve devir](Status.md) | Güncel sürüm, doğrulama özeti ve öncelikli işler |
| [Ürün kapsamı](Product.md) | Kullanım, eşleşme ve kalite kuralları, taşıma ve geri alma |
| [Mimari](Architecture.md) | Kod haritası, tarama, gruplama ve disk üzerindeki durum |
| [Karar kaydı](Decisions.md) | Kullanıcı tercihleri, teknik kararlar ve önceki sürüm bağlamı |
| [Geliştirme](Development.md) | Derleme, paketleme, test ve tekrar üretme adımları |
| [Doğrulama](Validation.md) | Sürüme ve ortama göre gerçek test sonuçları |

Projeyi devralırken kök [AGENTS.md](../AGENTS.md), [Durum](Status.md) ve güncel Git geçmişiyle başla. Ürünü açmak için [README](../README.md) veya [geliştirme adımlarını](Development.md) kullan.
