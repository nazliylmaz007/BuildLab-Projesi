# BuildLab Play testi için AAB hazırlığı

## Önce kontrol

- Play Console’da daha önce uygulama oluşturulup oluşturulmadığını kontrol edin. İlk AAB yüklemesinden sonra paket adı değiştirilemez.
- Projedeki mevcut paket adı `com.example.kariyer_app`. Firebase Android kaydı da bu adı kullanıyor. Yeni bir ad seçilecekse Firebase Android uygulamasını ve google-services.json dosyasını da uygun şekilde yapılandırın.
- Flutter hedef API düzeyi kullanılan Flutter sürümüne bağlıdır. Yeni mobil uygulama için güncel Play hedef API şartını ve üretilen AAB’yi kontrol edin.
- Play App Signing için uygulama imzalama sertifikasının SHA-1 ve SHA-256 değerlerini Play Console’dan alın. Google ile giriş için gerekli parmak izlerini Firebase Android uygulamasına ekleyin. Yükleme anahtarının sertifikası ayrı olabilir.

## Yükleme anahtarı

Android Studio’nun Generate Signed App Bundle ekranında veya keytool ile özel bir yükleme anahtarı oluşturun. Anahtar dosyasını proje dışında, parolalarını güvenli parola yöneticisinde saklayın ve güvenli yedeğini alın. Geliştirme anahtarını Play yüklemesi için kullanmayın. Anahtarı veya parolaları GitHub dosyalarına, sohbetlere ya da ekran görüntülerine koymayın.

GitHub deposunda Settings → Secrets and variables → Actions bölümüne şu repository secrets değerlerini ekleyin.

- PLAY_UPLOAD_KEY_BASE64: yükleme anahtarı dosyasının Base64 karşılığı
- PLAY_UPLOAD_STORE_PASSWORD: anahtar deposu parolası
- PLAY_UPLOAD_KEY_ALIAS: anahtar takma adı
- PLAY_UPLOAD_KEY_PASSWORD: anahtar parolası

Windows PowerShell’de dosyanın Base64 karşılığını panoya almak için dosya yolunu kendi güvenli konumunuzla değiştirin:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\guvenli-konum\buildlab-upload.jks")) | Set-Clipboard
```

Panodaki değeri yalnızca ilgili GitHub secret alanına yapıştırın. İşlem bitince panoyu temizleyin. Anahtar ve parolaları kimseye göndermeyin.

## AAB oluşturma ve test

1. GitHub Actions içinden Build Google Play AAB iş akışını çalıştırın. İş akışının çalıştırılabilmesi için dosyanın varsayılan dalda da bulunması gerekebilir.
2. Daha önce yüklenmemiş, artan bir build_number girin. İş akışı imzalı AAB’yi buildlab-play-aab adlı indirilebilir çıktı olarak saklar.
3. Play Console’da ilgili uygulamayı seçin. Test and release → Testing → Internal testing veya Closed testing altında yeni sürüm oluşturup AAB’yi yükleyin.
4. Test kullanıcılarını ekleyin ve katılım bağlantısını paylaşın. Kapalı test için gerekli koşulları hesap türünüze göre kontrol edin.
5. Play üzerinden yüklenen sürümde Google ile giriş, gönderi, takip, mesaj, profil fotoğrafı, şikâyet, engelleme ve hesap silmeyi test edin.

Bu iş akışı AAB oluşturur. Play Console’a otomatik yükleme veya yayınlama yapmaz.
