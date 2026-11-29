const careerData = {
  // Ekran durumunu test etmek için değiştirebilirsin:
  // "content" | "loading" | "empty" | "error"
  status: "content",

  roleTitle: "Backend Developer",
  description:
    "Sunucu tarafı mantığını, API'leri, veritabanı işlemlerini ve güvenli servis mimarilerini kuran uzmanlık alanıdır.",
  tasks: [
    "RESTful API uçları (endpoint) tasarlamak ve geliştirmek",
    "Veritabanı şemalarını oluşturmak ve sorguları optimize etmek",
    "Kimlik doğrulama, yetkilendirme ve hata yönetimini kurgulamak"
  ],
  skills: [
    "Java",
    "Spring Boot / Node.js",
    "SQL & Veritabanı",
    "REST API",
    "Git"
  ],
  challenge: {
    instruction:
      "Aşağıdaki örnek kodda doğum yılından yaş hesaplanıyor. Kodu incele ve 'ÇALIŞTIR' butonuna basarak geçici örnek çıktıyı gör.",
    starterCode: `public class Main {
  public static void main(String[] args) {
    int dogumYili = 2010;
    int yas = 2026 - dogumYili;
    System.out.println(yas);
  }
}`,
    mockOutput: "Çıktı: 16\nKod Başarıyla Çalıştı (Geçici Örnek Sonuç)"
  }
};