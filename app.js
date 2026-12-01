const loadingEl = document.getElementById("loading-state");
const emptyEl = document.getElementById("empty-state");
const errorEl = document.getElementById("error-state");
const contentEl = document.getElementById("content-state");

const roleTitleEl = document.getElementById("role-title");
const roleDescriptionEl = document.getElementById("role-description");
const tasksListEl = document.getElementById("tasks-list");
const skillsListEl = document.getElementById("skills-list");

const instructionEl = document.getElementById("challenge-instruction");
const editorEl = document.getElementById("code-editor");
const runBtnEl = document.getElementById("run-btn");
const resultOutputEl = document.getElementById("result-output");

function setScreenState(state) {
  loadingEl.classList.add("hidden");
  emptyEl.classList.add("hidden");
  errorEl.classList.add("hidden");
  contentEl.classList.add("hidden");

  if (state === "loading") loadingEl.classList.remove("hidden");
  else if (state === "empty") emptyEl.classList.remove("hidden");
  else if (state === "error") errorEl.classList.remove("hidden");
  else if (state === "content") contentEl.classList.remove("hidden");
}

function renderCareerPage(data) {
  if (!data) {
    setScreenState("empty");
    return;
  }

  if (data.status && data.status !== "content") {
    setScreenState(data.status);
    return;
  }

  if (!data.roleTitle || !data.challenge) {
    setScreenState("empty");
    return;
  }

  roleTitleEl.textContent = data.roleTitle;
  roleDescriptionEl.textContent = data.description || "";

  tasksListEl.innerHTML = "";
  (data.tasks || []).forEach((task) => {
    const li = document.createElement("li");
    li.textContent = task;
    tasksListEl.appendChild(li);
  });

  skillsListEl.innerHTML = "";
  (data.skills || []).forEach((skill) => {
    const span = document.createElement("span");
    span.className = "tag";
    span.textContent = skill;
    skillsListEl.appendChild(span);
  });

  instructionEl.textContent = data.challenge.instruction || "";
  editorEl.value = data.challenge.starterCode || "";

  setScreenState("content");
}

runBtnEl.addEventListener("click", () => {
  resultOutputEl.textContent = "Çalıştırılıyor (geçici örnek çıktı hazırlanıyor)...";

  setTimeout(() => {
    const userCode = editorEl.value.trim();
    if (!userCode) {
      resultOutputEl.textContent = "Uyarı: Kod alanı boş, örnek çıktı yine de gösteriliyor:\n" + careerData.challenge.mockOutput;
      return;
    }
    resultOutputEl.textContent = careerData.challenge.mockOutput;
  }, 400);
});

try {
  renderCareerPage(careerData);
} catch (err) {
  setScreenState("error");
}