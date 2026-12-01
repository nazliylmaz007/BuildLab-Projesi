# Java Güvenli Kod Çalıştırma Motoru (Sandbox Prototipi)

## Nasıl Çalıştırılır?
1. Terminalde java SandboxServer.java komutu ile 8080 portunda sunucuyu başlatın.
2. index.html dosyasını tarayıcıda açın ve "Kodu Çalıştır" butonuna basın.

## Frontend - Backend Bağlantı Özeti
- *Endpoint:* POST http://localhost:8080/run
- *Etkinlik / Dil:* Java (backend-java-age-001)
- *Limitler:* Derleme maks. 5 sn, Çalışma maks. 3 sn, Bellek maks. 64 MB (-Xmx64m).
- *İstek (Request JSON):* {"activityId": "backend-java-age-001", "code": "..."}
- *Yanıt (Response JSON):* {"success": true, "activityId": "...", "output": "...", "error": ""}

## Bilinen Eksikler
- Docker/konteyner seviyesinde işletim sistemi izolasyonu henüz eklenmedi (geçici klasör izolasyonu kullanılıyor).
- Çalıştırılan kodun internet/ağ erişimini engelleyen kısıtlama henüz yok.
- Aynı anda tek istek işleniyor (çoklu kullanıcı kuyruğu yok).
- Kullanıcıdan Scanner ile etkileşimli girdi alma desteği bulunmuyor.
-