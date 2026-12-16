# Durum ve devir notu

[Dashboard](Dashboard.md) · Son güncelleme 2026-12-16

## Son tamamlanan çalışma

- VoidSweep 0.3.1, kullanıcı tarafından verilen `VoidSweep.png` görselini Finder ve Dock uygulama simgesi olarak içeriyor.
- VoidSweep 0.3.0, birebir fotoğraf ve video kopyalarını tarıyor. Önizlemede çözünürlük, biçim, dosya boyutu, tarih ve eldeki çekim bilgileri var. Videoda süre, kare hızı ve kodek de gösterilir.
- **Otomatik İşaretle**, her birebir grupta en son değiştirilen dosyayı koruyup diğerlerini işaretler. Tarih de eşitse listedeki ilk dosya korunur. Önceki işaretler geri alınabilir ve **Bu Kopyayı Koru** ile grup kararı değiştirilebilir.
- Ağ hedefi aynı paylaşımın mevcut çöp klasörü veya ayrı ayırma klasörü olabilir. Mac dosyaları Çöp Sepeti’ne gider. **Taşıma Geçmişi** özgün konuma geri alma sunar.
- Yerel, ad hoc imzalı uygulama `.build/VoidSweep.app` konumunda. Kök `AGENTS.md` ve Obsidian dashboard’u devir için başlangıç noktaları.

## Doğrulama

| Kontrol | Sonuç |
| --- | --- |
| 0.3.1 · uygulama simgesi | `Info.plist` simge kaydı, paket içindeki `VoidSweep.icns` dosyası ve uygulama imzası doğrulandı. |
| Paket ve araçlar | macOS 27.2.1, Swift 6.4.2, SDK 27.2 ve Command Line Tools ile derlendi. `Info.plist` ve ad hoc imza doğrulandı. |
| Çekirdek testleri | 13 Swift Testing testi sıralı çalıştırmada geçti. 5.000 grupta otomatik işaretleme, eşit tarih, elle koruma, EXIF ve tek başına video taşıma ile eşlikçisi olan videonun korunması kapsandı. |
| 0.3.0 · medya ve inceleme modeli | Sentetik PNG ve yönü 90° döndürülmüş MOV ile doğru çözünürlük ve video bilgileri okundu. Klasör taraması, otomatik işaretleme, işaretleri geri alma ve korunacak dosyayı değiştirme uygulamanın inceleme modeli üzerinden doğrulandı. |
| 0.3.0 · masaüstü arayüzü | İzole uygulama penceresinde PNG için 320 × 220, yönü çevrilmiş MOV için 220 × 320, süre, kare hızı ve kodek görüntülendi. Bir tıklamayla her iki eski kopyanın işaretlendiği, işaretlerin geri alındığı ve tek grubun korunan kopyasının değiştirildiği doğrulandı. |
| Mac Çöp Sepeti | 0.2.0’da test PNG’si gerçek Mac Çöp Sepeti’ne taşındı. Uygulama yeniden açıldıktan sonra dosya içeriği korunarak geri alındı. |
| Synology DS223 · Media · gerçek SMB | 0.2.0’da arayüz üzerinden `#recycle` ve ayırma klasörüne taşıma ve geri alma doğrulandı. 0.2.1’de varsayılan, ayırma ve özel çöp klasörü güncellenen çekirdekle aynı gerçek paylaşımda tekrar doğrulandı. |
| NFS ve büyük gerçek arşiv | NFS, bağlantı kesintisi ve 150 GB performansı ölçümü bekliyor. 5.000 grup testi tarama süresini ölçmez. |

## Sıradaki iş

1. [Geliştirme sayfasına](Development.md) göre yaklaşık 150 GB arşivden ölçüm al. Klasör keşfini ve aynı boyut adaylarının karşılaştırmasını ayrı kaydet.
2. Kullanıcı bir NFS test kökü gösterdiğinde taşıma, geri alma ve bağlantı kesintisini dene.

## Devir kısa yolu

`AGENTS.md` ve [Dashboard](Dashboard.md) ile başla, güncel Git farklarını ve son kaydı kontrol et, sonra bu sayfanın **Sıradaki iş** bölümünden mevcut kullanıcı talebiyle uyumlu adıma geç. Ağ testlerinde kullanıcının seçtiği test kökünü kullan.
