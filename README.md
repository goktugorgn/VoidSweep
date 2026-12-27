<p align="center">
  <img src="VoidSweep.png" alt="VoidSweep uygulama simgesi" width="124" height="124">
</p>

<h1 align="center">VoidSweep</h1>

<p align="center">Mac ve NAS arşivleri için fotoğraf ve video kopyası bulucu.</p>

<p align="center">
  <a href="https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain"><img src="https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml/badge.svg?branch=main" alt="main dalında VoidSweep testleri"></a>
  <a href="#derle-ve-çalıştır"><img src=".github/badges/macos.svg" alt="macOS 27 ve üzeri"></a>
  <a href="Package.swift"><img src=".github/badges/swift.svg" alt="Swift 6.4"></a>
  <a href="obsidian/Status.md"><img src=".github/badges/release.svg" alt="Sürüm 0.4.0"></a>
  <a href="LICENSE"><img src=".github/badges/license.svg" alt="Lisans MIT"></a>
  <a href="#lisans-ve-geliştirici"><img src=".github/badges/developer.svg" alt="Geliştirici Göktuğ Örgün"></a>
</p>

<p align="center">
  <a href="#nas-ve-geri-alma">NAS ve geri alma</a> ·
  <a href="#derle-ve-çalıştır">Derle ve çalıştır</a> ·
  <a href="obsidian/Dashboard.md">Proje notları</a>
</p>

---

Bir fotoğrafın orijinali Mac’te, mesajlaşma için küçültülmüş sürümü ve birkaç birebir kopyası NAS’ta kalmış olabilir. VoidSweep, seçtiğin klasörleri alt klasörleriyle birlikte tarar ve bu dosyaları aynı incelemede önüne getirir. Önizlemede çözünürlük, biçim ve çekim bilgilerine bakabilir, hangi kopyanın kalacağını seçebilir, kalanları tek işlemde taşıyabilirsin. Tarama ve karşılaştırma Mac üzerinde çalışır.

## Eşleşmeler nasıl bulunuyor?

| Sonuç | Ne karşılaştırılır? | Otomatik işaretleme neyi korur? |
| --- | --- | --- |
| **Birebir kopya** | Fotoğraf ve videoda dosya boyutu ve SHA-256 özeti. Dosyaların adları farklı olabilir. | Değiştirilme tarihi en yeni olan kopyayı. |
| **Benzer fotoğraf** | Sabit WebP dahil fotoğrafların yapısı ve renkleri. Aynı karenin farklı çözünürlük ve biçimdeki sürümleri de eşleşebilir. | Önce piksel sayısı en yüksek kopyayı. Eşitlikte tanınan RAW veya kayıpsız biçim, bit derinliği ve değiştirilme tarihi değerlendirilir. |
| **Benzer hareketli medya** | Süre ve beş örnek kare. Hareketli WebP, GIF ve MP4 birbiriyle eşleşebilir. Ses ve diğer kareler farklı olabilir. | En çok pikseli olan kopyayı önceliklendirir ve diğerlerini işaretler. |

**Medya Benzerliği** kaydırıcısı `%10–%100` aralığında çalışır ve `%90` ile açılır. **Hazır eşikler** menüsünden tüm medya için %88 veya %86 seçerek daha fazla adayı inceleyebilirsin. [Ölçüm ve sınırlar](obsidian/Validation.md) bölümünde farkları görebilirsin. Sürüklerken yüzdeyi görebilirsin. Yeni eşik kaydırıcıyı bıraktığında uygulanır. `%100` yalnızca birebir grupları gösterir. Eşiği düşürdükçe birbirine daha az benzeyen fotoğraflar da sonuçlara girebilir. İlk görsel karşılaştırmadan sonra eşik değişince gruplar bellekteki izlerden yeniden kurulur ve önceki işaretler temizlenir.

### Kesintiden sonra devam

Her taramada klasörler tekrar listelenir. NFS dahil tüm kaynaklarda Synology’nin `@eaDir` klasörleri ve altındaki önizlemeler atlanır. VoidSweep tamamlanan SHA-256 özetlerini ve görsel izleri Mac’te saklar. Aynı dosya değişmediyse ilgili analizi yeniden kullanır. Uygulamayı yeniden açınca **Klasörleri Geri Getir** ile son kaynakları ve eşiği yükle. Ağ paylaşımını yeniden bağladıktan ve klasörleri kontrol ettikten sonra **Tara** ile devam et. Seçimler ve taşıma işaretleri geri yüklenmez. **Klasörleri Unut** son kaynak listesini ve eşiği siler, yerel indeksi korur.

## İnceleme ve toplu seçim

1. **Klasör Ekle** ile bir veya birden çok kaynak seç, ardından **Tara**. Ayrı klasörlerdeki kopyalar aynı grupta buluşabilir.
2. Bir satırı seçerek teknik bilgileri aç. Gömülü veriler varsa fotoğrafta çekim tarihi ve kamera, videoda süre, kare hızı ve kodek de görünür. <kbd>Space</kbd> Quick Look’u açar. <kbd>Shift</kbd> aralık seçer, <kbd>⌘</kbd> tek tek satır ekler.
3. **Otomatik İşaretle** her grupta en az bir kopyayı korur. **Bu Kopyayı Koru** dosyayı kilitler. Kilitler eşik değişiminde ve aynı klasörleri yeniden tararken kalır. **Tüm İşaretleri Temizle** kaldırma işaretlerini sıfırlar. Kilidi önizlemeden açabilirsin. Hareketli içeriklerde taşıma öncesinde sesi ve ara sahneleri Quick Look ile kontrol et. Bir grubun kararını **Bu Kopyayı Koru** ile değiştirebilirsin. Dosya taşıma ancak **İşaretlileri Taşı** penceresinde **Taşı** dediğinde başlar.
4. **Kalıcı Olarak Sil…** ile yalnızca işaretli dosyaları doğrudan silebilirsin. Listede isimleri, klasörleri, toplam boyutu ve eşleşme türlerini kontrol et. Benzer gruptan en az bir dosya varsa **SİL** yazman gerekir. Onaydan sonra Mac ve NAS çöp kutuları atlanır. **Bu işlem geri alınamaz.** Benzer gruplarda farklı kareler ve sesler bulunabileceğinden silmeden önce korunacak dosyaları kontrol et.

Her işlem başlarken işaretler temizlenir. Hata veren dosyaları aynı taramada otomatik işaretleme atlar. Sorunu giderip elle işaretleyebilir veya yeniden tarayabilirsin. Çöp kutusuna taşıma yer açmaz. Kalıcı silmede gösterilen tahmin, başarıyla silinen dosyaların boyutları toplamıdır.

## NAS ve geri alma

SMB veya NFS paylaşımını önce macOS’a bağla. Ardından Finder’da gördüğün klasörü VoidSweep’te kaynak olarak seç. Mac ve ağ klasörlerini aynı taramaya ekleyebilirsin.

| Dosyanın konumu | İşaretlenen kopyalar nereye gider? |
| --- | --- |
| **Mac** | macOS Çöp Sepeti’ne. |
| **NAS · Paylaşımın Çöp Kutusu** | Aynı paylaşımdaki mevcut, yazılabilir `#recycle` klasörüne veya **Klasör Seç** ile gösterdiğin mevcut çöp dizinine. |
| **NAS · Ayırma klasörü** | Aynı paylaşımda VoidSweep’in oluşturduğu `.VoidSweep-Quarantine` klasörüne. |

**Taşıma Geçmişi → Geri Al**, uygulamayı kapatıp açtıktan sonra da dosyayı özgün yoluna döndürebilir. O yolda başka bir dosya varsa mevcut dosya korunur ve işlem kaydı yeniden denemek için kalır. Ağda geri alma için paylaşımın aynı yola bağlı olması ve taşınan dosyanın hâlâ hedefte bulunması gerekir.

Taşıma ve geri alma gerçek bir SMB paylaşımında denendi. NFS, bağlantı kesintisi ve arşiv ölçümleri için güncel durum [doğrulama kaydında](obsidian/Validation.md).

## Derle ve çalıştır

Swift 6.4 ve macOS 27 SDK’sı gerekir. SwiftPM paketi Command Line Tools ile derlenebilir. Xcode kullanıyorsan `Package.swift` dosyasını açabilirsin.

Uygulamayı depo kökünden derleyip açabilirsin.

```sh
./scripts/build-app.sh -c release
open dist/VoidSweep.app
```

Betik, yerelde çalıştırmak için ad hoc imzalı `dist/VoidSweep.app` paketi üretir. Çekirdek ve uygulama modeli testleri SwiftPM üzerinden çalışır. [GitHub Actions](.github/workflows/tests.yml) test kapsamını raporlar ve release paketini denetler.

```sh
swift test --disable-xctest --no-parallel
```

## Proje notları

`obsidian/` klasörünü Obsidian kasası olarak açabilir veya notları GitHub’dan okuyabilirsin. [Dashboard](obsidian/Dashboard.md) ile başla.

- [Proje hafızası](obsidian/MemoryBank.md) her özelliği ilgili kaynak dosyalarına ve testlerine bağlar.
- [Durum](obsidian/Status.md) açık işleri, [Doğrulama](obsidian/Validation.md) test sonuçlarını ve ölçüm koşullarını gösterir.
- [Mimari](obsidian/Architecture.md) tarama ve geri alma akışını, [Geliştirme](obsidian/Development.md) test ve paketleme adımlarını anlatır. Katkı öncesinde [AGENTS.md](AGENTS.md) dosyasını oku.

## Lisans ve geliştirici

VoidSweep, **Göktuğ Örgün** tarafından geliştiriliyor ve [MIT Lisansı](LICENSE) ile sunuluyor.
