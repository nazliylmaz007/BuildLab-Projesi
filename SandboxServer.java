import com.sun.net.httpserver.HttpServer;
import com.sun.net.httpserver.HttpExchange;
import java.io.*;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

public class SandboxServer {
    public static void main(String[] args) throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress(8080), 0);
        
        server.createContext("/run", (HttpExchange exchange) -> {
            exchange.getResponseHeaders().add("Access-Control-Allow-Origin", "*");
            exchange.getResponseHeaders().add("Access-Control-Allow-Methods", "POST, OPTIONS");
            exchange.getResponseHeaders().add("Access-Control-Allow-Headers", "Content-Type");

            if ("OPTIONS".equalsIgnoreCase(exchange.getRequestMethod())) {
                exchange.sendResponseHeaders(204, -1);
                return;
            }

            if (!"POST".equalsIgnoreCase(exchange.getRequestMethod())) {
                sendResponse(exchange, 405, "{\"error\":\"Sadece POST desteklenir\"}");
                return;
            }

            String body = new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
            String userCode = extractJsonValue(body, "code");
            String activityId = extractJsonValue(body, "activityId");

            Path tempDir = Files.createTempDirectory("sandbox_" + UUID.randomUUID());
            try {
                Path sourceFile = tempDir.resolve("Main.java");
                Files.writeString(sourceFile, userCode, StandardCharsets.UTF_8);

                ProcessBuilder compilePb = new ProcessBuilder("javac", "Main.java");
                compilePb.directory(tempDir.toFile());
                Process compileProc = compilePb.start();
                boolean compiledInTime = compileProc.waitFor(5, TimeUnit.SECONDS);

                if (!compiledInTime) {
                    compileProc.destroyForcibly();
                    sendResponse(exchange, 200, jsonResult(false, "", "Derleme zaman asimina ugradi (5 sn).", activityId));
                    return;
                }

                if (compileProc.exitValue() != 0) {
                    String err = new String(compileProc.getErrorStream().readAllBytes(), StandardCharsets.UTF_8);
                    sendResponse(exchange, 200, jsonResult(false, "", err, activityId));
                    return;
                }

                ProcessBuilder runPb = new ProcessBuilder("java", "-Xmx64m", "Main");
                runPb.directory(tempDir.toFile());
                Process runProc = runPb.start();
                boolean finishedInTime = runProc.waitFor(3, TimeUnit.SECONDS);

                if (!finishedInTime) {
                    runProc.destroyForcibly();
                    sendResponse(exchange, 200, jsonResult(false, "", "Guvenlik Uyarisi: Sonsuz dongu veya zaman asimi (3 sn siniri asildi).", activityId));
                    return;
                }

                String stdout = new String(runProc.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
                String stderr = new String(runProc.getErrorStream().readAllBytes(), StandardCharsets.UTF_8);
                boolean success = (runProc.exitValue() == 0);

                sendResponse(exchange, 200, jsonResult(success, stdout, stderr, activityId));
            } catch (Exception e) {
                sendResponse(exchange, 500, jsonResult(false, "", "Sunucu Hatasi: " + e.getMessage(), activityId));
            } finally {
                Files.walk(tempDir)
                     .sorted((a, b) -> b.compareTo(a))
                     .forEach(p -> { try { Files.deleteIfExists(p); } catch (Exception ignored) {} });
            }
        });

        server.setExecutor(null);
        server.start();
        System.out.println("Sandbox Motoru Hazir! Port: 8080 | Etkinlik: backend-java-age-001");
    }

    private static void sendResponse(HttpExchange ex, int status, String json) throws IOException {
        byte[] bytes = json.getBytes(StandardCharsets.UTF_8);
        ex.getResponseHeaders().set("Content-Type", "application/json; charset=UTF-8");
        ex.sendResponseHeaders(status, bytes.length);
        try (OutputStream os = ex.getResponseBody()) {
            os.write(bytes);
        }
    }

    private static String extractJsonValue(String json, String key) {
        String search = "\"" + key + "\"";
        int idx = json.indexOf(search);
        if (idx == -1) return "";
        int colon = json.indexOf(":", idx);
        int startQuote = json.indexOf("\"", colon + 1);
        StringBuilder sb = new StringBuilder();
        boolean escape = false;
        for (int i = startQuote + 1; i < json.length(); i++) {
            char c = json.charAt(i);
            if (escape) {
                if (c == 'n') sb.append('\n');
                else if (c == 'r') sb.append('\r');
                else if (c == 't') sb.append('\t');
                else sb.append(c);
                escape = false;
            } else if (c == '\\') {
                escape = true;
            } else if (c == '"') {
                break;
            } else {
                sb.append(c);
            }
        }
        return sb.toString();
    }

    private static String jsonResult(boolean success, String output, String error, String activityId) {
        return String.format(
            "{\"success\":%b,\"activityId\":\"%s\",\"output\":\"%s\",\"error\":\"%s\"}",
            success,
            escapeJson(activityId),
            escapeJson(output),
            escapeJson(error)
        );
    }

    private static String escapeJson(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\")
                .replace("\"", "\\\"")
                .replace("\n", "\\n")
                .replace("\r", "\\r")
                .replace("\t", "\\t");
    }
}