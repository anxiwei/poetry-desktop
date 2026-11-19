"use strict";

const gallery = document.querySelector("#scene-grid");
const dialog = document.querySelector("#scene-dialog");
const dialogTitle = document.querySelector("#dialog-title");
const dialogImage = document.querySelector("#dialog-image");
const dialogQuote = document.querySelector("#dialog-quote");
const dialogAuthor = document.querySelector("#dialog-author");
const toast = document.querySelector("#toast");
let currentScene = null;
let toastTimer;

function tell(message) {
  clearTimeout(toastTimer);
  toast.textContent = message;
  toast.classList.add("visible");
  toastTimer = setTimeout(() => toast.classList.remove("visible"), 3000);
}

function showScene(scene) {
  currentScene = scene;
  dialogTitle.textContent = `${scene.name} · ${scene.description}`;
  dialogImage.src = scene.image;
  dialogImage.alt = `${scene.name}画境，${scene.author}《${scene.title}》：${scene.quote}`;
  dialogQuote.textContent = scene.quote;
  dialogAuthor.textContent = `${scene.author} ·《${scene.title}》`;
  dialog.showModal();
  document.body.classList.add("dialog-open");
}

function makeCard(scene) {
  const card = document.createElement("button");
  card.className = "scene-card";
  card.type = "button";
  card.dataset.scene = scene.id;
  card.setAttribute("aria-label", `预览${scene.name}画境：${scene.description}`);
  const picture = document.createElement("span");
  picture.className = "scene-picture";
  const image = document.createElement("img");
  image.src = scene.image;
  image.alt = `${scene.name}：${scene.quote}`;
  image.width = 1600;
  image.height = 1000;
  image.loading = "lazy";
  image.decoding = "async";
  const open = document.createElement("span");
  open.className = "scene-open";
  open.textContent = "查看画境";
  picture.append(image, open);
  const heading = document.createElement("span");
  heading.className = "scene-card-heading";
  const swatch = document.createElement("span");
  swatch.className = "scene-swatch";
  swatch.style.backgroundColor = scene.color;
  swatch.setAttribute("aria-hidden", "true");
  const title = document.createElement("h3");
  title.textContent = scene.name;
  heading.append(swatch, title);
  const description = document.createElement("p");
  description.textContent = scene.description;
  card.append(picture, heading, description);
  card.addEventListener("click", () => showScene(scene));
  return card;
}

async function loadScenes() {
  try {
    const response = await fetch("assets/scenes.json");
    if (!response.ok) throw new Error(`Scenes: ${response.status}`);
    const scenes = await response.json();
    if (!Array.isArray(scenes) || scenes.length !== 8) throw new Error("Incomplete scene data");
    gallery.replaceChildren(...scenes.map(makeCard));
  } catch {
    const fallback = document.createElement("p");
    fallback.textContent = "画境预览暂时未能加载，请刷新重试。";
    gallery.replaceChildren(fallback);
  }
}

document.querySelector(".close-dialog").addEventListener("click", () => dialog.close());
dialog.addEventListener("close", () => document.body.classList.remove("dialog-open"));
dialog.addEventListener("click", event => {
  const bounds = dialog.getBoundingClientRect();
  if (event.target === dialog && (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom)) dialog.close();
});
document.querySelector("#copy-poem").addEventListener("click", async () => {
  if (!currentScene) return;
  const text = `${currentScene.quote}\n——${currentScene.author}《${currentScene.title}》`;
  try {
    await navigator.clipboard.writeText(text);
    tell("已复制这句诗");
  } catch {
    const selection = window.getSelection();
    const range = document.createRange();
    range.selectNodeContents(dialogQuote);
    selection.removeAllRanges();
    selection.addRange(range);
    tell("诗句已选中，可以手动复制");
  }
});

function revealInstallNote() {
  if (window.location.hash === "#install") document.querySelector("#install").open = true;
}

window.addEventListener("hashchange", revealInstallNote);
revealInstallNote();
loadScenes();
