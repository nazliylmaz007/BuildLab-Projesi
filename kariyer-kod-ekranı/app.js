const loadingState = document.getElementById("loading-state");
const emptyState = document.getElementById("empty-state");
const errorState = document.getElementById("error-state");
const contentState = document.getElementById("content-state");

const roleTitleEl = document.getElementById("role-title");
const roleDescriptionEl = document.getElementById("role-description");
const tasksListEl = document.getElementById("tasks-list");
const skillsListEl = document.getElementById("skills-list");

const challengeInstructionEl = document.getElementById("challenge-instruction");
const langTagEl = document.getElementById("lang-tag");
const codeEditorEl = document.getElementById("code-editor");
const runBtnEl = document.getElementById("run-btn");
const resultOutputEl = document.getElementById("result-output");

function showState(state) {
  loadingState.classList.add("hidden");
  emptyState.classList.add("hidden");
  errorState.classList.add("hidden");
  contentState.classList.add("hidden");

  if (state === "loading") loadingState.classList.remove("hidden");
  if (state === "empty") emptyState.classList.remove("hidden");
  if (state === "error") errorState.classList.remove("hidden");
  if (state === "content") contentState.classList.remove("hidden");
}

function renderCareerPage(data) {
  roleTitleEl.textContent = data.roleTitle;
  roleDescriptionEl.textContent = data.roleDescription;

  tasksListEl.innerHTML = "";
  data.tasks.forEach((task) => {
    const li = document.createElement("li");
    li.textContent = task;
    tasksListEl.appendChild(li);
  });

  skillsListEl.innerHTML = "";
  data.skills.forEach((skill) => {
    const span = document.createElement("span");
    span.className = "tag";
    span.textContent = skill;
    skillsListEl.appendChild(span);
  });

  langTagEl.textContent = data.challenge.language;
  challengeInstructionEl.textContent = data.challenge.instruction;
  codeEditorEl.value = data.challenge.starterCode;
}

async function fetchCareerData() {
  showState("loading");

  try {
    await new Promise((resolve) => setTimeout(resolve, 300));

    const params = new URLSearchParams(window.location.search);
    const testState = params.get("state");

    if (testState === "error") {
      throw new Error("Sunucu bağlantı hatası simülasyonu");
    }

    if (testState === "empty" || typeof careerData === "undefined" || !careerData) {
      showState("empty");
      return;
    }

    renderCareerPage(careerData);
    showState("content");
  } catch (err) {
    console.error(err);
    showState("error");
  }
}

runBtnEl.addEventListener("click", () => {
  const userCode = codeEditorEl.value.trim();

  if (!userCode) {
    resultOutputEl.style.color = "#b91c1c";
    resultOutputEl.textContent = "Hata: Çalıştırılacak kod alanı boş bırakılamaz.";
    return;
  }

  resultOutputEl.style.color = "#065f46";
  resultOutputEl.textContent = "Kod çalıştırılıyor...";

  setTimeout(() => {
    resultOutputEl.textContent = careerData.challenge.mockOutput;
  }, 250);
});

fetchCareerData();