# ATELYAM OTP

Atelýam için Android SMS gönderim uygulaması. Gilroy yazı tipi ve Hugeicons kullanır.
OTP kodlarını, SMS alabilecek kayıtlı kullanıcıları ve toplu SMS sırasını gösterir.

## Yerel kurulum

`Atelyam_full` klasöründe API ve PostgreSQL'i başlatın:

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
kurun. Sunucuya geçerken HTTPS ve üretim cihaz eşleştirmesi kurulmalıdır.

Yerel bağlantı USB `adb reverse` ile çalışır. USB ayrılırsa yeniden `adb reverse
tcp:8080 tcp:8080` uygulayın. Uzak HTTPS API için derlerken
`--dart-define=ATELYAM_ADMIN_API_BASE_URL=https://...` kullanın.

## Gönderim kuralları

- OTP kodları önceliklidir. Yalnızca son 10 dakikada oluşturulan, henüz kullanılmamış
  ve gönderilmemiş kodlar sıraya alınır. Eski veritabanı kopyasındaki kodlar gönderilmez.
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

SMS API, `Atelyam/backend-go` içindedir. `0006_sms_dispatch.sql` kampanya, iş ve
deneme tablolarını; `0007_sms_device_tokens.sql` cihaz anahtarlarını oluşturur.
`0008_sms_multipart.sql` mevcut SMS kayıtlarını koruyarak uzun mesaj ve parça
sayısı alanlarını ekler. Kullanıcılar sekmesi ilk açılışta 25 hesap yükler;
diğerleri istek üzerine getirilir.
Docker'ın ilk boş veritabanı kurulumunda bu dosyalar otomatik uygulanır. Mevcut
veritabanında migration dosyalarını ayrıca uygulamak gerekir.

Kontroller:

```sh
flutter analyze lib
flutter build apk --debug
```
