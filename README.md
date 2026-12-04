# ATELYAM OTP

Atelýam için Android SMS gönderim uygulaması. Gilroy yazı tipi ve Hugeicons kullanır.
OTP kodlarını, SMS alabilecek kayıtlı kullanıcıları ve toplu SMS sırasını gösterir.

## Yerel kurulum

VS Code'da `mobile/sms` klasörünü açın, Android telefonu seçin ve **ATELYAM OTP**
çalıştırma yapılandırmasıyla F5'e basın. Eski `legacy/` kaynakları aktif
uygulamaya ait değildir; analiz dışında tutulur.

İki üstteki `Atelyam_full` klasöründe API ve PostgreSQL'i başlatın:

```sh
docker compose up -d db api
```

Bu repoda Android debug APK'sını oluşturup telefona yükleyin:

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb reverse tcp:8080 tcp:8080
python3 tools/provision_local_device.py
adb shell am start -n com.gurbanov.tous/.MainActivity
```

`provision_local_device.py` bağlı debug telefona özel, rastgele bir anahtar üretir.
Anahtarın yalnızca özeti PostgreSQL'de; anahtarın kendisi Android uygulamasının
özel dosya alanındadır. APK'ya veya Git'e eklenmez. Uygulama giriş ekranı olmadan
bu anahtarla açılır. Anahtar yalnızca OTP okuma ve SMS gönderim API'lerinde geçerlidir;
genel yönetici API'sine erişim sağlamaz. Telefonun uygulama verisi silinirse yeniden
kurun. Sunucuya geçerken üretim cihaz eşleştirmesi kurulmalıdır.

Yerel bağlantı USB `adb reverse` ile çalışır. USB ayrılırsa yeniden `adb reverse
tcp:8080 tcp:8080` uygulayın. Telefonun içindeki **Sunucu ayarları** bölümünde
uzak API adresini kaydedebilirsiniz. Canlı adres `http://216.250.11.255:7000`.
Bu HTTP adresi, sunucu sahibinin isteğiyle sertifikasız kullanılır; trafik
şifrelenmez. HTTPS adresleri de desteklenir. Adresi kaydetmek bağlantıyı
değiştirmez; sunucu hazır olunca **Sunucuya bağlan** düğmesi bağlantıyı sınar
ve etkinleştirir. SSH adresi `ubuntu@216.250.11.255` API adresi değildir:
uygulamanın erişebileceği bir API ve bu telefonun cihaz anahtarının
sunucuda tanımlanması gerekir. Uzak bağlantı başarısızsa uygulama yerel
bağlantıya dönebilir. Ayarlar cihazda saklanır. Release sürümünde şifresiz
HTTP yalnızca yerel bağlantılar ve `216.250.11.255` için açıktır; uygulamadaki
uzak HTTP adresi denetimi yalnızca `http://216.250.11.255:7000` adresine izin verir.

Yalnızca bağlı telefonda kullanılacak release APK'sı:

```sh
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb reverse tcp:8080 tcp:8080
adb shell am start -n com.gurbanov.tous/.MainActivity
```

Bu release APK'sı şu anda Android debug anahtarıyla imzalanır. Telefonda
çalıştırmak içindir; mağazaya dağıtım için ayrı bir yayın anahtarı gerekir.

## Gönderim kuralları

Uygulama ön plandayken yeni OTP kodları seçilen yenileme aralığında otomatik
gönderilir; OTP için gönder düğmesine basılmaz. Otomatik istek yalnızca OTP
kuyruğunu alır (`/sms/claim?kind=otp`). Telefon kilitliyken veya uygulama arka
plandayken Android servisi aynı sunucunun `/api/admin/sms/dashboard` adresini
seçilen aralıkla kontrol eder. Bekleyen OTP veya aktif kampanya SMS'i varsa
yerel bildirim gösterir. Bildirime dokunmak uygulamayı açar; OTP gönderimi
önde otomatik devam eder, kampanya gönderimi mevcut elle başlatma akışını kullanır.
Arka plan servisi yalnızca sayıları okur; SMS işi almaz ve SMS göndermez.

İlk açılışta Android bildirim izni istenir. **Arka plan bildirimleri** kartından
bildirim ve pil ayarlarını açabilirsiniz. Kilit ekranında kontrolün Doze nedeniyle
gecikmemesi için **Arka plan erişimine izin ver** seçeneğini etkinleştirin.
Bu özel SMS telefonu, ekran kapalıyken de kontrolü sürdürmek için kısmi uyanıklık
kilidi kullanır; pil tüketimi artabilir. Sessiz **Kuyruk izleniyor** bildirimi
servisin çalıştığını gösterir. Ağ kesilince yeniden dener; telefon yeniden
başlatıldığında izinleri ve cihaz anahtarı korunuyorsa izlemeyi yeniden açar.
Android ayarlarından zorla durdurulursa uygulamayı tekrar açmak gerekir.

Bekleyen mesaj bildirimi yalnızca adetleri gösterir; telefon numarası veya OTP
kodu içermez. Aynı kuyruk için her kontrolde yeniden ses çıkarmaz. Kuyruk boşalınca
veya uygulama açılınca bildirim kaldırılır. Sunucu değişince izleyici de doğrulanmış
bağlantıya geçer. HTTP yönlendirmeleri takip edilmez ve cihaz anahtarı başka bir
adrese yönlendirilmez.

- OTP kodları önceliklidir. Yalnızca son 10 dakikada oluşturulan, henüz kullanılmamış
  ve gönderilmemiş kodlar sıraya alınır. Eski veritabanı kopyasındaki kodlar gönderilmez.
  Yönetici panelinden açıkça yeniden gönderme istendiğinde, güncel ve kullanılmamış
  kod için yeni bir 10 dakikalık gönderim süresi başlar.
- Toplu SMS, kampanya oluşturulduğunda geçerli ve aktif kullanıcı numaralarının
  sabit bir listesini alır. TM numaraları `+993`, UZ numaraları `+998` ile yazılır.
- Toplu mesaj en fazla 320 UTF-16 kod birimi ve 5 SMS parçasıdır. Telefon,
  mesajı Android'in `divideMessage` yöntemiyle önceden ölçer; gönderimde parça
  sayısı değişirse mesaj gönderilmez. Uzun mesajlar `sendMultipartTextMessage`
  ile gönderilir.
- OTP ve toplu SMS birlikte, tüm cihazlar için kayan bir saat içinde en fazla 50
  **SMS parçası** kullanır. Örneğin kişi başına 2 parça kullanan bir mesaj,
  saatte en fazla 25 kişiye gider. Belirsiz sonuçlar da kotayı kullanır; aynı
  mesaj otomatik olarak tekrar gönderilmez.
- Bir saatlik kota dolunca uygulama açıkken devam eder. Uygulama kapanırsa sıra
  veritabanında kalır; yeniden açıp **Gönderime devam et** düğmesini kullanın.
- Android SMS izni gerekir. Gönderim telefonun varsayılan SMS SIM'i üzerinden yapılır.

Gerçek numaralara SMS gönderimi otomatik testlerde yapılmaz. Android `sentIntent`
sonucu operatöre gönderim isteğinin durumudur; alıcının teslim aldığını garanti etmez.

## Backend

SMS API, `backend/backend-go` içindedir. `0006_sms_dispatch.sql` kampanya, iş ve
deneme tablolarını; `0007_sms_device_tokens.sql` cihaz anahtarlarını oluşturur.
`0008_sms_multipart.sql` mevcut SMS kayıtlarını koruyarak uzun mesaj ve parça
sayısı alanlarını ekler. Kullanıcılar sekmesi ilk açılışta 25 hesap yükler;
diğerleri istek üzerine getirilir.
Docker'ın ilk boş veritabanı kurulumunda bu dosyalar otomatik uygulanır. Mevcut
veritabanında migration dosyalarını ayrıca uygulamak gerekir.

Kontroller:

```sh
flutter analyze lib
flutter test
flutter build apk --debug
```

Android bildirim testi `android/app/src/androidTest/.../SmsQueueMonitorTest.kt`
içindedir. Cihaz üzerinde yerel HTTP örneğiyle bildirim, tekrar uyarı vermeme,
boş kuyruk, ön plan, yetkisiz bağlantı ve yönlendirme reddini doğrular; gerçek SMS
göndermez. Test için bildirim izni verilmiş, eşleştirilmiş debug cihaz gerekir.
