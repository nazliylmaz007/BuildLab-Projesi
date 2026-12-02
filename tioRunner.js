const { deflateRawSync } = require("node:zlib");

const TIO_ORIGIN = "https://tio.run";
const TIO_EXECUTE_URL = `${TIO_ORIGIN}/cgi-bin/run/api/no-cache/`;
const MAX_CODE_LENGTH = 30000;
const MAX_OUTPUT_LENGTH = 20000;

let languageCache = [];
let languageCacheUntil = 0;

const languageChoices = [
  { ids: ["java-openjdk"], name: "Java" },
  { ids: ["javascript-node"], name: "JavaScript" },
  { ids: ["python3"], name: "Python" },
];

async function getLanguages() {
  if (Date.now() < languageCacheUntil && languageCache.length) return languageCache;
  const response = await fetch(`${TIO_ORIGIN}/languages.json`, {
    signal: AbortSignal.timeout(12000),
    headers: { Accept: "application/json" },
  });
  if (!response.ok) throw new Error("Kod dili listesi şu anda alınamadı.");
  const source = await response.json();
  const executableLanguages = languageChoices.flatMap((choice) => {
    const id = choice.ids.find((candidate) => source[candidate]?.categories?.includes("practical"));
    return id ? [{ id, name: choice.name }] : [];
  });
  languageCache = [
    ...executableLanguages.slice(0, 2),
    { id: "css", name: "CSS" },
    ...executableLanguages.slice(2),
  ];
  languageCacheUntil = Date.now() + 12 * 60 * 60 * 1000;
  return languageCache;
}

function makeValueCommand(name, values) {
  const items = Array.isArray(values) ? values : [values];
  return Buffer.concat([
    Buffer.from(`V${name}\0${items.length}\0`, "utf8"),
    ...items.flatMap((item) => [Buffer.from(String(item), "utf8"), Buffer.from([0])]),
  ]);
}

function makeFileCommand(name, contents) {
  const bytes = Buffer.from(contents, "utf8");
  return Buffer.concat([
    Buffer.from(`F${name}\0${bytes.length}\0`, "utf8"),
    bytes,
  ]);
}

function splitByDelimiter(buffer, delimiter) {
  const parts = [];
  let start = 0;
  let offset;
  while ((offset = buffer.indexOf(delimiter, start)) !== -1) {
    parts.push(buffer.subarray(start, offset));
    start = offset + delimiter.length;
  }
  parts.push(buffer.subarray(start));
  return parts;
}

async function runCode({ language, code, stdin = "" }) {
  if (typeof language !== "string" || typeof code !== "string" || !code.trim()) {
    throw new Error("Bir dil seç ve kodunu yaz.");
  }
  if (code.length > MAX_CODE_LENGTH) {
    throw new Error(`Kod en fazla ${MAX_CODE_LENGTH} karakter olabilir.`);
  }
  if (typeof stdin !== "string" || stdin.length > 10000) {
    throw new Error("Girdi alanı en fazla 10.000 karakter olabilir.");
  }
  if (language === "css") {
    return {
      success: false,
      output: "",
      error: "CSS sayfaların görünümünü belirler; konsola metin yazdırmaz. Bu çalışma alanı CSS önizlemesi göstermiyor.",
    };
  }
  const languages = await getLanguages();
  if (!languages.some((item) => item.id === language)) {
    throw new Error("Seçilen dil şu anda çalıştırma hizmetinde bulunmuyor.");
  }

  const request = Buffer.concat([
    makeValueCommand("lang", language),
    makeFileCommand(".code.tio", code),
    makeFileCommand(".input.tio", stdin),
    Buffer.from("RC", "utf8"),
  ]);

  const response = await fetch(TIO_EXECUTE_URL, {
    method: "POST",
    headers: {
      Accept: "application/octet-stream",
      "Content-Type": "application/octet-stream",
    },
    body: deflateRawSync(request, { level: 9 }),
    signal: AbortSignal.timeout(70000),
  });
  if (!response.ok) {
    const message = (await response.text()).slice(0, 1200);
    throw new Error(message || "Kod çalıştırma hizmeti şu anda yanıt vermiyor.");
  }

  const raw = Buffer.from(await response.arrayBuffer());
  if (raw.length < 16) throw new Error("Kod hizmetinden geçersiz yanıt geldi.");
  const delimiter = raw.subarray(0, 16);
  const sections = splitByDelimiter(raw.subarray(16), delimiter);
  const output = sections[0]?.toString("utf8") ?? "";
  const diagnostics = sections[1]?.toString("utf8") ?? "";
  const sharedWarnings = sections[2]?.toString("utf8") ?? "";
  const combined = [output, diagnostics, sharedWarnings].filter(Boolean).join("\n");
  const success = !diagnostics.trim() && !sharedWarnings.trim();
  return {
    output: (combined || "Program çalıştı; ekrana yazdırılacak bir çıktı üretmedi.").slice(0, MAX_OUTPUT_LENGTH),
    success,
    error: success ? undefined : combined.slice(0, MAX_OUTPUT_LENGTH),
  };
}

module.exports = { getLanguages, runCode };
