# Durum ve devir notu

[Dashboard](Dashboard.md) · Son güncelleme 2026-12-16

## Son tamamlanan çalışma

- VoidSweep 0.2.1, birebir kopyaları tarıyor, Quick Look ile önizliyor ve işaretlenen dosyaları geri alınabilir şekilde taşıyor.
- Ağ hedefi marka bağımsız. **Paylaşımın Çöp Kutusu** varsayılan olarak `#recycle` kullanır. Aynı paylaşımda farklı bir mevcut çöp klasörü seçilebilir. Ayrı ayırma klasörü de seçenek olarak sunulur.
- **Taşıma Geçmişi**, tamamlanan ve sonucu belirsiz dosya hareketlerinin kaydını saklar. Sonradan dolan özgün konumların üzerine yazılmaz. Sorunlu dosyalar ayrı ayrı gösterilir.
- Yerel .app paketi ad hoc imzalı olarak `.build/VoidSweep.app` konumunda üretildi. Kök `AGENTS.md` ve Obsidian dashboard’u devir için başlangıç noktaları.

## Doğrulama

| Kontrol | Sonuç |
| --- | --- |
| Paket ve araçlar | macOS 27.2.1, Swift 6.4.2, SDK 27.2 ve Command Line Tools ile derlendi. `Info.plist` ve ad hoc imza doğrulandı. |
| Çekirdek testleri | On otomatik test geçti. Özel ağ çöp klasörü, farklı paylaşımın reddedilmesi ve özel klasörün tarama dışında tutulması kapsandı. |
| Yerel arayüz | 0.2.0’da bir test PNG’si gerçek Mac Çöp Sepeti’ne taşındı, uygulama yeniden açıldı ve Taşıma Geçmişi’nden geri alındı. Dosya içeriği değişmedi. |
| Synology DS223 · Media · gerçek SMB | İki sentetik PNG çifti kullanıldı. `#recycle` görünmezken arayüz sorun verdi ve kaynak dosya yerinde kaldı. Paylaşımda Çöp Kutusu açıldıktan sonra `#recycle` ve ayırma klasörüne taşıma ve geri alma arayüzden doğrulandı. Dosyaların hedefleri, özgün yolları ve içeriği ayrıca dosya sistemi üzerinden kontrol edildi. |
| 0.2.1 · gerçek SMB | Varsayılan `#recycle`, ayırma klasörü ve farklı adlı mevcut çöp klasörü, güncel taşıma çekirdeğiyle aynı DS223 paylaşımında doğrulandı. Her hedefte korunan kopya, hedef yolu, özgün konuma geri dönüş, bayt eşitliği ve geri alma kaydının kapanması kontrol edildi. |
| 0.2.1 · özel hedef seçici | Otomasyon, yeniden açılan uygulamada kaynak seçiciden dönüşte zaman aşımına uğradı. Özel hedefin taşıma ve geri alması gerçek paylaşımda çekirdek üzerinden doğrulandı. |
| NFS ve 150 GB | NFS davranışı, bağlantı kesintisi ve büyük arşiv performansı ölçümü bekliyor. |

## Sıradaki iş

1. Yaklaşık 150 GB arşivden ölçüm al. Önce klasör keşfini, ardından aynı boyut adaylarının karşılaştırma süresini kaydet.
2. NFS için test kökü kullanılabilir olduğunda aynı taşıma, geri alma ve bağlantı kesintisi denemelerini yap.
3. Kullanıcı ihtiyaç duyarsa Live Photo ve RAW eşlikçilerinin birlikte taşınmasını tasarla. Mevcut sürüm aynı adlı eşlikçili öğeleri ayrı inceleme için gösterir.

## Devir kısa yolu

`AGENTS.md` ve [Dashboard](Dashboard.md) ile başla, güncel Git farklarını ve son kaydı kontrol et, sonra bu sayfanın **Sıradaki iş** bölümünden mevcut kullanıcı talebiyle uyumlu adıma geç. Ağ testlerinde kullanıcının seçtiği test kökünü kullan.
