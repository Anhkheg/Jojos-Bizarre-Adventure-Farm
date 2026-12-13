const BUILDERS = ["claude", "gpt", "gemini"];
const AGENTS = [...BUILDERS, "grok"];
const NAMES = { claude: "Claude", gpt: "ChatGPT", gemini: "Gemini", grok: "Grok" };
const MODE_AGENTS = {
  all: BUILDERS,
  claude: ["claude"],
  gpt: ["gpt"],
  gemini: ["gemini"],
};
const MODE_NAMES = { all: "All three", claude: "Claude", gpt: "ChatGPT", gemini: "Gemini" };
const HINTS = {
  all: "Claude builds first, then ChatGPT and Gemini finish and fix what is missing. Any that is not ready is skipped.",
  claude: "Claude builds the whole request: world, UI, and scripts.",
  gpt: "ChatGPT builds the whole request: world, UI, and scripts.",
  gemini: "Gemini builds the whole request: world, UI, and scripts.",
};
const PANEL_TEXT = {
  claude: { step: "01", role: "Builds", empty: "Claude's thinking and answer show up here." },
  gpt: { step: "02", role: "Builds", empty: "ChatGPT's thinking and answer show up here." },
  gemini: { step: "03", role: "Builds", empty: "Gemini's thinking and answer show up here." },
  grok: { step: "fix", role: "Troubleshooter", empty: "Grok shows up here only when something fails." },
};
const PLAN_NAMES = {
  pro: "Pro", max: "Max", plus: "Plus", team: "Team", enterprise: "Enterprise", free: "Free",
  business: "Business", edu: "Edu", "api key": "API key", "google account": "Google account", vertex: "Vertex AI",
};
const PHASES = {
  idle: "Idle",
  waiting: "Waiting",
  working: "Working",
  pushing: "Pushing",
  done: "Done",
  error: "Stopped",
  skipped: "Skipped",
};

const state = {
  images: [],
  status: null,
  mode: "all",
  userChoseMode: false,
  dismissedGate: false,
  view: "work",
  running: false,
  finished: false,
  grokUsed: false,
  relayAgent: "",
  limits: { claude: 200000, gpt: 272000, gemini: 1000000, grok: 200000 },
  models: {},
  usage: {},
  startedAt: {},
  ticking: {},
  abort: null,
};

const $ = (id) => document.getElementById(id);

function buildPanels() {
  const template = $("panel-template");
  const host = $("panels");
  for (const agent of AGENTS) {
    const node = template.content.firstElementChild.cloneNode(true);
    const text = PANEL_TEXT[agent];
    node.id = `panel-${agent}`;
    node.dataset.agent = agent;
    node.querySelector(".step").textContent = text.step;
    node.querySelector(".panel-name").textContent = NAMES[agent];
    node.querySelector(".panel-role").textContent = text.role;
    node.querySelector(".model").id = `${agent}-model`;
    node.querySelector(".phase-pill").id = `${agent}-phase`;
    node.querySelector(".usage-label").id = `${agent}-usage-label`;
    const track = node.querySelector(".usage .track");
    track.id = `${agent}-track`;
    track.setAttribute("aria-label", `${NAMES[agent]} context left`);
    track.querySelector(".fill").id = `${agent}-fill`;
    node.querySelector(".panel-body").id = `${agent}-body`;
    node.querySelector(".empty").id = `${agent}-empty`;
    node.querySelector(".empty .serif").textContent = text.empty;
    node.querySelector(".stream").id = `${agent}-stream`;
    node.querySelector(".think").id = `${agent}-think`;
    node.querySelector(".think-text").id = `${agent}-thinking`;
    node.querySelector(".elapsed").id = `${agent}-elapsed`;
    node.querySelector(".answer").id = `${agent}-answer-block`;
    node.querySelector(".answer-text").id = `${agent}-answer`;
    node.querySelector(".tools").id = `${agent}-tools`;
    node.querySelector(".log-text").id = `${agent}-log`;
    node.querySelector(".git-note").id = `${agent}-git`;
    if (agent === "grok") node.classList.add("is-fixer");
    host.append(node);
  }
}

function contextLeft(usage) {
  const limit = (usage && usage.limit) || 0;
  const total = usage ? usage.total : 0;
  if (!limit) return 100;
  const used = Math.min(100, (Math.max(0, total) / limit) * 100);
  return Math.max(0, Math.round(100 - used));
}

function setUsage(agent, usage) {
  state.usage[agent] = usage;
  const left = contextLeft(usage);
  for (const prefix of ["", "rail-"]) {
    const fill = $(`${prefix}${agent}-fill`);
    const label = $(`${prefix}${agent}-usage-label`) || $(`${prefix}${agent}-label`);
    if (!fill) continue;
    fill.style.width = `${left}%`;
    fill.classList.toggle("is-hot", left <= 15);
    fill.classList.toggle("is-warn", left > 15 && left <= 35);
    const track = fill.parentElement;
    if (track && track.getAttribute("role") === "progressbar") {
      track.setAttribute("aria-valuenow", String(left));
      track.setAttribute("aria-label", `${NAMES[agent]} context left`);
    }
    if (label) label.textContent = `${left}% left`;
  }
}

function modelLimit(agent) {
  const info = state.status && state.status.agents[agent];
  const chosen = state.models[agent];
  const entry = info && (info.models || []).find((model) => model.id === chosen);
  return (entry && entry.limit) || state.limits[agent];
}

function zeroUsage() {
  for (const agent of AGENTS) {
    setUsage(agent, { total: 0, limit: modelLimit(agent), estimated: false });
  }
}

function setProgress(value, label, busy) {
  const progress = $("progress");
  const fill = $("progress-fill");
  const track = $("progress-track");
  const pct = Math.max(0, Math.min(100, Math.round((value || 0) * 100)));
  progress.classList.toggle("is-busy", Boolean(busy));
  if (!busy) fill.style.width = `${pct}%`;
  track.setAttribute("aria-valuenow", String(pct));
  if (label) {
    $("progress-label").textContent = label;
    $("live").textContent = label;
  }
  $("progress-pct").textContent = busy ? "" : `${pct}%`;
}

function setActivity(text) {
  $("activity").textContent = text || "";
}

function mode() {
  const picked = document.querySelector('input[name="mode"]:checked');
  return picked ? picked.value : "all";
}

function ready(info) {
  return Boolean(info && info.installed && info.signedIn);
}

function needsSignIn(status) {
  if (!status) return true;
  return AGENTS.some((id) => {
    const info = status.agents[id];
    return info && info.installed && !info.signedIn && !info.unknown;
  });
}

function holdGate(status) {
  if (!status || status.phase !== "ready") return true;
  if (needsSignIn(status)) return true;
  return !state.dismissedGate;
}

function showWork() {
  state.view = "work";
  renderView();
}

function renderView() {
  const history = state.view === "history";
  $("work").hidden = history;
  $("history").hidden = !history;
  $("nav-work").classList.toggle("is-on", !history);
  $("nav-history").classList.toggle("is-on", history);
  $("nav-work").setAttribute("aria-pressed", String(!history));
  $("nav-history").setAttribute("aria-pressed", String(history));
  if (!history) {
    const gate = holdGate(state.status);
    $("gate").hidden = !gate;
    $("stage").hidden = gate;
  }
}

function planName(plan) {
  if (!plan) return "";
  return PLAN_NAMES[plan.toLowerCase()] || plan.charAt(0).toUpperCase() + plan.slice(1);
}

function applyModels(status) {
  for (const agent of BUILDERS) {
    const info = status.agents[agent];
    const select = $(`model-${agent}`);
    const plan = $(`${agent}-plan`);
    plan.textContent = info && info.plan ? planName(info.plan) : "";
    const models = (info && info.models) || [];
    if (!ready(info) || !models.length) {
      select.replaceChildren(new Option(info && !info.installed ? "Not installed" : info && !info.signedIn ? "Signed out" : "Checking", ""));
      select.disabled = true;
      continue;
    }
    const ids = models.map((model) => model.id);
    const saved = localStorage.getItem(`model-${agent}`);
    const chosen = ids.includes(state.models[agent]) ? state.models[agent]
      : ids.includes(saved) ? saved
      : ids.includes(info.defaultModel) ? info.defaultModel : ids[0];
    state.models[agent] = chosen;
    const current = Array.from(select.options).map((option) => option.value).join("|");
    if (current !== ids.join("|")) {
      select.replaceChildren(...models.map((model) => new Option(model.label, model.id)));
    }
    select.value = chosen;
    select.disabled = state.running;
    select.title = info.plan ? `Models on your ${planName(info.plan)} plan` : "Models for this account";
    if (!state.running && !state.finished) {
      setUsage(agent, { total: 0, limit: modelLimit(agent), estimated: false });
    }
  }
}

function applyModes(status) {
  const flags = {};
  for (const agent of BUILDERS) flags[agent] = ready(status.agents[agent]);
  flags.all = BUILDERS.some((agent) => flags[agent]);
  for (const input of document.querySelectorAll('input[name="mode"]')) {
    input.disabled = state.running || !flags[input.value];
  }
  if (!state.userChoseMode || !flags[state.mode]) {
    const input = document.querySelector('input[name="mode"][value="all"]');
    if (input && !input.disabled) input.checked = true;
    state.mode = mode();
  }
  updateHint();
}

function updateHint() {
  state.mode = mode();
  $("hint").textContent = HINTS[state.mode] || "";
  const status = state.status;
  for (const agent of AGENTS) {
    const panel = $(`panel-${agent}`);
    if (!panel) continue;
    let show = agent === "grok" ? state.grokUsed : MODE_AGENTS[state.mode].includes(agent);
    if (show && agent !== "grok" && state.mode === "all" && status && !ready(status.agents[agent]) && !state.running && !state.finished) {
      show = false;
    }
    if (agent === state.relayAgent) show = true;
    panel.hidden = !show;
  }
  const reason = blockReason();
  $("block-reason").hidden = !reason;
  $("block-reason").textContent = reason;
  $("run").disabled = state.running || Boolean(reason);
}

function blockReason() {
  if (state.running) return "";
  const status = state.status;
  if (!status || status.phase !== "ready") return "Still checking this PC.";
  const selected = MODE_AGENTS[mode()];
  const usable = selected.filter((agent) => ready(status.agents[agent]));
  if (!usable.length) {
    const info = status.agents[selected[0]];
    if (selected.length > 1) return "Install and sign in to Claude, ChatGPT, or Gemini first.";
    if (!info || !info.installed) return `${NAMES[selected[0]]} is not on this PC.`;
    if (info.unknown) return `Could not check ${NAMES[selected[0]]}. Press Check again.`;
    return `Sign in to ${NAMES[selected[0]]} before this run.`;
  }
  if (!status.place) return "Drop a .rbxl or .rbxlx file into this folder.";
  if (status.place.count > 1) return "Keep one place file in this folder. More than one is here.";
  if (status.studio && status.studio.mcp === false) return "Turn on Enable Studio as MCP server in Studio first.";
  if (status.git && status.git.installed && !status.git.ready) return "Add a Git name and email before this run.";
  return "";
}

function pillKind(info) {
  if (!info || info.detail === "Checking this PC") return "check";
  if (info.login === "running" || info.login === "queued") return "run";
  if (info.signedIn) return "in";
  if (info.installed) return "out";
  return "miss";
}

function pillText(info) {
  if (!info) return "Checking";
  if (info.login === "running") return "Signing in";
  if (info.login === "queued") return "Waiting";
  if (info.signedIn) return "Signed in";
  if (!info.installed) return "Not installed";
  if (info.unknown) return "Unknown";
  if (info.login === "failed") return "Try again";
  return "Signed out";
}

function gateDetail(info) {
  if (!info) return "";
  if (info.login === "running") {
    return "A sign-in window is open. Finish the browser page. If that window asks for a code, paste it there and press Enter.";
  }
  if (info.login === "queued") return "Waiting to sign in. Finish the window that is already open.";
  if (!info.installed) return info.hint || "Not on this PC.";
  if (info.unknown) return "Could not check sign-in. Check again, or sign in.";
  if (info.signedIn) {
    const plan = info.plan ? `${planName(info.plan)} plan` : "";
    return [info.account, plan].filter(Boolean).join(" · ") || "Ready on this PC";
  }
  return info.detail || "Installed, signed out";
}

function applyGate(status) {
  let blocked = false;
  for (const agent of AGENTS) {
    const info = status.agents[agent];
    const card = $(`gate-${agent}`);
    const pill = $(`gate-${agent}-pill`);
    const detail = $(`gate-${agent}-detail`);
    const button = $(`gate-${agent}-login`);
    pill.dataset.kind = pillKind(info);
    pill.textContent = pillText(info);
    detail.textContent = gateDetail(info);
    card.classList.toggle("is-active", Boolean(info && (info.login === "running" || info.login === "queued")));
    const canLogin = info && info.installed && !info.signedIn && !info.unknown && info.login !== "running" && info.login !== "queued";
    button.hidden = !canLogin;
    if (info && info.installed && !info.signedIn && !info.unknown) blocked = true;
  }
  const anyBuilder = BUILDERS.some((agent) => ready(status.agents[agent]));
  $("enter").disabled = blocked || !anyBuilder || status.phase !== "ready";
  if (blocked) {
    $("gate-title").textContent = "Sign in on this PC";
    $("gate-lede").textContent = "The dashboard looks for Claude, ChatGPT, Gemini, and Grok. A window opens only when a program is already installed and signed out.";
  } else if (anyBuilder && status.phase === "ready") {
    $("gate-title").textContent = "Ready on this PC";
    $("gate-lede").textContent = "Claude, ChatGPT, Gemini, and Grok were checked. Open the workspace to send a prompt.";
  }
}

function applyFixer(status) {
  const info = status.agents.grok;
  let text = "Grok · checking";
  if (info && info.detail !== "Checking this PC") {
    if (!info.installed) text = "Grok is not installed, so failures are only written down.";
    else if (!info.signedIn) text = "Grok is signed out, so failures are only written down.";
    else text = `Grok · ${info.defaultModel || "auto"} · ready to fix problems`;
  }
  $("grok-line").textContent = text;
  const problems = status.problems || { count: 0, latest: "" };
  $("problems-line").textContent = problems.count
    ? `${problems.count} problem report${problems.count === 1 ? "" : "s"}. Latest: ${problems.latest}`
    : "No problems so far";
}

function applyRojo(status) {
  const rojo = status.rojo || {};
  const on = Boolean(rojo.open && rojo.connected);
  for (const id of ["rojo-light", "rojo-pill-light"]) {
    $(id).dataset.on = String(on);
    $(id).title = on ? "Rojo plugin connected" : "Rojo plugin not connected";
  }
  const toggle = $("rojo-toggle");
  toggle.hidden = !rojo.installed;
  toggle.textContent = rojo.stopped ? "Start Rojo" : "Stop Rojo";
  toggle.dataset.action = rojo.stopped ? "start" : "stop";
  toggle.disabled = state.running || toggle.dataset.busy === "1";
  let line;
  if (!rojo.installed) line = "Rojo is not installed";
  else if (rojo.stopped && !rojo.open) line = "Rojo is stopped. It starts again when you send a prompt.";
  else if (rojo.open && on) line = `Rojo on port ${rojo.port}. The plugin is connected.`;
  else if (rojo.open) line = `Rojo on port ${rojo.port}. Connect the Rojo plugin to localhost:${rojo.port}.`;
  else if (rojo.error) line = rojo.error;
  else line = `Starting Rojo on port ${rojo.port}`;
  $("rojo-line").textContent = line;
  $("rojo-pill").textContent = rojo.open ? `Rojo ${rojo.port}` : "Rojo off";
  $("rojo-note").hidden = !rojo.note;
  $("rojo-note").textContent = rojo.note || "";
}

function applyStatus(status) {
  state.status = status;
  if (status.limits) state.limits = { ...state.limits, ...status.limits };
  const placeCount = status.place ? status.place.count || 1 : 0;
  const place = !status.place
    ? "No place file yet"
    : placeCount > 1
      ? `${placeCount} place files. Keep one.`
      : status.place.name;
  $("place-title").textContent = status.place && placeCount === 1
    ? status.place.name.replace(/\.(rbxlx|rbxl)$/i, "")
    : "Studio agents";
  $("place-line").textContent = place;
  const github = $("github");
  if (document.activeElement !== github) github.value = status.github || "";
  const windows = status.studio ? status.studio.windows : 0;
  let studioText = windows === 0 ? "Studio closed" : windows === 1 ? "Studio open" : `${windows} Studio windows`;
  if (status.studio && status.studio.mcp === false) studioText += " · MCP off";
  $("studio-line").textContent = studioText;
  $("studio-pill").textContent = studioText;
  applyRojo(status);
  const git = status.git || {};
  $("git-ready").hidden = !git.ready;
  $("git-form").hidden = Boolean(git.ready) || git.installed === false;
  if (git.ready) $("git-ready").textContent = `Commits as ${git.name} <${git.email}>`;
  if (git.installed === false) {
    $("git-ready").hidden = false;
    $("git-ready").textContent = "Git is not installed, so a run cannot push.";
  }
  if (!git.ready && document.activeElement !== $("git-name") && !$("git-name").value) $("git-name").value = git.name || "";
  if (!git.ready && document.activeElement !== $("git-email") && !$("git-email").value) $("git-email").value = git.email || "";
  applyModels(status);
  applyModes(status);
  applyGate(status);
  applyFixer(status);
  if (!state.running && !state.finished) {
    const busy = status.phase !== "ready" || AGENTS.some((id) => {
      const info = status.agents[id];
      return info && (info.login === "running" || info.login === "queued");
    });
    setProgress(0, status.banner || "Ready", busy);
  }
  renderView();
}

async function poll() {
  try {
    const response = await fetch("/api/status");
    if (!response.ok) return;
    applyStatus(await response.json());
  } catch (error) {
    if (!state.running) setProgress(0, "The dashboard lost its connection.", false);
  }
}

function resetPanel(agent) {
  $(`${agent}-thinking`).textContent = "";
  $(`${agent}-answer`).textContent = "";
  $(`${agent}-tools`).replaceChildren();
  $(`${agent}-git`).textContent = "";
  $(`${agent}-log`).textContent = "";
  $(`${agent}-log`).hidden = true;
  $(`${agent}-think`).hidden = true;
  $(`${agent}-answer-block`).hidden = true;
  $(`${agent}-empty`).hidden = false;
  $(`${agent}-stream`).hidden = true;
  $(`${agent}-elapsed`).textContent = "";
  $(`${agent}-model`).textContent = "";
  setPhase(agent, "idle");
  state.startedAt[agent] = 0;
  state.ticking[agent] = false;
}

function setPhase(agent, phase) {
  const pill = $(`${agent}-phase`);
  pill.textContent = PHASES[phase] || phase;
  pill.dataset.phase = phase;
  $(`panel-${agent}`).classList.toggle("is-active", phase === "working" || phase === "pushing");
  if (phase === "working") {
    if (!state.startedAt[agent]) state.startedAt[agent] = Date.now();
    state.ticking[agent] = true;
  }
  if (phase === "done" || phase === "error" || phase === "skipped") state.ticking[agent] = false;
  if (phase !== "idle") {
    $(`${agent}-empty`).hidden = true;
    $(`${agent}-stream`).hidden = false;
  }
}

function stick(element, write) {
  const near = element.scrollHeight - element.scrollTop - element.clientHeight < 80;
  write();
  if (near) element.scrollTop = element.scrollHeight;
}

function appendTool(agent, name, status) {
  const list = $(`${agent}-tools`);
  const last = list.lastElementChild;
  if (last && last.dataset.name === name) {
    last.dataset.status = status;
    last.textContent = `${name} · ${status === "done" ? "done" : "running"}`;
    return;
  }
  const item = document.createElement("li");
  item.dataset.name = name;
  item.dataset.status = status;
  item.textContent = `${name} · ${status === "done" ? "done" : "running"}`;
  list.appendChild(item);
}

function addNote(agent, text) {
  const note = $(`${agent}-git`);
  note.textContent = note.textContent ? `${note.textContent}\n${text}` : text;
}

function onEvent(event) {
  if (event.type === "progress") {
    state.finished = false;
    $("progress").classList.remove("is-error");
    setProgress(event.value, event.label, false);
    return;
  }
  if (event.type === "note") {
    setActivity(event.text);
    return;
  }
  if (event.type === "relay") {
    state.relayAgent = event.agent;
    updateHint();
    return;
  }
  if (event.type === "done") {
    state.settled = true;
    state.running = false;
    state.finished = true;
    $("stop").hidden = true;
    $("run").hidden = false;
    if (!event.ok) $("progress").classList.add("is-error");
    if (event.label) {
      $("progress-label").textContent = event.label;
      $("live").textContent = event.label;
    }
    if (event.ok) setProgress(1, event.label, false);
    const watched = new Set([...MODE_AGENTS[state.mode], "grok"]);
    if (state.relayAgent) watched.add(state.relayAgent);
    for (const agent of watched) {
      const phase = $(`${agent}-phase`).dataset.phase;
      if (!event.ok && (phase === "working" || phase === "waiting" || phase === "pushing")) setPhase(agent, "error");
    }
    for (const agent of BUILDERS) $(`model-${agent}`).disabled = !ready(state.status && state.status.agents[agent]);
    clearCurrentPrompt();
    updateHint();
    loadHistory();
    return;
  }
  const agent = event.agent;
  if (!agent || !$(`panel-${agent}`)) return;
  if (agent === "grok" && !state.grokUsed) {
    state.grokUsed = true;
    updateHint();
  }
  if (event.type === "handoff") {
    resetPanel(agent);
    if (event.text) addNote(agent, `Design notes for the builder:\n${event.text}`);
    setPhase(agent, "waiting");
    return;
  }
  if (event.type === "problem") {
    addNote("grok", `Problem report: ${event.file}`);
    setPhase("grok", $("grok-phase").dataset.phase === "idle" ? "waiting" : $("grok-phase").dataset.phase);
    return;
  }
  if (event.type === "phase") setPhase(agent, event.phase);
  if (event.type === "meta" && event.model) $(`${agent}-model`).textContent = `· ${event.model}`;
  if (event.type === "thinking" || event.type === "answer") {
    const pre = $(`${agent}-${event.type}`);
    if (event.mode === "replace") pre.textContent = event.text || "";
    else pre.textContent += event.text || "";
    if (event.type === "thinking") $(`${agent}-think`).hidden = !pre.textContent;
    if (event.type === "answer") $(`${agent}-answer-block`).hidden = !pre.textContent;
    $(`${agent}-empty`).hidden = true;
    $(`${agent}-stream`).hidden = false;
    stick($(`${agent}-body`), () => {});
  }
  if (event.type === "tool") appendTool(agent, event.name || "tool", event.status || "running");
  if (event.type === "log") {
    const log = $(`${agent}-log`);
    log.hidden = false;
    log.textContent += `${event.text || ""}\n`;
  }
  if (event.type === "git") {
    addNote(agent, event.text);
    setActivity(event.text);
  }
  if (event.type === "usage" && !event.estimated) setUsage(agent, event);
}

async function readStream(response) {
  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let buffer = "";
  while (true) {
    const step = await reader.read();
    if (step.done) break;
    buffer += decoder.decode(step.value, { stream: true });
    let split = buffer.indexOf("\n\n");
    while (split >= 0) {
      const chunk = buffer.slice(0, split);
      buffer = buffer.slice(split + 2);
      const data = chunk.split("\n").filter((line) => line.startsWith("data:")).map((line) => line.slice(5).trim()).join("\n");
      if (data) {
        try { onEvent(JSON.parse(data)); } catch (error) { /* ignore a partial event */ }
      }
      split = buffer.indexOf("\n\n");
    }
  }
}

function openViewer(image) {
  const viewer = $("viewer");
  const picture = $("viewer-image");
  picture.onload = () => {
    const maxW = window.innerWidth * 0.92;
    const maxH = window.innerHeight * 0.86;
    const fit = Math.min(maxW / picture.naturalWidth, maxH / picture.naturalHeight);
    picture.style.width = `${Math.round(picture.naturalWidth * fit)}px`;
    picture.style.height = `${Math.round(picture.naturalHeight * fit)}px`;
  };
  picture.alt = image.name || "Screenshot";
  picture.src = image.data;
  viewer.hidden = false;
}

function closeViewer() {
  const picture = $("viewer-image");
  $("viewer").hidden = true;
  picture.removeAttribute("src");
  picture.style.width = "";
  picture.style.height = "";
}

function fitPrompt() {
  const box = $("prompt");
  const stage = $("stage");
  box.style.height = "0px";
  const needed = Math.max(box.scrollHeight, 52);
  let height = needed;
  if (stage && !stage.hidden && stage.clientHeight > 0) {
    const composer = box.closest(".composer");
    const chrome = composer.offsetHeight - box.offsetHeight;
    let room = stage.clientHeight - chrome - 56 - 14;
    if (needed > room) room = stage.clientHeight - chrome - 8;
    if (room > 52) height = Math.min(needed, room);
    stage.classList.toggle("is-compact", needed > 96);
  }
  box.style.height = `${height}px`;
  box.style.overflowY = height < needed - 1 ? "auto" : "hidden";
}

function renderAttachments() {
  const box = $("attachments");
  box.replaceChildren();
  box.hidden = state.images.length === 0;
  for (const image of state.images) {
    const item = document.createElement("div");
    item.className = "attachment";
    const open = document.createElement("button");
    open.type = "button";
    open.className = "attachment-open";
    open.setAttribute("aria-label", `Open ${image.name || "screenshot"}`);
    const picture = document.createElement("img");
    picture.src = image.data;
    picture.alt = image.name || "Screenshot";
    open.append(picture);
    open.addEventListener("click", () => openViewer(image));
    const remove = document.createElement("button");
    remove.type = "button";
    remove.className = "attachment-remove";
    remove.textContent = "×";
    remove.setAttribute("aria-label", "Remove screenshot");
    remove.addEventListener("click", (event) => {
      event.stopPropagation();
      state.images = state.images.filter((entry) => entry.id !== image.id);
      renderAttachments();
    });
    item.append(open, remove);
    box.append(item);
  }
  fitPrompt();
}

function addImageFile(file) {
  if (!file || !String(file.type || "").startsWith("image/")) {
    setActivity("Paste a screenshot, or choose an image file.");
    return;
  }
  if (state.images.length >= 10) {
    setActivity("Ten screenshots is the limit.");
    return;
  }
  if (file.size > 6 * 1024 * 1024) {
    setActivity("Each screenshot has to be under 6 MB.");
    return;
  }
  const reader = new FileReader();
  reader.onload = () => {
    state.images.push({
      id: `${Date.now()}-${state.images.length}`,
      name: file.name || "screenshot.png",
      data: String(reader.result || ""),
    });
    renderAttachments();
    const count = state.images.length;
    setActivity(count === 1 ? "Screenshot attached." : `${count} screenshots attached.`);
  };
  reader.readAsDataURL(file);
}

function takeClipboardImages(items) {
  let found = false;
  for (const item of items) {
    if (!item.type || !item.type.startsWith("image/")) continue;
    const file = item.getAsFile();
    if (file) {
      addImageFile(file);
      found = true;
    }
  }
  return found;
}

async function pasteFromClipboard() {
  try {
    const items = await navigator.clipboard.read();
    let found = false;
    for (const item of items) {
      const type = item.types.find((name) => name.startsWith("image/"));
      if (!type) continue;
      const blob = await item.getType(type);
      addImageFile(new File([blob], "screenshot.png", { type }));
      found = true;
    }
    if (!found) setActivity("Copy a screenshot first, then paste it.");
  } catch (error) {
    setActivity("Copy a screenshot, click the dashboard, and press Ctrl+V.");
  }
}

function showCurrentPrompt(text, imageCount) {
  $("current-prompt-text").textContent = text;
  const note = $("current-prompt-note");
  note.hidden = !imageCount;
  note.textContent = imageCount === 1 ? "1 screenshot" : `${imageCount} screenshots`;
  $("current-prompt").hidden = false;
}

function clearCurrentPrompt() {
  $("current-prompt").hidden = true;
  $("current-prompt-text").textContent = "";
  $("current-prompt-note").hidden = true;
}

async function runPrompt() {
  const box = $("prompt");
  const text = box.value.trim();
  if (state.running) {
    setActivity("This prompt is still running. Leave the next one in the box and press Enter when it finishes.");
    return;
  }
  if (blockReason()) return;
  if (!text && state.images.length === 0) {
    setActivity("Write a prompt or paste a screenshot.");
    return;
  }
  const images = state.images.map((image) => ({ name: image.name, data: image.data }));
  const sentImages = state.images;
  const shown = text || "Use the attached screenshots as the reference.";
  showCurrentPrompt(shown, sentImages.length);
  box.value = "";
  state.images = [];
  renderAttachments();
  fitPrompt();
  state.running = true;
  state.finished = false;
  state.settled = false;
  state.grokUsed = false;
  state.relayAgent = "";
  state.mode = mode();
  $("progress").classList.remove("is-error");
  $("run").hidden = true;
  $("stop").hidden = false;
  setActivity("");
  setProgress(0.01, "Starting", false);
  zeroUsage();
  for (const agent of AGENTS) resetPanel(agent);
  for (const agent of BUILDERS) $(`model-${agent}`).disabled = true;
  updateHint();
  for (const agent of MODE_AGENTS[state.mode]) setPhase(agent, "waiting");
  const models = {};
  for (const agent of BUILDERS) if (state.models[agent]) models[agent] = state.models[agent];
  const controller = new AbortController();
  state.abort = controller;
  try {
    const response = await fetch("/api/run", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ prompt: text, mode: state.mode, images, models }),
      signal: controller.signal,
    });
    const type = response.headers.get("content-type") || "";
    if (!response.ok || !type.includes("text/event-stream")) {
      let message = "The prompt did not start.";
      try {
        const payload = await response.json();
        if (payload.error) message = payload.error;
      } catch (error) {
        message = await response.text();
      }
      clearCurrentPrompt();
      if (!box.value) box.value = text;
      if (!state.images.length) {
        state.images = sentImages;
        renderAttachments();
      }
      fitPrompt();
      onEvent({ type: "done", ok: false, label: message });
      return;
    }
    await readStream(response);
  } catch (error) {
    if (error.name !== "AbortError") onEvent({ type: "done", ok: false, label: "The dashboard lost the prompt stream." });
  } finally {
    await settleRun();
  }
}

async function settleRun() {
  if (!state.settled) {
    state.running = false;
    state.finished = true;
    $("stop").hidden = true;
    $("run").hidden = false;
    $("progress").classList.add("is-error");
    if ($("progress-label").textContent === "Starting") {
      $("progress-label").textContent = "Stopped before it finished.";
    }
    clearCurrentPrompt();
    updateHint();
  }
  await loadHistory();
  if (!state.settled) {
    await new Promise((resolve) => setTimeout(resolve, 800));
    await loadHistory();
  }
  poll();
}

async function stopPrompt() {
  state.abort?.abort();
  await fetch("/api/stop", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" });
}

function wire() {
  buildPanels();
  document.querySelectorAll('input[name="mode"]').forEach((input) => {
    input.addEventListener("change", () => {
      state.userChoseMode = true;
      state.mode = mode();
      updateHint();
    });
  });
  for (const agent of BUILDERS) {
    $(`model-${agent}`).addEventListener("change", (event) => {
      state.models[agent] = event.target.value;
      localStorage.setItem(`model-${agent}`, event.target.value);
      if (!state.running) setUsage(agent, { total: 0, limit: modelLimit(agent), estimated: false });
    });
  }
  $("nav-work").addEventListener("click", () => { state.view = "work"; renderView(); });
  $("nav-history").addEventListener("click", () => { state.view = "history"; renderView(); loadHistory(); });
  $("run").addEventListener("click", runPrompt);
  $("stop").addEventListener("click", stopPrompt);
  $("attach").addEventListener("click", () => $("file").click());
  $("file").addEventListener("change", () => {
    for (const file of $("file").files || []) addImageFile(file);
    $("file").value = "";
  });
  $("composer-box").addEventListener("contextmenu", (event) => {
    event.preventDefault();
    const menu = $("paste-menu");
    menu.hidden = false;
    const width = 140;
    const left = Math.min(event.clientX, window.innerWidth - width - 8);
    const top = Math.min(event.clientY, window.innerHeight - 48);
    menu.style.left = `${Math.max(8, left)}px`;
    menu.style.top = `${Math.max(8, top)}px`;
  });
  $("paste-image").addEventListener("click", (event) => {
    event.stopPropagation();
    $("paste-menu").hidden = true;
    pasteFromClipboard();
  });
  document.addEventListener("click", (event) => {
    if (event.target !== $("paste-image")) $("paste-menu").hidden = true;
  });
  window.addEventListener("paste", (event) => {
    const target = event.target;
    if (target && (target.id === "github" || target.id === "git-name" || target.id === "git-email")) return;
    const items = event.clipboardData && event.clipboardData.items;
    if (!items) return;
    if (takeClipboardImages(items)) event.preventDefault();
  });
  $("prompt").addEventListener("input", fitPrompt);
  $("prompt").addEventListener("keydown", (event) => {
    if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
      event.preventDefault();
      runPrompt();
    }
  });
  const drop = $("composer-box");
  drop.addEventListener("dragover", (event) => {
    event.preventDefault();
    drop.classList.add("is-drop");
  });
  drop.addEventListener("dragleave", (event) => {
    if (!drop.contains(event.relatedTarget)) drop.classList.remove("is-drop");
  });
  drop.addEventListener("drop", (event) => {
    event.preventDefault();
    drop.classList.remove("is-drop");
    const files = event.dataTransfer && event.dataTransfer.files;
    if (!files || !files.length) {
      setActivity("Drop a screenshot onto the prompt.");
      return;
    }
    for (const file of files) addImageFile(file);
  });
  $("viewer").addEventListener("click", (event) => {
    if (event.target === $("viewer") || event.target === $("viewer-close")) closeViewer();
  });
  window.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && !$("viewer").hidden) closeViewer();
  });
  window.addEventListener("resize", fitPrompt);
  document.querySelectorAll("[data-chip]").forEach((button) => {
    button.addEventListener("click", () => {
      $("prompt").value = button.dataset.chip;
      $("prompt").focus();
      fitPrompt();
    });
  });
  fitPrompt();
  $("enter").addEventListener("click", () => {
    state.dismissedGate = true;
    showWork();
    renderView();
    fitPrompt();
  });
  $("refresh").addEventListener("click", async () => {
    $("refresh").disabled = true;
    try {
      const response = await fetch("/api/refresh", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" });
      if (response.ok) applyStatus(await response.json());
    } finally {
      $("refresh").disabled = false;
    }
  });
  $("rojo-toggle").addEventListener("click", async () => {
    const toggle = $("rojo-toggle");
    const action = toggle.dataset.action || "stop";
    toggle.dataset.busy = "1";
    toggle.disabled = true;
    toggle.textContent = action === "stop" ? "Stopping Rojo" : "Starting Rojo";
    try {
      const response = await fetch("/api/rojo", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action }),
      });
      toggle.dataset.busy = "";
      if (response.ok) applyStatus(await response.json());
    } finally {
      toggle.dataset.busy = "";
      poll();
    }
  });
  $("open-problems").addEventListener("click", () => {
    fetch("/api/open-problems", { method: "POST", headers: { "Content-Type": "application/json" }, body: "{}" });
  });
  for (const agent of AGENTS) {
    $(`gate-${agent}-login`).addEventListener("click", () => {
      fetch("/api/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ agent }),
      }).then(poll);
    });
  }
  $("save-github").addEventListener("click", saveGithub);
  $("pull").addEventListener("click", () => pull("check"));
  $("pull-keep").addEventListener("click", () => pull("keep"));
  $("pull-discard").addEventListener("click", () => pull("discard"));
  $("git-form").addEventListener("submit", saveIdentity);
  zeroUsage();
  updateHint();
  poll();
  setInterval(poll, 2000);
  setInterval(tickClocks, 1000);
}

function setPullBusy(busy, label) {
  for (const id of ["pull", "pull-keep", "pull-discard"]) $(id).disabled = busy;
  $("pull").textContent = busy ? label : "Pull from GitHub";
}

function showPullDecision(result) {
  const list = $("pull-files");
  list.replaceChildren();
  for (const file of result.files || []) {
    const item = document.createElement("li");
    item.textContent = `${file.path}: ${file.detail}`;
    if (file.major) item.className = "is-major";
    list.append(item);
  }
  if (result.ahead) {
    const item = document.createElement("li");
    item.className = "is-major";
    item.textContent = `${result.ahead} commit(s) on this PC that are not on GitHub`;
    list.append(item);
  }
  $("pull-decision").hidden = false;
}

async function pull(action) {
  if (state.running) return;
  $("pull-decision").hidden = true;
  setPullBusy(true, action === "keep" ? "Keeping and pushing" : "Pulling");
  const line = $("pull-line");
  try {
    const response = await fetch("/api/pull", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ action }),
    });
    const result = await response.json();
    line.hidden = false;
    line.textContent = result.message || (result.ok ? "Pulled." : "The pull did not finish.");
    line.classList.toggle("warn", !result.ok && !result.decision);
    if (result.decision) showPullDecision(result);
    if (result.status) applyStatus(result.status);
    setActivity(result.message || "");
  } catch (error) {
    line.hidden = false;
    line.textContent = "The dashboard lost its connection during the pull.";
    line.classList.add("warn");
  } finally {
    setPullBusy(false);
  }
}

async function saveGithub() {
  const response = await fetch("/api/github", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ url: $("github").value.trim() }),
  });
  const payload = await response.json();
  if (!response.ok) {
    setActivity(payload.error || "Could not save the GitHub link.");
    return;
  }
  applyStatus(payload);
  setActivity("Saved the GitHub link.");
}

async function saveIdentity(event) {
  event.preventDefault();
  const response = await fetch("/api/identity", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ name: $("git-name").value.trim(), email: $("git-email").value.trim() }),
  });
  const payload = await response.json();
  $("git-error").hidden = response.ok;
  if (!response.ok) {
    $("git-error").textContent = payload.error || "Git could not save that.";
    return;
  }
  applyStatus(payload);
}

async function loadHistory() {
  const response = await fetch("/api/history");
  const items = response.ok ? await response.json() : [];
  const list = $("history-list");
  list.replaceChildren();
  $("history-empty").hidden = items.length > 0;
  for (const item of items) {
    const row = document.createElement("button");
    row.type = "button";
    row.className = "history-row" + (item.ok === false && item.label !== "Starting" ? " is-fail" : "");
    row.innerHTML = `<span class="when"></span><span class="mode"></span><span class="prompt"></span><span class="result"></span>`;
    row.querySelector(".when").textContent = item.ts ? item.ts.replace("T", " ") : "";
    row.querySelector(".mode").textContent = MODE_NAMES[item.mode] || NAMES[item.mode] || item.mode || "";
    row.querySelector(".prompt").textContent = item.prompt || "";
    row.querySelector(".result").textContent = item.label || (item.ok ? "Finished" : "Stopped");
    const detail = document.createElement("div");
    detail.className = "history-detail";
    detail.hidden = true;
    row.addEventListener("click", async () => {
      const open = detail.hidden;
      document.querySelectorAll(".history-detail").forEach((node) => { node.hidden = true; });
      if (!open) return;
      detail.hidden = false;
      if (!detail.dataset.loaded) {
        const run = await fetch(`/api/history/${item.id}`).then((res) => res.json());
        detail.replaceChildren();
        for (const agent of AGENTS) {
          const slot = run.agents && run.agents[agent];
          if (!slot) continue;
          const col = document.createElement("article");
          col.className = "history-col";
          const title = document.createElement("h3");
          title.textContent = NAMES[agent] + (slot.model ? ` · ${slot.model}` : "");
          const thinking = document.createElement("pre");
          thinking.textContent = slot.thinking || slot.log || "";
          const answer = document.createElement("pre");
          answer.textContent = slot.answer || "";
          col.append(title, thinking, answer);
          if (slot.git) {
            const git = document.createElement("p");
            git.className = "git-note";
            git.textContent = slot.git;
            col.append(git);
          }
          detail.append(col);
        }
        detail.dataset.loaded = "1";
      }
    });
    list.append(row, detail);
  }
}

function tickClocks() {
  for (const agent of AGENTS) {
    if (!state.ticking[agent] || !state.startedAt[agent]) continue;
    const seconds = Math.floor((Date.now() - state.startedAt[agent]) / 1000);
    $(`${agent}-elapsed`).textContent = `${seconds}s`;
  }
}

wire();
