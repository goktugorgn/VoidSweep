# Doğrulama kaydı

[Dashboard](Dashboard.md) · [Tekrar etme adımları](Development.md)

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

- Yaklaşık 150 GB gerçek arşivde süre, bellek kullanımı, fotoğraf biçimi kapsamı ve eşik kalibrasyonu. 5.000 grup testi hazır grupların işaretlenmesini ölçer.
- Gerçek NFS üzerinde tarama, taşıma ve geri alma. SMB ve NFS bağlantısının işlem sırasında kesilmesi ve aynı yola yeniden bağlanma.
- Dağıtım kararı verilirse hedef Mac’lerde kurulum, dağıtım imzası ve noter onayı.

Yeni sonuç kaydına sürümü veya commit’i, macOS ve araç setini, kullanılan protokolü ve testi arayüzden mi çekirdekten mi yaptığını ekle.
