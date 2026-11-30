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
        company: "Kodetrix",
        description:
          "Olceklenebilir API'ler, veritabani katmanlari ve guvenli sunucu uygulamalari gelistirir.",
        skills: [
          "Node.js",
          "Express",
          "MongoDB",
          "REST API",
          "Redis",
          "Docker"
        ],
        roadmap: [
          "JavaScript ve Node.js temelleri",
          "Express ile web sunucusu",
          "REST ve veri modelleme",
          "Kimlik dogrulama ve yetkilendirme",
          "Test, Docker ve production yayini"
        ],
        icon: "server"
      },
      {
        title: "Frontend & Erişilebilirlik Geliştirici",
        slug: "frontend-erisebilirlik-gelistirici",
        company: "Kodetrix",
        description:
          "Kullanici odakli, performansli ve WCAG standartlarina uygun arayuzler tasarlar.",
        skills: [
          "HTML",
          "CSS",
          "JavaScript",
          "React",
          "TypeScript",
          "WCAG",
          "Erişilebilirlik"
        ],
        roadmap: [
          "Semantik HTML ve CSS",
          "JavaScript ve DOM",
          "React ve durum yonetimi",
          "Klavye navigasyonu ve ARIA",
          "Performans, test ve tasarim sistemleri"
        ],
        icon: "accessibility"
      },
      {
        title: "Gömülü Sistemler & IoT Mühendisi",
        slug: "gomulu-sistemler-iot-muhendisi",
        company: "Kodetrix",
        description:
          "Mikrodenetleyiciler, sensorler ve haberlesme protokolleriyle akilli donanim sistemleri gelistirir.",
        skills: [
          "C",
          "C++",
          "ESP32",
          "STM32",
          "MQTT",
          "Sensörler",
          "Kisiye ozel devre tasarimi"
        ],
        roadmap: [
          "Dijital elektronik temelleri",
          "C/C++ ve mikrodenetleyici programlama",
          "Sensorler ve donatim arabirimleri",
          "MQTT ve IoT protokolleri",
          "Guc optimizasyonu ve prototip uretimi"
        ],
        icon: "memory"
      }
    ]);

    const careerMap = Object.fromEntries(
      careers.map((career) => [career.slug, career._id])
    );

    await Event.insertMany([
      {
        careerId: careerMap["backend-gelistirici"],
        title: "Node.js REST API Labı",
        description:
          "Express, Mongoose ve MongoDB Atlas kullanarak CRUD, paginasyon ve hata yonetimi iceren bir API labı.",
        eventType: "Lab",
        startDate: new Date("2026-12-05T18:30:00+03:00"),
        endDate: new Date("2026-12-05T21:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/nodejs-rest-api-lab",
        isOnline: true
      },
      {
        careerId: careerMap["backend-gelistirici"],
        title: "API Güvenliği Kod Koçu Oturumu",
        description:
          "JWT kimlik dogrulama, rol tabanli yetkilendirme, rate limiting ve OWASP API riskleri uygulamali incelenir.",
        eventType: "Kod Etkinliği",
        startDate: new Date("2026-12-12T13:00:00+03:00"),
        endDate: new Date("2026-12-12T16:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/api-guvenligi",
        isOnline: false
      },
      {
        careerId: careerMap["frontend-erisebilirlik-gelistirici"],
        title: "Erişilebilir React Arayüz Laboratuvarı",
        description:
          "Semantik HTML, klavye ile gezinme, odak yonetimi ve ARIA kullanarak erisebilir bir bilesik gelistirin.",
        eventType: "Lab",
        startDate: new Date("2026-12-06T10:00:00+03:00"),
        endDate: new Date("2026-12-06T13:30:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/react-erisebilirlik-lab",
        isOnline: true
      },
      {
        careerId: careerMap["frontend-erisebilirlik-gelistirici"],
        title: "WCAG Tarama ve Otomatik Test Maratonu",
        description:
          "Gercek bir arayuz uzerinde axe, Lighthouse ve manuel ekran okuyucu kontrollerini calistiran kod etkinligi.",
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
          "ESP32 uzerinde sicaklik sensorunden veri okuyup MQTT broker'a yayinlayan IoT sistemi kurun.",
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
          "FreeRTOS, sleep modlari ve DMA kullanarak pille calisan dusuk guclu bir sensor dugumu tasarlayin.",
        eventType: "Kod Etkinliği",
        startDate: new Date("2026-12-20T10:00:00+03:00"),
        endDate: new Date("2026-12-20T15:00:00+03:00"),
        registrationUrl: "https://kodetrix.example/events/stm32-dusuk-guc",
        isOnline: false
      }
    ]);

    console.log("3 kariyer alani ve 6 etkinlik eklendi.");
  } finally {
    await mongoose.disconnect();
  }
}

seed().catch(async (error) => {
  console.error(error.message);
  process.exit(1);
});
