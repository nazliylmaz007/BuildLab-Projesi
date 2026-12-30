# Karina Kariyer ve Yazılım Ağı

Karina, geliştiricilerin proje ve gönderi paylaşabildiği, kişileri keşfedebildiği, takip edebildiği ve mesajlaşabildiği bir kariyer topluluğudur. Flutter ile web ve Android arayüzleri, Node.js ve Express ile sunucu hazırlanmıştır. MongoDB verileri saklar. Firebase Authentication oturum açmayı, Firebase Cloud Messaging mesaj bildirimlerini destekler.

## Yayın ve kullanım

- [Karina web uygulaması](https://kariyer-app-d5a6f.web.app/)
- [Android APK derlemeleri](https://github.com/nazliylmaz007/Karina/actions/workflows/android-apk.yml) bölümünde başarılı çalışmayı açıp Artifacts alanından APK indirilebilir.
- [API sağlık durumu](https://buildlab-api.onrender.com/api/health)

Web uygulamasını açıp hesap oluşturabilir, profil düzenleyebilir, Keşfet üzerinden kişi ve proje arayabilir ve mesaj gönderebilirsiniz. Android uygulaması aynı sunucuyu kullanır.

## Ekip ve katkılar

GitHub geçmişinde görülen katkılar aşağıdadır. Bağlantılar ekip üyelerinin GitHub hesaplarına gider.

| Ekip üyesi | Katkılar |
| --- | --- |
| [Nazlı Yılmaz](https://github.com/nazliylmaz007) | Flutter web ve Android arayüzleri, profil ve mesajlaşma akışları, yayın ayarları |
| [Hatice Eroğlu](https://github.com/erogluhatice034) | İş ilanları ve kolay başvuru, örnek veriler, Flutter arayüz düzenlemeleri |
| [Nurdane](https://github.com/nurdanegundogan6-cmd) | Frontend ve kariyer ekranları, frontend teslim notları |
| [Suna](https://github.com/sunabngl2512-svg) | Kod çalıştırma ekranına eklenen kodlar |

## Gizli bilgiler

MongoDB bağlantı parolası, Firebase yönetici özel anahtarı ve Android imzalama anahtarları depoya eklenmez. Sunucu sırlarını Render ortam değişkenlerinde, yayın anahtarlarını GitHub Actions Secrets alanında saklayın. Firebase istemci yapılandırması uygulamanın herkese açık ayarlarını içerir. API anahtarlarına uygun kısıtlamalar uygulayın.

## Teknik kurulum ve API

Node.js, Express ve Mongoose ile hazırlanmış; kariyer alanlarını ve bu alanlara bağlı kod etkinliklerini sunan REST API.

Kod çalıştırma hizmeti bağlı değilse `POST /api/code/run` isteği `503` döndürebilir. Aşağıdaki örneklerdeki hesaplar ve adresler temsilidir.

## Gereksinimler

- Node.js ve npm
- MongoDB Atlas kümesi
- Atlas **Database Access** bölümünde tanımlı bir veritabanı kullanıcısı
- Atlas **Network Access** bölümünde izin verilmiş istemci IP adresi

## Yerel kurulum

Proje klasöründe bağımlılıkları yükleyin:

```powershell
npm install
```

`.env.example` dosyasını `.env` olarak kopyalayın:

```powershell
Copy-Item .env.example .env
```

`.env` dosyasını açıp Atlas bağlantı adresini girin:

```env
PORT=5000
MONGODB_URI=mongodb+srv://<kullanici>:<sifre>@<cluster>.mongodb.net/kodetrix
```

Kullanıcı adı, parola ve küme adresi değerlerini Atlas bilgilerinizle değiştirin. Parolada `@`, `#`, `/` gibi özel karakterler varsa URI içinde URL-encode edin. `.env` dosyasını paylaşmayın veya sürüm kontrolüne eklemeyin.

## Örnek verileri yükleme

```powershell
npm run seed
```

Seed işlemi mevcut `events` ve `careers` koleksiyonlarındaki **tüm kayıtları siler**, ardından 17 farklı şirkete ait iş/staj ilanı ve bu ilanlarla ilişkili 17 yazılım etkinliği ekler. Yalnızca örnek/veri tabanı için ayrılmış bir Atlas veritabanında çalıştırın; mevcut gerçek veriler silinir. İşlem tamamlanınca MongoDB bağlantısı kapatılır.

## Sunucuyu başlatma

```powershell
npm start
```

Geliştirme sırasında dosya değişiklikleriyle otomatik yeniden başlatmak için:

```powershell
npm run dev
```

Sunucu varsayılan olarak `http://localhost:5000` adresinde çalışır. `PORT` değişkeniyle port değiştirilebilir. API yanıtları JSON biçimindedir ve CORS etkinleştirilmiştir.

## Flutter uygulamasını çalıştırma

Flutter uygulaması kariyer listesini ve ayrıntılarını bu API'den yükler. Önce Node sunucusunu ve MongoDB bağlantısını başlatın. Ardından proje klasöründe:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

`10.0.2.2`, Android emülatöründen geliştirici bilgisayarındaki `localhost` adresine ulaşmak için kullanılır. Gerçek Android telefonda `API_BASE_URL` değerini bilgisayarın yerel ağ adresiyle değiştirin; telefon ve bilgisayar aynı ağa bağlı olmalıdır. Yayın sürümünde HTTPS kullanan sunucu adresi verin.

Kod çalıştırma ekranı `POST /api/code/run` isteğini gönderir. Sunucu bu sürümde isteği doğrular, ancak kullanıcı kodunu güvenli biçimde izole eden bir çalıştırıcı henüz bağlı olmadığı için `503` yanıtı verir; uygulama örnek bir çıktı göstermiyormuş gibi davranır.

## API

Tüm uç noktalar `http://localhost:5000` temel adresini kullanır. `{id}` MongoDB ObjectId, `{slug}` ise kariyer slug değeridir. Tarihler ISO 8601 biçiminde UTC olarak döndürülür. Örnek yanıtlar temsili kimlik ve tarihler kullanır.

### `GET /api/health`

Sunucu ve MongoDB bağlantı durumunu döndürür. Veritabanı bağlıysa `200`, bağlı değilse `503` yanıtı verir.
Yanıtta ayrıca sunucu çalışma süresi (`uptime`) ve anlık bellek ölçümleri
(`memoryUsage`) bulunur.

```json
{
  "status": "healthy",
  "database": "connected",
  "uptime": 3600.5,
  "memoryUsage": {
    "rss": 73400320,
    "heapTotal": 31457280,
    "heapUsed": 20971520,
    "external": 2097152,
    "arrayBuffers": 1048576
  },
  "timestamp": "2026-11-29T15:00:00.000Z"
}
```

### `GET /api/careers`

Tüm kariyer alanlarını başlığa göre sıralı döndürür.

```json
[
  {
    "_id": "674abc1234567890abcdef01",
    "title": "Backend Geliştirici",
    "slug": "backend-gelistirici",
    "company": "Kodetrix",
    "location": "Uzaktan (Remote)",
    "employmentType": "full-time",
    "requiredSkills": ["Node.js", "Express", "MongoDB"],
    "isEasyApply": true,
    "description": "Olceklenebilir API'ler, veritabani katmanlari ve guvenli sunucu uygulamalari gelistirir.",
    "skills": ["Node.js", "Express", "MongoDB", "REST API", "Redis", "Docker"],
    "roadmap": [
      "JavaScript ve Node.js temelleri",
      "Express ile web sunucusu",
      "REST ve veri modelleme",
      "Kimlik dogrulama ve yetkilendirme",
      "Test, Docker ve production yayini"
    ],
    "icon": "server",
    "createdAt": "2026-11-29T15:00:00.000Z",
    "updatedAt": "2026-11-29T15:00:00.000Z"
  }
]
```

### `POST /api/careers` (Korumalı)

Giriş yapmış kullanıcı adına iş veya staj ilanı yayınlar. `title`, `company` ve
`description` zorunludur. `slug` gönderilmezse başlıktan benzersiz bir slug
oluşturulur. `location`, `employmentType`, `requiredSkills` ve `isEasyApply`
isteğe bağlıdır.

```json
{
  "title": "Backend Geliştirici",
  "company": "Örnek Teknoloji",
  "description": "Node.js servislerini geliştirecek ekip arkadaşı arıyoruz.",
  "location": "İstanbul / Hibrit",
  "employmentType": "full-time",
  "requiredSkills": ["Node.js", "MongoDB"],
  "isEasyApply": true
}
```

Başarılı oluşturma `201` ve oluşturulan ilanı döndürür. İlan sahibi
(`postedBy`) oturum açmış kullanıcıdan atanır.

### `GET /api/careers/:idOrSlug`

ObjectId veya slug ile tek kariyer alanını ve ona bağlı etkinlikleri döndürür. Etkinlikler başlangıç tarihine göre sıralıdır; her etkinliğin `careerId` alanı kariyer nesnesiyle doldurulur.

Örnek: `/api/careers/backend-gelistirici`

```json
{
  "career": {
    "_id": "674abc1234567890abcdef01",
    "title": "Backend Geliştirici",
    "slug": "backend-gelistirici",
    "company": "Kodetrix",
    "location": "Uzaktan (Remote)",
    "employmentType": "full-time",
    "requiredSkills": ["Node.js", "Express", "MongoDB"],
    "isEasyApply": true,
    "description": "Olceklenebilir API'ler, veritabani katmanlari ve guvenli sunucu uygulamalari gelistirir.",
    "skills": ["Node.js", "Express", "MongoDB", "REST API", "Redis", "Docker"],
    "roadmap": ["JavaScript ve Node.js temelleri", "Express ile web sunucusu"],
    "icon": "server"
  },
  "events": [
    {
      "_id": "674abc1234567890abcdef11",
      "careerId": {
        "_id": "674abc1234567890abcdef01",
        "title": "Backend Geliştirici",
        "slug": "backend-gelistirici"
      },
      "title": "Node.js REST API Labı",
      "description": "Express, Mongoose ve MongoDB Atlas kullanarak CRUD, paginasyon ve hata yonetimi iceren bir API labı.",
      "eventType": "Lab",
      "startDate": "2026-12-05T15:30:00.000Z",
      "endDate": "2026-12-05T18:30:00.000Z",
      "registrationUrl": "https://kodetrix.example/events/nodejs-rest-api-lab",
      "isOnline": true
    }
  ]
}
```

### `GET /api/careers/:id/events`

Belirtilen kariyerin etkinliklerini başlangıç tarihine göre sıralı döndürür. `:id` geçerli bir MongoDB ObjectId olmalıdır. Her etkinlikte `careerId`, ilişkili kariyer nesnesi olarak döner.

Örnek: `/api/careers/674abc1234567890abcdef01/events`

```json
[
  {
    "_id": "674abc1234567890abcdef11",
    "careerId": {
      "_id": "674abc1234567890abcdef01",
      "title": "Backend Geliştirici",
      "slug": "backend-gelistirici"
    },
    "title": "Node.js REST API Labı",
    "description": "Express, Mongoose ve MongoDB Atlas kullanarak CRUD, paginasyon ve hata yonetimi iceren bir API labı.",
    "eventType": "Lab",
    "startDate": "2026-12-05T15:30:00.000Z",
    "endDate": "2026-12-05T18:30:00.000Z",
    "registrationUrl": "https://kodetrix.example/events/nodejs-rest-api-lab",
    "isOnline": true
  }
]
```

### `POST /api/careers/:id/apply` (Korumalı)

`Authorization: Bearer <token>` başlığıyla kariyer fırsatına başvurur. `note`
isteğe bağlıdır. Aynı kullanıcı aynı kariyere ikinci kez başvurursa `400` döner.

```json
{
  "note": "Backend ve Node.js projelerinde deneyimim var."
}
```

Başarılı başvuru `201` ve oluşturulan başvuru bilgisini döndürür.

### `POST /api/careers/:id/easy-apply` (Korumalı)

Profilinizdeki CV ve telefon bilgilerini kullanarak ilana başvurur. Önce
`POST /api/users/cv` ile CV yüklenmiş olmalıdır. Aynı ilana ikinci başvuru
`400` döndürür.

```http
POST /api/careers/674abc1234567890abcdef01/easy-apply
Authorization: Bearer <token>
```

Başarılı başvuru `201` ve başvuru bilgisini döndürür; CV ve telefon
başvuru anındaki değerleriyle saklanır.

### `GET /api/careers/:id/applicants` (Korumalı)

Yalnızca ilanı yayınlayan kullanıcı başvuran adayların adını, kullanıcı adını,
e-postasını, becerilerini ve başvuru anındaki CV/telefon bilgilerini görebilir.
Diğer kullanıcılar `403` alır.

### `GET /api/events`

Tüm etkinlikleri başlangıç tarihine göre eskiden yeniye sıralı döndürür. Etkinliklerdeki `careerId` ilişkili kariyer nesnesiyle doldurulur.

```http
GET /api/events
```

```json
[
  {
    "_id": "674abc1234567890abcdef11",
    "careerId": {
      "_id": "674abc1234567890abcdef01",
      "title": "Backend Geliştirici",
      "slug": "backend-gelistirici"
    },
    "title": "Node.js REST API Labı",
    "description": "Express, Mongoose ve MongoDB Atlas kullanarak CRUD, paginasyon ve hata yonetimi iceren bir API labı.",
    "eventType": "Lab",
    "startDate": "2026-12-05T15:30:00.000Z",
    "endDate": "2026-12-05T18:30:00.000Z",
    "registrationUrl": "https://kodetrix.example/events/nodejs-rest-api-lab",
    "isOnline": true
  }
]
```

Kariyere göre filtrelemek için geçerli kariyer ObjectId'si sağlayın:

```http
GET /api/events?careerId=674abc1234567890abcdef01
```

### `POST /api/events/:id/register` (Korumalı)

`Authorization: Bearer <token>` ile etkinliğe kayıt olur; tekrar çağrıldığında
kaydını iptal eder. Güncel etkinliği ve `fullName`, `username` ile doldurulmuş
`participants` listesini döndürür.

### `POST /api/auth/register`

Kullanıcı oluşturur ve 7 günlük JWT döndürür. `role`, `skills` ve `colorBlindMode` isteğe bağlıdır.

```json
{
  "fullName": "Ada Yılmaz",
  "username": "adayilmaz",
  "email": "ada@example.com",
  "password": "gucluSifre123",
  "role": "developer",
  "skills": ["JavaScript", "Node.js"],
  "colorBlindMode": "none"
}
```

### `POST /api/auth/login`

Kullanıcı bilgilerini doğrular ve 7 günlük JWT döndürür.

```json
{
  "email": "ada@example.com",
  "password": "gucluSifre123"
}
```

### `PATCH /api/auth/accessibility/:id`

Kullanıcının renk körlüğü erişilebilirlik tercihini günceller. `:id` bir MongoDB ObjectId, `colorBlindMode` ise `none`, `protanopia`, `deuteranopia` veya `tritanopia` olmalıdır.

```json
{
  "colorBlindMode": "deuteranopia"
}
```

### Kullanıcı ayarları

Aşağıdaki ayar rotaları için `Authorization: Bearer <token>` başlığını gönderin.

#### `GET /api/settings` (Korumalı)

Tema, erişilebilirlik, gizlilik ve bildirim tercihlerini döndürür.

#### `PATCH /api/settings/appearance` (Korumalı)

`theme` (`light`, `dark`, `system`), `colorBlindMode`, `fontSize`
(`normal`, `large`, `xlarge`) ve `highContrast` alanlarından istenenleri
günceller.

```json
{
  "theme": "system",
  "colorBlindMode": "deuteranopia",
  "fontSize": "large",
  "highContrast": true
}
```

#### `PATCH /api/settings/preferences` (Korumalı)

`isPrivateAccount` ve/veya `notificationPreferences` alanlarının bir kısmını
günceller. Bildirim tercihleri `likes`, `comments`, `follows` ve `labInvites`
boolean alanlarını destekler; gönderilmeyen değerler korunur. Kapalı tercihler
ilgili beğeni, yorum, takip veya Lab katılımı bildirimlerinin oluşturulmasını
engeller.

```json
{
  "isPrivateAccount": true,
  "notificationPreferences": {
    "likes": false,
    "comments": true
  }
}
```

#### `PUT /api/settings/password` (Korumalı)

Mevcut şifreyi doğrular ve en az 6 karakterli yeni şifreyi kaydeder.

```json
{
  "currentPassword": "eskiSifre123",
  "newPassword": "yeniSifre456"
}
```

#### `DELETE /api/settings/account` (Korumalı)

Hesabı kalıcı olarak silmek için mevcut şifreyi onay olarak gönderin.

```json
{
  "password": "mevcutSifre123"
}
```

### Kullanıcı profilleri ve takip

#### `GET /api/users`

Kullanıcı listesini şifre alanı olmadan döndürür. İsteğe bağlı `skill` beceri
dizisinde eşleşme, `search` ise ad veya kullanıcı adında büyük/küçük harfe
duyarsız metin eşleşmesi yapar.

```http
GET /api/users?skill=Java&search=hatice
```

#### `GET /api/users/:id`

Kullanıcı profilini şifre hariç döndürür; `followers` ve `following` listeleri
`fullName`, `username` ve `role` alanlarıyla doldurulur.

#### `PUT /api/users/profile` (Korumalı)

`Authorization: Bearer <token>` başlığını göndererek kendi profil alanlarınızı
güncelleyin. İstek gövdesinde `fullName`, `bio`, `skills`, `githubUrl`,
`linkedinUrl`, `phone`, `portfolioUrl`, `role` ve `colorBlindMode` alanlarından
istenenleri sağlayın.

```json
{
  "fullName": "Hatice Eroğlu",
  "bio": "Node.js geliştiricisi",
  "skills": ["Java", "Node.js"],
  "githubUrl": "https://github.com/hatice",
  "linkedinUrl": "https://www.linkedin.com/in/hatice",
  "phone": "+90 555 000 00 00",
  "portfolioUrl": "https://hatice.example",
  "role": "developer",
  "colorBlindMode": "none"
}
```

#### `POST /api/users/cv` (Korumalı)

Özgeçmişi profilinize bir kez yükleyin; Easy Apply başvurularında CV yolu
başvuru anındaki haliyle saklanır. `Authorization: Bearer <token>` ve
`multipart/form-data` kullanın. Dosya alanının adı `cv` olmalı; yalnızca PDF,
en fazla 5 MB kabul edilir. Başarılı yanıtta güncel kullanıcı ve `cvUrl` döner.

```bash
curl -X POST http://localhost:5000/api/users/cv \
  -H "Authorization: Bearer <token>" \
  -F "cv=@./ozgecmis.pdf"
```

#### `POST /api/users/:id/follow` (Korumalı)

`Authorization: Bearer <token>` ile kullanıcıyı takip eder; tekrar çağrıldığında
takipten çıkarır. Kendini takip etme isteği `400` döndürür.

#### `POST /api/users/avatar` (Korumalı)

Profil fotoğrafı yüklemek için `Authorization: Bearer <token>` başlığını ve
`multipart/form-data` içerik türünü kullanın. Dosya alanının adı `avatar`
olmalıdır. JPEG, PNG ve WebP dosyaları kabul edilir; en fazla dosya boyutu
5 MB'tır. Başarılı yanıtta güncel kullanıcı (şifre hariç) ve `/uploads/avatars/`
altında erişilebilen `avatarUrl` döner.

Örnek `curl` isteği:

```bash
curl -X POST http://localhost:5000/api/users/avatar \
  -H "Authorization: Bearer <token>" \
  -F "avatar=@./profil.webp"
```

### Özel mesajlaşma

Mesaj uç noktaları `Authorization: Bearer <token>` başlığı gerektirir.

#### `GET /api/messages/conversations` (Korumalı)

Mesajlaşılan kullanıcıları ve her konuşmanın en son mesajını son mesaj tarihine
göre yeni-eski sırada döndürür.

#### `GET /api/messages/:userId` (Korumalı)

Giriş yapmış kullanıcı ile belirtilen kullanıcı arasındaki mesajları kronolojik
sırada döndürür ve karşı taraftan gelen okunmamış mesajları okundu olarak
işaretler.

#### `POST /api/messages/:userId` (Korumalı)

Belirtilen kullanıcıya mesaj gönderir.

```json
{
  "content": "Lab görevindeki API bağlantısını birlikte inceleyebilir miyiz?"
}
```

### Projeler ve Lab'lar

Korumalı uç noktalarda kayıt veya giriş yanıtındaki JWT'yi şu başlıkla gönderin:

```http
Authorization: Bearer <token>
```

#### `GET /api/projects`

Projeleri ve Lab'ları yeniden eskiye sıralı döndürür. Her kaydın `owner` ve
`collaborators` alanları `fullName`, `username` ve `role` ile doldurulur.
İsteğe bağlı `type=project|lab` ve teknoloji adına göre `tech=Java` filtreleri
kullanılabilir.

```http
GET /api/projects?type=lab&tech=Java
```

#### `POST /api/projects` (Korumalı)

Giriş yapmış kullanıcı adına yeni proje veya Lab oluşturur. `type` ve
`techStack` isteğe bağlıdır; `owner` JWT'den atanır.

```json
{
  "title": "Java ile Görev Takip Labı",
  "description": "Birlikte görev takip uygulaması geliştirmek için açık Lab.",
  "type": "lab",
  "techStack": ["Java", "Spring Boot"],
  "topic": "Backend",
  "difficulty": "beginner",
  "introContent": "Bu Lab'da Spring Boot ile basit bir REST API hazırlayacaksınız.",
  "challenges": [
    {
      "title": "İlk endpoint",
      "instruction": "GET /hello endpoint'ini oluşturun.",
      "starterCode": "",
      "expectedOutput": "Hello, world!",
      "rewardPoints": 20
    }
  ],
  "repoUrl": "https://github.com/ornek/gorev-takip",
  "liveUrl": "https://ornek.example",
  "lookingForTeam": true
}
```

Başarılı oluşturma `201` ve oluşturulan kaydı döndürür.

#### `POST /api/projects/:id/cover` (Korumalı)

Yalnızca proje/Lab sahibi kapak görseli yükleyebilir. `multipart/form-data`
isteğinde dosya alanı `cover` olmalıdır. JPEG, PNG ve WebP biçimleri, en fazla
5 MB boyutla kabul edilir. Görsel `/uploads/projects/` altında saklanır ve
`coverImageUrl` proje alanı güncellenir.

```bash
curl -X POST http://localhost:5000/api/projects/PROJECT_ID/cover \
  -H "Authorization: Bearer <token>" \
  -F "cover=@./kapak.webp"
```

#### `GET /api/labs/:id/overview`

Lab başlığını, konusunu, zorluk seviyesini, ön bilgi metnini, katılımcı sayısını
ve uygulama başlıklarını döndürür.

#### `POST /api/labs/:id/challenges/:challengeId/complete` (Korumalı)

Uygulama kodunu `submittedCode` alanıyla gönderir. Aynı kullanıcıya aynı
uygulama için puan yalnızca bir kez eklenir.

```json
{
  "submittedCode": "public String hello() { return \"Hello, world!\"; }"
}
```

#### `POST /api/projects/:id/join` (Korumalı)

Ekip arkadaşı arayan bir projeye/Lab'a katılır; tekrar çağrıldığında ayrılır.
Proje sahibi kendisini ekip üyesi olarak ekleyemez.

#### `POST /api/projects/:id/like` (Korumalı)

Beğeni ekler veya mevcut beğeniyi geri alır; güncel proje kaydını döndürür.

#### `POST /api/projects/:id/comments` (Korumalı)

Projeye yorum ekler ve güncel yorum listesini döndürür.

```json
{
  "text": "Bu Lab'a katılmak isterim."
}
```

#### Lab görev panosu

Görev panosu görevleri `todo`, `in_progress` veya `done` durumlarında tutar.
Görev ekleme ve güncelleme yalnızca proje/Lab sahibi ya da katılımcılarına
açıktır. `assignedTo` yalnızca aynı proje/Lab sahibi veya katılımcılarından
birine atanabilir. Korumalı uç noktalarda `Authorization: Bearer <token>`
başlığını gönderin.

##### `GET /api/projects/:id/tasks`

Proje/Lab görevlerini döndürür; `assignedTo` ve `createdBy` kullanıcılarında
`fullName` ile `username` alanları doldurulur.

##### `POST /api/projects/:id/tasks` (Korumalı)

Yeni görev oluşturur. `title` zorunlu; diğer alanlar isteğe bağlıdır.

```json
{
  "title": "Giriş API'sini tamamla",
  "description": "JWT doğrulaması ve hata yanıtlarını ekle.",
  "status": "in_progress",
  "assignedTo": "674abc1234567890abcdef01"
}
```

Başarılı oluşturma `201` ve oluşturulan görevi döndürür.

##### `PATCH /api/projects/:id/tasks/:taskId` (Korumalı)

`title`, `description`, `status` veya `assignedTo` alanlarını günceller.
Atamayı kaldırmak için `assignedTo: null` gönderilebilir.

```json
{
  "status": "done"
}
```

##### `DELETE /api/projects/:id/tasks/:taskId` (Korumalı)

Görevi yalnızca proje/Lab sahibi veya görevi oluşturan kişi silebilir.

#### `PUT /api/projects/:id` (Korumalı)

Proje veya Lab başlığı, açıklaması, türü, teknoloji listesi, depo/demo URL'leri
ve `lookingForTeam` alanını günceller. Yalnızca sahibi güncelleyebilir; diğer
kullanıcılar `403` alır.

```json
{
  "description": "Yeni açıklama",
  "lookingForTeam": false
}
```

#### `DELETE /api/projects/:id` (Korumalı)

Proje veya Lab'ı siler. Yalnızca sahibi silebilir; diğer kullanıcılar `403` alır.

### Sosyal akış ve kod paylaşımı

#### `GET /api/posts`

Gönderileri en yeniden en eskiye sıralı döndürür. `author`, `fullName`,
`username` ve `role`; `comments.user` ise `fullName` ve `username` alanlarıyla
doldurulur. İsteğe bağlı `tag` parametresiyle etiket filtrelenebilir.

```http
GET /api/posts?tag=Java
```

#### `POST /api/posts` (Korumalı)

`Authorization: Bearer <token>` başlığıyla teknik gönderi veya kod parçacığı
paylaşır. `author` oturum açmış kullanıcıdan alınır.

```json
{
  "content": "Java'da bu stream işlemini daha okunaklı yazmanın yolu nedir?",
  "codeSnippet": "items.stream().filter(item -> item.isActive()).toList();",
  "codeLanguage": "java",
  "tags": ["Java", "Backend", "Help"]
}
```

Başarılı oluşturma `201` ve oluşturulan gönderiyi döndürür.

#### `POST /api/posts/:id/image` (Korumalı)

Yalnızca gönderi sahibi gönderiye görsel ekleyebilir. `multipart/form-data`
isteğinde dosya alanı `image` olmalıdır. JPEG, PNG ve WebP biçimleri, en fazla
5 MB boyutla kabul edilir. Görsel `/uploads/posts/` altında saklanır ve
`imageUrl` gönderi alanı güncellenir.

```bash
curl -X POST http://localhost:5000/api/posts/POST_ID/image \
  -H "Authorization: Bearer <token>" \
  -F "image=@./ekran-goruntusu.png"
```

#### `POST /api/posts/:id/like` (Korumalı)

Gönderiyi beğenir veya mevcut beğeniyi geri alır; güncel gönderi kaydını döndürür.

#### `POST /api/posts/:id/comments` (Korumalı)

Gönderiye yorum ekler ve güncel yorum listesini döndürür.

```json
{
  "text": "Stream burada uygun; Java 16 ve üzeri sürümlerde toList() kullanılabilir."
}
```

#### `DELETE /api/posts/:id` (Korumalı)

Gönderiyi siler. Yalnızca gönderinin yazarı silebilir; diğer kullanıcılar `403`
alır.

### Ana sayfa akışı ve keşfet

#### `GET /api/feed/home` (Korumalı)

`Authorization: Bearer <token>` ile takip edilen kullanıcılar veya kullanıcının
becerileriyle eşleşen etiket/teknolojilerden ilgili gönderi ve projeleri tek
bir akışta, en yeniden en eskiye sıralı döndürür. Her sonuç `type`, `createdAt`
ve `item` alanlarını taşır.

#### `GET /api/feed/explore`

Popüler gönderi, proje ve Lab'ları etkileşim sayısına göre yüksekten düşüğe
sıralı döndürür. İsteğe bağlı `topic` ve `search` filtreleri birlikte
kullanılabilir.

```http
GET /api/feed/explore?topic=Backend&search=API
```

### Bildirimler

Bildirim uç noktalarında `Authorization: Bearer <token>` başlığını kullanın.
Takip, proje/Lab katılımı, beğeni ve yorum eylemleri içerik sahibi eylemi yapan
kullanıcıdan farklı olduğunda otomatik bildirim oluşturur.

#### `GET /api/notifications` (Korumalı)

Giriş yapmış kullanıcıya ait bildirimleri en yeniden en eskiye sıralı döndürür.
Her bildirimin `sender` alanı `fullName` ve `username` ile doldurulur.

#### `PATCH /api/notifications/read` (Korumalı)

Giriş yapmış kullanıcının okunmamış tüm bildirimlerini okundu olarak işaretler.
Yanıtta güncellenen bildirim sayısı bulunur.

### Liderlik tablosu

#### `GET /api/leaderboard`

Kullanıcıları puanlarına göre azalan sıralar ve ilk 50 kişiyi `rank`,
`fullName`, `username`, `avatarUrl`, `points` ve `skills` alanlarıyla döndürür.

## Hata yanıtları

Hata yanıtları JSON gövdesinde `message` alanı taşır. Sunucu kaynaklı `500` hatalarında ayrıca `error` alanı bulunabilir.

```json
{
  "message": "Kariyer bulunamadı."
}
```

| HTTP durumu | Anlamı |
| --- | --- |
| `400` | Geçersiz istek, kimlik bilgileri veya model doğrulaması |
| `401` | Korumalı uç noktada token eksik, geçersiz veya süresi dolmuş |
| `403` | Proje/Lab sahibi olmayan kullanıcının, yetkisiz görev panosu üyesinin veya gönderi yazarı olmayan kullanıcının isteği |
| `404` | Kullanıcı, gönderi, görev, uygulama, proje/Lab, etkinlik, kariyer, filtrelenen kariyer veya API uç noktası bulunamadı |
| `409` | Lab uygulaması tamamlama kaydı beklenmeyen eşzamanlılık durumu nedeniyle güncellenemedi |
| `500` | Beklenmeyen sunucu/veritabanı hatası |
| `503` | Sağlık kontrolünde MongoDB bağlantısı etkin değil |

Seed ile eklenen `kodetrix.example` kayıt adresleri örnek değerlerdir; gerçek etkinlik kayıt adresleriyle değiştirilmelidir.
