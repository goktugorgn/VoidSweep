# Geliştirme ve doğrulama

[Dashboard](Dashboard.md)

## Normal çalışma

```sh
swift --version
xcrun --sdk macosx --show-sdk-version
swift build
swift test --disable-xctest --no-parallel
./scripts/build-app.sh -c release
open dist/VoidSweep.app
```

Doğrulanan ortam macOS 27.2.1, Apple Swift 6.4.2 ve macOS 27.2 SDK. Uygulamanın minimum macOS hedefi 27.0. Command Line Tools yeterli. Xcode ile çalışırken `Package.swift` dosyasını aç. Etkin geliştirici yolunu `xcode-select -p` ile kontrol et.

Finder’dan açılacak uygulama `dist/VoidSweep.app` altında oluşur. Ad hoc imza yerel çalıştırma içindir. `.build/`, `dist/`, kullanıcıya ait Obsidian ayarları, test fotoğrafları ve yerel geri alma kayıtları Git’e eklenmez.

Simge değiştirilirken kökteki `VoidSweep.png` ile birlikte `scripts/VoidSweep.icns` güncellenir. macOS’un `iconutil` aracı 16, 32, 128, 256 ve 512 noktalık standart ve 2× PNG’lerden oluşan bir `.iconset` dizinini `.icns` dosyasına dönüştürür. Paketleme betiği hazır simgeyi uygulamaya ekler.

## GitHub Actions

[Tests](../.github/workflows/tests.yml) push, pull request ve elle tetiklemede `xcode-27` üzerinde sıralı Swift Testing, kapsam özeti ve release paket kontrolü çalıştırır. [main dalındaki koşular](https://github.com/goktugorgn/VoidSweep/actions/workflows/tests.yml?query=branch%3Amain) içinden `git rev-parse HEAD` ile aynı commit’i aç. **VoidSweep tests** içinde hem kapsam adımının hem release kontrolünün geçtiğini doğrula. CodeQL ayrı bir iş akışıdır. Aynı dala yeni bir push önceki test koşusunu iptal edebilir. [Doğrulama](Validation.md) kaydına test edilen commit’i ve koşunun kalıcı bağlantısını ekle.

Yerelde aynı kapsam raporunu şu komutlarla üret.

```sh
swift test --disable-xctest --no-parallel --enable-code-coverage --xunit-output .build/tests.xml
python3 scripts/test-summary.py .build/tests.xml "$(swift test --show-codecov-path)"
```

## Paket kontrolü

Sürüm ve derleme numarası `scripts/Info.plist` içinden gelir. Sürüm değiştiğinde `Dashboard.md`, `Status.md` ve `Validation.md` içindeki güncel kayıtları paketle eşleştir.

```sh
plutil -lint dist/VoidSweep.app/Contents/Info.plist
codesign --verify --strict dist/VoidSweep.app
cmp scripts/VoidSweep.icns dist/VoidSweep.app/Contents/Resources/VoidSweep.icns
cmp LICENSE dist/VoidSweep.app/Contents/Resources/LICENSE
/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
  -c 'Print :CFBundleVersion' -c 'Print :LSMinimumSystemVersion' \
  dist/VoidSweep.app/Contents/Info.plist
file dist/VoidSweep.app/Contents/MacOS/VoidSweep
```

## Yönetilen çalışma alanı

Ev dizinindeki derleyici önbellekleri yazmaya kapalıysa önbelleği depo içine yönlendir. İç süreç sandbox’ı bu ortamda kullanılamıyorsa bu bağımlılıksız paket için `--disable-sandbox` parametresi eklenebilir.

```sh
mkdir -p .build/clang-cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"

swift test --scratch-path .build/cleanup-tests --disable-xctest --no-parallel \
  --disable-sandbox --cache-path .build/swiftpm-cache \
  --config-path .build/swiftpm-config --security-path .build/swiftpm-security \
  -Xswiftc -load-plugin-library \
  -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"

./scripts/build-app.sh -c release -debug-info-format none --disable-sandbox \
  --cache-path .build/swiftpm-cache \
  --config-path .build/swiftpm-config --security-path .build/swiftpm-security
```

Depo taşındıktan sonra `SwiftShims` veya eski modül önbelleği yolu hatası alınırsa tek başına yeni bir `--scratch-path` yeterli olmayabilir. Aşağıdaki komutlar hem derleme hem önbellek için yeni dizin oluşturur ve kapsam özetini aynı derlemeden okur.

```sh
mkdir -p .build
run_dir="$(mktemp -d "$PWD/.build/verification.XXXXXX")"
export CLANG_MODULE_CACHE_PATH="$run_dir/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
opts=(--disable-sandbox --cache-path "$run_dir/cache" --config-path "$run_dir/config" --security-path "$run_dir/security")
swift test --scratch-path "$run_dir/tests" --disable-xctest --no-parallel "${opts[@]}" \
  -Xswiftc -load-plugin-library \
  -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib" \
  --enable-code-coverage --xunit-output "$run_dir/tests.xml"
python3 scripts/test-summary.py "$run_dir/tests.xml" \
  "$(swift test --scratch-path "$run_dir/tests" "${opts[@]}" --show-codecov-path)"
./scripts/build-app.sh -c release -debug-info-format none --scratch-path "$run_dir/release" "${opts[@]}"
```

Bu Mac’te `--no-parallel` test çalıştırıcısının takılmasını önledi. Makro yükleme parametresi Command Line Tools’un `TestingMacros` kütüphanesini açıkça gösterir. Yönetilen ortamda release sembol üretimi `dsymutil` hatası verirse `-debug-info-format none` yerel release paketini üretmeye yeter.

## Yerel arayüz denemesi

- Yalnızca geçici kopyalar kullan. Küçük kopyayı kilitle, otomatik işaretle ve tüm işaretleri temizle. Kilidin eşik değişiminde ve yeniden taramada kaldığını denetle. Sürüklerken taşıma ve silme kapalı olmalı.
- Birebir ve benzer dosyaları birlikte seç. Silme listesindeki yolları, sayıları ve boyutu kontrol et. Boş ve hatalı metinle onay kapalı kalmalı. SİL yaz, ardından Vazgeç ile çık. İkinci açılışta metin boş olmalı.

- Geçici bir kökte gerçek bir PNG/JPEG, onun yeniden adlandırılmış kopyaları ve farklı boyutta bir fotoğraf kullan. Kopyalardan birini alt klasöre koy.
- Seçiciden kökü ekle, eşiği %100’e getir ve tara. Yalnızca beklenen dosyaların aynı grupta belirdiğini gör. Sağ paneli ve `Space` ile Quick Look’u dene.
- İşaret varken **Hazır eşikler** menüsünden %88 ve %86 seçeneklerini sırayla dene. Kaydırıcı, sonuçlar ve kaydedilen eşik uyumlu olmalı. Değer değişince işaretler temizlenmeli.
- Aynı içerikli iki fotoğraf ve iki video oluştur. Her çiftte bir dosyanın değiştirilme zamanını ileri al. Öznitelikleri ve **Otomatik İşaretle** ile eski kopyaların işaretlendiğini kontrol et. Otomatik işaretlemeyi geri al ve **Bu Kopyayı Koru** ile bir grubun seçimini değiştir.
- En az üç kopyalı bir grupta tek tıklama, `Shift` ile aralık, `⌘` ile ayrı seçim ve işaretlemeyi dene. Tam grubu seçip işaretlediğinde bir dosyanın işaretsiz kalmasını kontrol et.
- Klasör çıkarıldığında ve yeniden tarama başladığında önceki seçimlerin temizlendiğini doğrula. Sorunlu kaynak testinde diğer kaynakların sonuçlarını ve sorun ayrıntılarını kontrol et.

## Görsel benzerlik denemesi

- Bir büyük PNG, birebir kopyası, daha küçük JPEG dışa aktarımı ve farklı içerikte bir fotoğrafla küçük bir test klasörü hazırla.
- %100’de yalnız birebir PNG çiftini gör. Kaydırıcıyı %90’a getir ve JPEG’in üç dosyalı benzer gruba katıldığını kontrol et. %100’e dönüp %10’a kadar in. Hazır görsel izlerle yeni klasör taraması başlamadan grup geri gelmeli. Geniş eşiğin ilgisiz görselleri de eşleştirebileceğini hesaba kat.
- Daha küçük JPEG’e daha yeni bir dosya zamanı ver. **Otomatik İşaretle** ile benzer grupta büyük PNG’nin korunduğunu doğrula. Eşik değişince önceki işaretler temizlenmeli.

## Kalıcı indeks ve hareketli medya

- `Tests/VoidSweepCoreTests/Fixtures/Grays.mp4` bir saniyelik, 240 × 160 boyutlu sentetik H.264 test videosudur. Beş gri seviye 200’er ms sürer. `MotionTests.swift` aynı akışı 120 × 80 GIF olarak üretir. Yönetilen ortamda H.264 çözme engellenirse testleri macOS medya çözücülerine erişebilen bir ortamda çalıştır.
- Aynı kaynakları iki kez tara ve ikinci sonuçta kullanılan özet ve iz sayılarını kontrol et. **Klasörleri Geri Getir** önceki yolları ve eşiği getirir. **Tara** öncesi erişim başlamamalı. **Klasörleri Unut** tercih kaydını kaldırmalı.
- İki eşit MP4 ve görsel olarak eşleşen hareketli GIF ile %100 ve %90 gruplarını karşılaştır. **Otomatik İşaretle** benzer hareketli medya grubunda yüksek çözünürlüklü bir MP4 kopyasını koruyup diğer MP4 ve GIF’i işaretlemeli. Geri alındığında önceki işaretler dönmeli.
- `Grays.webp` 120 × 80 boyutlu, 200’er ms süren beş kayıpsız gri kareden oluşur. `Still.webp` yalnızca ilk gri tonu içerir. İki örnek de sentetiktir ve test paketine dahildir.
- İzin veya örneklemenin anlamı değiştiğinde yalnız etkilenen biçimlerin indeks anahtarını değiştir. `PhotoSimilarityIndex.swift` WebP için `visual-webp-v2`, diğer biçimler için `visual-v1` kullanır.

## Taşıma ve geri alma denemesi

- Kendi oluşturduğun bir yerel kopyayı işaretleyip **İşaretlileri Taşı** ile Mac Çöp Sepeti’ne gönder. Özgün klasörü kontrol et, uygulamayı yeniden aç ve **Taşıma Geçmişi** üzerinden geri al. Dosya içeriğinin aynı kaldığını doğrula.
- Geri alma başarısızlık denemesi için özgün konuma farklı içerikte bir test dosyası koy. Geri alma bu dosyayı korumalı. Deneme dosyasını başka bir yere taşıdıktan sonra kaydı yeniden dene.

## SMB ve NFS denemesi

- Mac’e bağlı, değiştirmeye yetkin olduğun bir deneme paylaşımında küçük bir klasör seç. Beklenen kopyaları yereldeki sonuçla karşılaştır.
- Salt okunur taramada PNG ve JPEG örnekleriyle %100’den %90’a geç. Görsel iz hazırlığında değişmiş dosya uyarısı oluşmadığını ve fotoğraf çözünürlüğünün okunabildiğini kontrol et. Ölçümde keşfedilen medya boyutunu, aynı boyuttaki SHA-256 adaylarının bayt toplamını ve ilk görsel hazırlık süresini ayrı tut.
- Yazılabilir `#recycle` bulunan bir SMB test paylaşımı kullan. Bir kopyayı **Paylaşımın Çöp Kutusu** ile taşı ve özgün konumuna geri al. Ayırma klasörüyle ve **Klasör Seç** ile gösterilen farklı bir mevcut klasörle tekrar et. Her üçünde de hedef yolunu, korunan kopyayı ve geri gelen dosyanın içeriğini denetle.
- Çöp kutusu kapalı veya erişimi kısıtlı bir test paylaşımında çöp seçeneğinin bir dosya sorunu ürettiğini ve kaynağın yerinde kaldığını kontrol et. Aynı paylaşımda yazılabilir bir kökte ayırma seçeneğini dene.
- Yalnız ağ kökünü, ardından yerel ve ağ köklerini birlikte tara. Okuma izni eksik bir alt klasörde sorun kaydını kontrol et. Aynı paylaşımda taramayı iptal etmeyi dene.
- NFS için önce ayırma ve geri alma denemesini yap. Paylaşım görünür ve yazılabilir bir çöp dizini sunuyorsa o hedefi de dene.
- Bağlantı kesilmesini yalnız test dosyalarıyla dene. Sorunları ve Taşıma Geçmişi’ndeki kalan kayıtları gözle. Aynı paylaşımı aynı bağlama yoluna yeniden bağla ve uygun kayıtları yeniden dene. Ağ I/O’su beklemedeyken iptalin gecikebileceğini hesaba kat. Sonucu protokol ve uygulama sürümüyle [Doğrulama](Validation.md) sayfasına ekle.

## Büyük arşiv ölçümü

1. Kullanıcının seçtiği kapsamda salt okunur çalış. Kısa denemede en fazla 1.000 medya dosyasını aynı seçim sırasıyla iki kez kullan. Önceki örnek 820 diğer görsel, 30 GIF ve 150 MP4 içeriyordu. Tam paylaşımı listeleme süresini örneklem süresine katma. Dosya taşıma veya silme işlemi yapma.
2. Commit, macOS, protokol, bağlantı türü, örnek sayıları ve ölçümün uygulamada mı çekirdekte mi yapıldığını kaydet. İlk geçiş için çekirdek deneyinde ayrı, boş bir yerel indeks kullan. Uygulamada mevcut indeks kullanılıyorsa durumunu belirt. Kullanıcının indeksini ve geri alma geçmişini koru.
3. %100’de keşif ve SHA-256 karşılaştırmasını ayrı ölç. Toplam medya boyutunu, eş boyutlu adayların sayısını ve boyutunu ayrı raporla. %90’a inince ilk görsel hazırlık süresini ve gruplama süresini ayır. Aynı oturumda eşiği tekrar değiştirmek yalnızca hazır izlerle gruplamayı ölçer.
4. İkinci geçişte süreci yeniden başlat, aynı indeksi aç ve aynı kaynakları tekrar tara. İki geçişte de tepe bellek, süre, atlanan dosya, sorun, grup ve dosya sayılarını kaydet. Çekirdek ölçümünde yeniden kullanılan özet ve iz sayılarını ekle. İşletim sistemi önbelleğinin durumunu belirt.
5. Değişmeyen örneklemde aynı eşiklerde grup üyeliklerini karşılaştır. Fark varsa dosya kimliğini ve çözme hatalarını incele. GIF, WebP ve MP4 çiftlerini elle değerlendir. [Doğrulama](Validation.md) sayfasında toplu sonuçları paylaş, kişisel yolları ve dosya adlarını yayımlama.

## Tekrar taramasında süre karşılaştırması

- İlk dosya bulunana kadar geçen süreyi keşfin parçası olarak kaydet. Grup ve dosya sayılarının yanı sıra %100 ve %90 grup üyelikleri ile skorları denetle. Örneğin değişmediğini sıralanmış yollar ve boyutlar üzerinden yerelde doğrula.
- Her sürüm için boş indeksle başlatılan tarama ile aynı indeksi yeniden açan ikinci süreci ayrı göster. İşletim sisteminin dizin önbelleği SQLite indeksinden bağımsızdır.
- İndeks okuma maliyetini ayırmak için aynı dolu indeksle önce bir hazırlık taraması yap. Ardından eski ve yeni sürümü sırayı dönüşümlü değiştirerek ayrı süreçlerde ölç. Tüm özet ve izlerin kullanıldığını denetle. Bu hızlı tekrarlarda medyanı ve aralığı bildir. Normal ikinci tarama süresiyle karıştırma.
