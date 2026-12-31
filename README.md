# Karina

Karina, geliştiricilerin gönderi ve proje paylaşabildiği, kişileri keşfedip takip edebildiği ve mesajlaşabildiği bir kariyer ve yazılım topluluğudur.

## Uygulama

- [Web uygulaması](https://kariyer-app-d5a6f.web.app/)
- [Android APK derlemeleri](https://github.com/nazliylmaz007/Karina/actions/workflows/android-apk.yml)
- [API sağlık durumu](https://buildlab-api.onrender.com/api/health)

## Ekip

| Üye | Katkı |
| --- | --- |
| [Nazlı Yılmaz](https://github.com/nazliylmaz007) | Flutter web ve Android, profil ve mesajlaşma akışları, yayın ayarları |
| [Hatice Eroğlu](https://github.com/erogluhatice034) | Flutter arayüz düzenlemeleri, örnek veriler |
| [Nurdane](https://github.com/nurdanegundogan6-cmd) | Frontend ve kariyer ekranları, frontend teslim notları |
| [Suna Bingöl](https://github.com/sunabngl2512-svg) | Kod çalıştırma ekranına eklenen kodlar |

## Teknolojiler

- **Frontend** — Flutter ve Dart. Web ve Android arayüzleri.
- **Backend** — Node.js ve Express. Render üzerinde yayımlanan REST API.
- **Veritabanı** — MongoDB Atlas ve Mongoose. Medya saklama için GridFS.
- **Kimlik doğrulama** — Firebase Authentication.
- **Bildirimler** — Firebase Cloud Messaging.
- **Web yayını** — Firebase Hosting. Özel alan adı satın alınmadı.
- **Kod çalıştırma** — Node.js API üzerinden TIO hizmetine istek gönderilir. Java seçeneği OpenJDK kullanır. Bu özellik dış hizmetin erişilebilirliğine bağlıdır.

## Temel özellikler

- Hesap, profil fotoğrafı ve profil bilgilerini düzenleme
- Gönderi paylaşma, düzenleme, silme, beğenme ve yorumlama
- Kişi ve proje keşfi, takip ve takipçi listeleri
- Proje paylaşma ve silme
- Mesajlaşma, medya paylaşımı, sohbet silme ve bildirimler
- Kod çalıştırma ekranı ve kariyer içerikleri

## Yerel kurulum

Node.js, npm, Flutter ve bir MongoDB veritabanı gerekir.

```powershell
npm ci
Copy-Item .env.example .env
```

Yerel `.env` dosyasında MongoDB bağlantısını ve gerekli sunucu ayarlarını yapılandırın. Firebase projesini de istemci ve sunucu için yapılandırın. Sunucuyu başlatın.

```powershell
npm start
```

Android emülatöründe Flutter uygulamasını çalıştırın.

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

Yayın sürümünde `API_BASE_URL` için HTTPS API adresini kullanın.

## Örnek veriler

`npm run seed` mevcut `events` ve `careers` koleksiyonlarındaki kayıtları silip örnek veriler ekler. Yalnızca test için ayrılmış veritabanında çalıştırın.

## API örnekleri

| Yöntem ve yol | İşlem |
| --- | --- |
| `GET /api/health` | Sunucu ve veritabanı durumu |
| `GET /api/posts` | Gönderileri listeleme |
| `GET /api/feed/explore` | Keşfet içerikleri |
| `GET /api/projects` | Projeleri listeleme |
| `POST /api/users/:id/follow` | Takip durumunu güncelleme |
| `GET /api/conversations` | Sohbetleri listeleme |
| `POST /api/code/run` | Kod çalıştırma |

Korumalı işlemlerde Firebase kimlik belirteci gerekir.

## Gizli bilgiler

MongoDB parolalarını, Firebase yönetici özel anahtarlarını ve Android imzalama anahtarlarını GitHub’a eklemeyin. Sunucu sırlarını Render ortam değişkenlerinde, yayın anahtarlarını GitHub Actions Secrets alanında saklayın.
