require("dotenv").config();

const mongoose = require("mongoose");
const Career = require("./models/Career");
const Event = require("./models/Event");

async function seed() {
  if (!process.env.MONGODB_URI || process.env.MONGODB_URI.includes("<username>")) {
    throw new Error("MONGODB_URI .env dosyasinda gecerli bir MongoDB Atlas baglanti adresi olmali.");
  }

  try {
    await mongoose.connect(process.env.MONGODB_URI);

    await Event.deleteMany({});
    await Career.deleteMany({});

    const careers = await Career.insertMany([
      {
        title: "Backend Geliştirici",
        slug: "backend-gelistirici",
        company: "Anatolia Cloud",
        description:
          "B2B bulut platformunun Node.js servislerini tasarlayacak; REST API, MongoDB ve Redis tabanli servisleri olceklenebilir ve gozlemlenebilir hale getirecek deneyimli bir Backend Gelistirici ariyoruz.",
        location: "Uzaktan",
        employmentType: "full-time",
        requiredSkills: ["Node.js", "Express", "MongoDB", "Redis", "Docker"],
        skills: ["JavaScript", "Node.js", "Express", "MongoDB", "Redis"],
        roadmap: ["API tasarimi", "Veri modelleme", "Test ve gozlemlenebilirlik"],
        icon: "server",
        isEasyApply: true
      },
      {
        title: "Frontend & Erişilebilirlik Geliştirici",
        slug: "frontend-erisebilirlik-gelistirici",
        company: "Pera Digital",
        description:
          "Finans ve e-ticaret musterileri icin React ve TypeScript arayuzleri gelistirin. WCAG uyumlu, klavye ile erisilebilir ve dusuk cihazlarda hizli calisan urun deneyimleri olusturun.",
        location: "İstanbul",
        employmentType: "full-time",
        requiredSkills: ["React", "TypeScript", "CSS", "WCAG", "Playwright"],
        skills: ["HTML", "CSS", "JavaScript", "React", "TypeScript", "WCAG"],
        roadmap: ["Semantik HTML", "React ve TypeScript", "Erisilebilirlik testleri"],
        icon: "accessibility",
        isEasyApply: true
      },
      {
        title: "Gömülü Sistemler & IoT Mühendisi",
        slug: "gomulu-sistemler-iot-muhendisi",
        company: "Ankara Robotics",
        description:
          "Endustriyel izleme cihazlari icin STM32 ve ESP32 firmware'i gelistirin. Sensor entegrasyonu, MQTT haberlesmesi, dusuk guc tuketimi ve donanim-yazilim hata ayiklama konularinda calisin.",
        location: "Ankara",
        employmentType: "full-time",
        requiredSkills: ["C", "C++", "STM32", "ESP32", "MQTT"],
        skills: ["C", "C++", "ESP32", "STM32", "MQTT", "Sensorler"],
        roadmap: ["Mikrodenetleyiciler", "RTOS ve haberlesme", "Guc optimizasyonu"],
        icon: "memory",
        isEasyApply: true
      },
      {
        title: "Full-Stack TypeScript Geliştirici",
        slug: "full-stack-typescript-gelistirici",
        company: "Bosphorus FinTech",
        description:
          "Odeme ve mutabakat urunlerinin React tabanli web istemcileri ile Node.js servislerini gelistirin. Kod inceleme, otomatik test ve guvenli API tasarimi sureclerinde ekiple birlikte calisin.",
        location: "Hibrit",
        employmentType: "full-time",
        requiredSkills: ["TypeScript", "React", "Node.js", "PostgreSQL", "Jest"],
        skills: ["TypeScript", "React", "Node.js", "PostgreSQL"],
        isEasyApply: true
      },
      {
        title: "iOS Mobil Uygulama Geliştiricisi",
        slug: "ios-mobil-uygulama-gelistiricisi",
        company: "Marmara Mobile",
        description:
          "Kullanicilarin hesap ve abonelik islemlerini yonettigi iOS uygulamasinda Swift ve SwiftUI ile yeni ozellikler gelistirin; App Store yayin ve performans sureclerine katkida bulunun.",
        location: "İstanbul",
        employmentType: "full-time",
        requiredSkills: ["Swift", "SwiftUI", "Xcode", "REST API"],
        skills: ["Swift", "SwiftUI", "iOS", "REST API"],
        isEasyApply: true
      },
      {
        title: "Android Geliştirici",
        slug: "android-gelistirici",
        company: "Anka Mobil",
        description:
          "Lojistik saha ekiplerinin kullandigi Android uygulamasini Kotlin ve Jetpack Compose ile gelistirin. Cevrimdisi veri senkronizasyonu ve cihaz uyumlulugu oncelikli calisma alanlaridir.",
        location: "Ankara",
        employmentType: "full-time",
        requiredSkills: ["Kotlin", "Jetpack Compose", "Android", "Room"],
        skills: ["Kotlin", "Android", "Jetpack Compose", "Room"],
        isEasyApply: true
      },
      {
        title: "Makine Öğrenmesi Mühendisi",
        slug: "makine-ogrenmesi-muhendisi",
        company: "Pera AI Labs",
        description:
          "Turkce dokuman arama ve siniflandirma urunleri icin model egitim ve degerlendirme pipeline'lari kurun. Python, PyTorch ve vektor veritabanlariyla prototipleri olculebilir servislere donusturun.",
        location: "Uzaktan",
        employmentType: "full-time",
        requiredSkills: ["Python", "PyTorch", "SQL", "MLOps", "NLP"],
        skills: ["Python", "PyTorch", "Machine Learning", "NLP"],
        isEasyApply: true
      },
      {
        title: "Siber Güvenlik Analisti",
        slug: "siber-guvenlik-analisti",
        company: "ShieldNet",
        description:
          "Uygulama ve bulut altyapilarinda guvenlik kontrolleri yurutun, SIEM alarmlarini inceleyin ve ekiplerle birlikte duzeltici aksiyonlari takip edin. Guvenli yazilim yasam dongusunun gelistirilmesine katkida bulunun.",
        location: "İstanbul",
        employmentType: "full-time",
        requiredSkills: ["OWASP", "Linux", "SIEM", "Python", "Cloud Security"],
        skills: ["Application Security", "Linux", "Python", "OWASP"],
        isEasyApply: true
      },
      {
        title: "Veri Mühendisi",
        slug: "veri-muhendisi",
        company: "Ege Data Systems",
        description:
          "Perakende analitigi icin guvenilir veri akislarini ve raporlama katmanini olusturun. Python, SQL, dbt ve bulut veri ambarlariyla batch ve streaming islerini gelistirin.",
        location: "İzmir",
        employmentType: "full-time",
        requiredSkills: ["Python", "SQL", "dbt", "Airflow", "Data Warehouse"],
        skills: ["Python", "SQL", "Airflow", "Data Engineering"],
        isEasyApply: true
      },
      {
        title: "DevOps ve Platform Mühendisi",
        slug: "devops-platform-muhendisi",
        company: "CloudHarbor",
        description:
          "Kubernetes uzerindeki servislerin dagitim, izleme ve olceklenebilirlik altyapisini iyilestirin. Terraform, CI/CD ve incident response sureclerinde urun ekipleriyle yakin calisin.",
        location: "Hibrit",
        employmentType: "full-time",
        requiredSkills: ["Kubernetes", "AWS", "Terraform", "CI/CD", "Prometheus"],
        skills: ["Kubernetes", "AWS", "Terraform", "Docker"],
        isEasyApply: true
      },
      {
        title: "QA Otomasyon Geliştiricisi",
        slug: "qa-otomasyon-gelistiricisi",
        company: "TestForge",
        description:
          "Web ve API urunleri icin guvenilir otomasyon suiti kurun. Playwright veya Cypress ile regresyon testleri yazin; CI pipeline'larinda test sonucunu hizli ve anlasilir hale getirin.",
        location: "Uzaktan",
        employmentType: "part-time",
        requiredSkills: ["JavaScript", "Playwright", "API Testing", "CI/CD"],
        skills: ["JavaScript", "Playwright", "Cypress", "API Testing"],
        isEasyApply: true
      },
      {
        title: "Yazılım Geliştirme Stajyeri",
        slug: "yazilim-gelistirme-stajyeri",
        company: "Kodetrix",
        description:
          "12 haftalik ucretli staj programinda mentor destegiyle web API'leri, testler ve gelistirici araclari uzerinde calisin. Haftalik kod inceleme ve teknik sunumlarla ogreniminizi destekleyin.",
        location: "Hibrit",
        employmentType: "internship",
        requiredSkills: ["JavaScript", "Git", "Temel SQL", "Problem Çözme"],
        skills: ["JavaScript", "Git", "SQL"],
        isEasyApply: true
      },
      {
        title: "Frontend Stajyeri",
        slug: "frontend-stajyeri",
        company: "PixelWorks",
        description:
          "Tasarim sistemindeki bilesenleri React ve TypeScript ile uygulayin. Staj boyunca erisilebilirlik, responsive tasarim ve temel arayuz testleri konularinda deneyim kazanin.",
        location: "İzmir",
        employmentType: "internship",
        requiredSkills: ["HTML", "CSS", "JavaScript", "React"],
        skills: ["HTML", "CSS", "JavaScript", "React"],
        isEasyApply: true
      },
      {
        title: "Freelance React Arayüz Geliştiricisi",
        slug: "freelance-react-arayuz-gelistiricisi",
        company: "Open Source Studio",
        description:
          "Acik kaynakli bir etkinlik yonetim paneli icin 6 haftalik sozlesmeli React arayuz isi. Figma tasarimlarini responsive ekranlara donusturun ve teslimden once temel testleri ekleyin.",
        location: "Uzaktan",
        employmentType: "freelance",
        requiredSkills: ["React", "TypeScript", "CSS", "Git"],
        skills: ["React", "TypeScript", "CSS", "Git"],
        isEasyApply: true
      },
      {
        title: "Platform Yazılım Mühendisi",
        slug: "platform-yazilim-muhendisi",
        company: "Northstar Cloud",
        description:
          "Gelisim ekiplerinin kullandigi ic platformu ve servis sablonlarini gelistirin. Go, Kubernetes ve dagitik sistemler uzerinde calisarak yeni servislerin guvenli yayina alinmasini kolaylastirin.",
        location: "Ankara",
        employmentType: "full-time",
        requiredSkills: ["Go", "Kubernetes", "gRPC", "PostgreSQL", "Observability"],
        skills: ["Go", "Kubernetes", "gRPC", "PostgreSQL"],
        isEasyApply: true
      },
      {
        title: "Backend Yazılım Mühendisi",
        slug: "backend-yazilim-muhendisi",
        company: "AtlasPay",
        description:
          "Abonelik odemeleri ve faturalama servislerinde idempotent API'ler gelistirin. Java veya Kotlin, PostgreSQL, mesaj kuyruklari ve dagitik islem desenleriyle calisin.",
        location: "İstanbul",
        employmentType: "full-time",
        requiredSkills: ["Java", "Spring Boot", "PostgreSQL", "Kafka", "REST API"],
        skills: ["Java", "Spring Boot", "PostgreSQL", "Kafka"],
        isEasyApply: true
      },
      {
        title: "Unity Oyun Geliştiricisi",
        slug: "unity-oyun-gelistiricisi",
        company: "PixelPlay Games",
        description:
          "Mobil bulmaca oyununun oyun ici sistemlerini Unity ve C# ile gelistirin. Takimla birlikte performans, analitik eventleri ve canli icerik yayinlarini iyilestirin.",
        location: "İzmir",
        employmentType: "full-time",
        requiredSkills: ["C#", "Unity", "Mobile Optimization", "Git"],
        skills: ["C#", "Unity", "Game Development"],
        isEasyApply: true
      }
    ]);

    const careerMap = Object.fromEntries(
      careers.map((career) => [career.slug, career._id])
    );

    const events = await Event.insertMany([
      {
        careerId: careerMap["backend-gelistirici"],
        title: "Node.js REST API Labı",
        description:
          "Express ve Mongoose ile CRUD, sayfalama, veri dogrulama ve hata yonetimi iceren bir REST API gelistirin. Oturumda test yazimi ve MongoDB indeksleri de uygulamali ele alinacak.",
        eventType: "Lab",
        startDate: new Date("2026-12-05T18:30:00+03:00"),
        endDate: new Date("2026-12-05T21:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/nodejs-rest-api-lab",
        isOnline: true
      },
      {
        careerId: careerMap["backend-gelistirici"],
        title: "API Güvenliği ve Tehdit Modelleme Atölyesi",
        description:
          "JWT oturumlari, yetkilendirme kontrolleri, rate limiting ve OWASP API risklerini ornek bir servis uzerinde inceleyin; sonunda kucuk bir tehdit modelleme calismasi yapin.",
        eventType: "Atölye",
        startDate: new Date("2026-12-12T13:00:00+03:00"),
        endDate: new Date("2026-12-12T16:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/api-guvenligi",
        isOnline: false
      },
      {
        careerId: careerMap["frontend-erisebilirlik-gelistirici"],
        title: "Erişilebilir React Arayüz Laboratuvarı",
        description:
          "Semantik HTML, klavye navigasyonu, odak yonetimi ve ARIA ile erisilebilir React bilesenleri gelistirin. Otomatik axe taramasini manuel ekran okuyucu kontroluyle tamamlayin.",
        eventType: "Atölye",
        startDate: new Date("2026-12-06T10:00:00+03:00"),
        endDate: new Date("2026-12-06T13:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/react-erisebilirlik-lab",
        isOnline: true
      },
      {
        careerId: careerMap["frontend-erisebilirlik-gelistirici"],
        title: "WCAG Tarama ve Otomatik Test Maratonu",
        description:
          "Ornek bir urun akisini axe, Lighthouse ve klavye kontrolleriyle tarayin; bulgulari onceliklendirin ve bir erisilebilirlik regresyon testi ekleyin.",
        eventType: "Kod Etkinliği",
        startDate: new Date("2026-12-19T09:30:00+03:00"),
        endDate: new Date("2026-12-19T12:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/wcag-tarama-maratonu",
        isOnline: false
      },
      {
        careerId: careerMap["gomulu-sistemler-iot-muhendisi"],
        title: "ESP32 ile Sensör ve MQTT Labı",
        description:
          "ESP32 uzerinde sicaklik sensorunden veri okuyun, MQTT ile broker'a yayinlayin ve kopan baglantilar icin yeniden deneme davranisini birlikte test edin.",
        eventType: "Lab",
        startDate: new Date("2026-12-07T14:00:00+03:00"),
        endDate: new Date("2026-12-07T18:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/esp32-mqtt-lab",
        isOnline: false
      },
      {
        careerId: careerMap["gomulu-sistemler-iot-muhendisi"],
        title: "STM32 Düşük Güçlü Cihaz Prototipi",
        description:
          "FreeRTOS, uyku modlari ve DMA kullanarak pille calisan sensor dugumu prototipi olusturun; guc tuketimini ve sensor okuma araligini karsilastirin.",
        eventType: "Kod Etkinliği",
        startDate: new Date("2026-12-20T10:00:00+03:00"),
        endDate: new Date("2026-12-20T15:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/stm32-dusuk-guc",
        isOnline: false
      },
      {
        careerId: careerMap["full-stack-typescript-gelistirici"],
        title: "Kodetrix Ürün Hackathonu",
        description:
          "Kucuk takimlarla iki gun icinde kullanici kaydi, ilan arama veya basvuru takibi gibi gercek bir urun sorununa calisan prototipler gelistirin. Mentor gorusmeleri ve final sunumlari programa dahildir.",
        eventType: "Hackathon",
        startDate: new Date("2026-12-13T09:00:00+03:00"),
        endDate: new Date("2026-12-14T18:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/urun-hackathonu",
        isOnline: false
      },
      {
        careerId: careerMap["freelance-react-arayuz-gelistiricisi"],
        title: "Açık Kaynak Katkı Günü",
        description:
          "Katilimcilar mentorlerle birlikte uygun issue secer, fork ve pull request akislarini uygular, dokumantasyon veya test katkisi gonderir. Yeni baslayanlar icin ilk katkida destek masasi bulunur.",
        eventType: "Open Source",
        startDate: new Date("2026-12-09T10:00:00+03:00"),
        endDate: new Date("2026-12-09T17:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/acik-kaynak-katki-gunu",
        isOnline: true
      },
      {
        careerId: careerMap["backend-gelistirici"],
        title: "Backend Mimari ve Sistem Tasarımı Atölyesi",
        description:
          "Bir ilan ve basvuru platformu ornegi uzerinden servis sinirlari, MongoDB veri modeli, cache stratejileri ve kuyruk kullaniminin art artilarini kucuk gruplarda tasarlayin.",
        eventType: "Atölye",
        startDate: new Date("2026-12-16T18:30:00+03:00"),
        endDate: new Date("2026-12-16T21:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/backend-mimari-atolyesi",
        isOnline: true
      },
      {
        careerId: careerMap["backend-yazilim-muhendisi"],
        title: "Algoritma ve Veri Yapıları Yarışması",
        description:
          "Farkli zorluk seviyelerindeki algoritma sorularini bireysel olarak cozun. Yarisma sonunda cozum yaklasimlari, karmasiklik analizi ve temiz kod uzerine acik oturum yapilacak.",
        eventType: "Yarışma",
        startDate: new Date("2026-12-22T13:00:00+03:00"),
        endDate: new Date("2026-12-22T17:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/algoritma-yarismasi",
        isOnline: true
      },
      {
        careerId: careerMap["yazilim-gelistirme-stajyeri"],
        title: "Kodetrix Yazılım Kariyer Zirvesi",
        description:
          "Yazilim ekiplerinden konusmacilar staj ve ilk is arayisi, portfolyo hazirlama, teknik mulakat ve ekip ici gelisim deneyimlerini paylasir. Programda soru-cevap ve kisa kariyer gorusmeleri bulunur.",
        eventType: "Kariyer Zirvesi",
        startDate: new Date("2027-01-10T10:00:00+03:00"),
        endDate: new Date("2027-01-10T16:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/yazilim-kariyer-zirvesi",
        isOnline: false
      },
      {
        careerId: careerMap["makine-ogrenmesi-muhendisi"],
        title: "Üretken Yapay Zekâ Prototip Sprinti",
        description:
          "Kucuk ekiplerle dokuman arama ve ozetleme kullanan bir LLM prototipi hazirlayin. Prompt degerlendirme, kaynak gosterimi, veri gizliligi ve basit kalite olcumleri sprint kapsamindadir.",
        eventType: "Hackathon",
        startDate: new Date("2027-01-16T09:30:00+03:00"),
        endDate: new Date("2027-01-16T18:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/yapay-zeka-sprinti",
        isOnline: true
      },
      {
        careerId: careerMap["devops-platform-muhendisi"],
        title: "Kubernetes ve CI/CD Uygulamalı Atölye",
        description:
          "Bir ornek servisi container haline getirip Kubernetes'e dagitin. Pipeline icinde test, imaj taramasi ve asamali yayina alma adimlarini kurarak geri alma senaryosunu deneyin.",
        eventType: "Atölye",
        startDate: new Date("2027-01-20T18:00:00+03:00"),
        endDate: new Date("2027-01-20T21:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/kubernetes-cicd-atolyesi",
        isOnline: true
      },
      {
        careerId: careerMap["siber-guvenlik-analisti"],
        title: "Güvenli Kodlama CTF Günü",
        description:
          "Web guvenligi ve guvenli kodlama temali kontrollu CTF gorevlerini takim halinde cozun. Etkinlik laboratuvar ortami ile sinirlidir; her gorev sonrasi savunma ve duzeltme yaklasimlari tartisilir.",
        eventType: "CTF",
        startDate: new Date("2027-01-24T10:00:00+03:00"),
        endDate: new Date("2027-01-24T17:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/guvenli-kodlama-ctf",
        isOnline: false
      },
      {
        careerId: careerMap["ios-mobil-uygulama-gelistiricisi"],
        title: "Mobil Uygulama Tasarım ve Geliştirme Sprinti",
        description:
          "Figma akisindan baslayarak SwiftUI ile erisilebilir bir mobil ekran prototipi gelistirin. API entegrasyonu, hata durumlari ve cihaz uzerinde test adimlari mentorlerle ele alinacak.",
        eventType: "Sprint",
        startDate: new Date("2027-01-27T18:00:00+03:00"),
        endDate: new Date("2027-01-27T21:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/mobil-uygulama-sprinti",
        isOnline: true
      },
      {
        careerId: careerMap["veri-muhendisi"],
        title: "Modern Veri Boru Hatları Laboratuvarı",
        description:
          "Ornek satis verisini Airflow ve dbt ile temizleyip analitik tabloya tasiyin. Veri kalitesi kontrolleri, tekrar calistirma ve pipeline gozlemlenebilirligini birlikte kurun.",
        eventType: "Lab",
        startDate: new Date("2027-02-03T18:30:00+03:00"),
        endDate: new Date("2027-02-03T21:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/veri-boru-hatlari-labi",
        isOnline: true
      },
      {
        careerId: careerMap["qa-otomasyon-gelistiricisi"],
        title: "Web Test Otomasyonu ve Kalite Günü",
        description:
          "Playwright ile kritik kullanici akislarini test edin, kararsiz testleri ayiklayin ve raporlari CI pipeline'ina ekleyin. Test piramidi ve kalite metrikleri uzerine kisa oturumlar da yapilacak.",
        eventType: "Atölye",
        startDate: new Date("2027-02-07T10:00:00+03:00"),
        endDate: new Date("2027-02-07T16:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/web-test-otomasyonu",
        isOnline: false
      }
    ]);

    console.log(`${careers.length} iş/staj ilanı ve ${events.length} yazılım etkinliği eklendi.`);
  } finally {
    await mongoose.disconnect();
  }
}

seed().catch(async (error) => {
  console.error(error.message);
  process.exit(1);
});
