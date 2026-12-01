# Frontend Teslim Notu (Kariyer Sayfası ve Kod Etkinliği)

## 1. Backend Veri İhtiyacı
Sayfa açıldığında kariyer bilgilerini ve başlangıç kodunu dinamik olarak çekebilmek için `GET /api/careers/:slug` (örneğin `backend-developer`) endpoint'inden aşağıdaki JSON formatında veri beklenmektedir:
- `title`: Kariyer başlığı (Örn: "Backend Developer")
- `description`: Kariyer açıklaması
- `responsibilities`: Görevler listesi (Dizi)
- `skills`: Beceriler listesi (Dizi)
- `task`: Kod etkinliği yönergesi, dil bilgisi (`Java`) ve başlangıç kodu (`starterCode`)

## 2. Kod Çalıştırma Servisi İhtiyacı
Kullanıcı "Çalıştır" düğmesine bastığında yazılan kodu çalıştırmak için `POST /api/code/run` endpoint'ine `language` ve `code` alanları gönderilecektir. Servisin yanıt olarak `output` (çıktı metni) veya hata durumunda `error` mesajı döndürmesi beklenmektedir.
