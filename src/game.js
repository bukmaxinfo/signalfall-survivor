"use strict";

const canvas = document.querySelector("#game");
const ctx = canvas.getContext("2d");

const ui = {
  time: document.querySelector("#timeStat"),
  wave: document.querySelector("#waveStat"),
  score: document.querySelector("#scoreStat"),
  base: document.querySelector("#baseStat"),
  level: document.querySelector("#levelStat"),
  xp: document.querySelector("#xpStat"),
  rate: document.querySelector("#rateStat"),
  module: document.querySelector("#moduleStat"),
  start: document.querySelector("#startBtn"),
  pause: document.querySelector("#pauseBtn"),
  restart: document.querySelector("#restartBtn"),
  messagePanel: document.querySelector("#messagePanel"),
  messageTitle: document.querySelector("#messageTitle"),
  messageCopy: document.querySelector("#messageCopy"),
  messageBtn: document.querySelector("#messageBtn"),
  upgradePanel: document.querySelector("#upgradePanel"),
  upgradeCards: document.querySelector("#upgradeCards")
};

const TAU = Math.PI * 2;
const WIN_TIME = 360;
const DPR_LIMIT = 2;

const rand = (min, max) => min + Math.random() * (max - min);
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const formatTime = (seconds) => {
  const safe = Math.max(0, Math.floor(seconds));
  const mins = String(Math.floor(safe / 60)).padStart(2, "0");
  const secs = String(safe % 60).padStart(2, "0");
  return `${mins}:${secs}`;
};

const upgradePool = [
  {
    id: "rapid",
    name: "Rapid Core",
    accent: "#8ff24e",
    text: "Main rifle cycles faster.",
    apply() {
      state.player.fireRate += 0.16;
    }
  },
  {
    id: "damage",
    name: "Hard Slugs",
    accent: "#ffca52",
    text: "Shots hit harder.",
    apply() {
      state.player.damage += 6;
    }
  },
  {
    id: "split",
    name: "Split Barrel",
    accent: "#40d7ff",
    text: "Adds angled side shots.",
    apply() {
      state.player.split += 1;
    }
  },
  {
    id: "pierce",
    name: "Rail Tips",
    accent: "#f4f7ff",
    text: "Bullets pass through more targets.",
    apply() {
      state.player.pierce += 1;
    }
  },
  {
    id: "frost",
    name: "Cryo Rounds",
    accent: "#72d8ff",
    text: "Shots slow Hollow movement.",
    apply() {
      state.player.frost += 0.16;
    }
  },
  {
    id: "drone",
    name: "Sentry Drone",
    accent: "#9e85ff",
    text: "Adds or improves orbiting support fire.",
    apply() {
      state.player.drones += 1;
    }
  },
  {
    id: "mortar",
    name: "Arc Mortar",
    accent: "#ff7f5a",
    text: "Launches periodic blast shells.",
    apply() {
      state.player.mortar += 1;
    }
  },
  {
    id: "chain",
    name: "Chain Spark",
    accent: "#ffe15d",
    text: "Hits can jump to nearby enemies.",
    apply() {
      state.player.chain += 1;
    }
  },
  {
    id: "wall",
    name: "Plate Wall",
    accent: "#ff5a65",
    text: "Restores base armor and reduces breach damage.",
    apply() {
      state.base.hp = clamp(state.base.hp + 18, 0, state.base.maxHp);
      state.base.armor += 0.04;
    }
  }
];

const state = {
  w: 1,
  h: 1,
  dpr: 1,
  running: false,
  paused: false,
  upgradeOpen: false,
  gameOver: false,
  victory: false,
  time: 0,
  score: 0,
  wave: 1,
  level: 1,
  xp: 0,
  xpNext: 8,
  pendingUpgrades: 0,
  spawnTimer: 0,
  bossTimer: 75,
  shake: 0,
  player: {},
  base: {},
  input: {
    left: false,
    right: false,
    targetX: null,
    pointerDown: false
  },
  bullets: [],
  enemies: [],
  particles: [],
  floaters: [],
  pickups: [],
  blasts: [],
  chainBolts: [],
  drones: [],
  stars: [],
  rain: []
};

function makePlayer() {
  return {
    x: state.w / 2,
    y: state.h - 112,
    radius: 17,
    speed: 380,
    fireTimer: 0,
    droneTimer: 0,
    mortarTimer: 0,
    damage: 18,
    fireRate: 1,
    split: 0,
    pierce: 0,
    frost: 0,
    drones: 0,
    mortar: 0,
    chain: 0
  };
}

function makeBase() {
  return {
    y: state.h - 80,
    hp: 100,
    maxHp: 100,
    armor: 0
  };
}

function resetGame() {
  state.running = false;
  state.paused = false;
  state.upgradeOpen = false;
  state.gameOver = false;
  state.victory = false;
  state.time = 0;
  state.score = 0;
  state.wave = 1;
  state.level = 1;
  state.xp = 0;
  state.xpNext = 8;
  state.pendingUpgrades = 0;
  state.spawnTimer = 0.7;
  state.bossTimer = 75;
  state.bullets = [];
  state.enemies = [];
  state.particles = [];
  state.floaters = [];
  state.pickups = [];
  state.blasts = [];
  state.chainBolts = [];
  state.drones = [];
  state.player = makePlayer();
  state.base = makeBase();
  seedWeather();
  updateUi();
  ui.pause.textContent = "II";
  ui.messageTitle.textContent = "Hold the broadcast";
  ui.messageCopy.textContent = "Defend Relay Seven through six minutes of Static-drawn waves and tune your loadout before dawn.";
  ui.messageBtn.textContent = "Deploy";
  ui.messagePanel.classList.remove("is-hidden");
  ui.upgradePanel.classList.remove("is-open");
}

function startGame() {
  if (state.gameOver || state.victory) {
    resetGame();
  }
  state.running = true;
  state.paused = false;
  state.upgradeOpen = false;
  ui.messagePanel.classList.add("is-hidden");
  ui.upgradePanel.classList.remove("is-open");
  ui.pause.textContent = "II";
}

function togglePause() {
  if (!state.running || state.gameOver || state.victory || state.upgradeOpen) return;
  state.paused = !state.paused;
  ui.pause.textContent = state.paused ? ">" : "II";
  if (state.paused) {
    showMessage("Paused", "The Static is still listening.", "Resume");
  } else {
    ui.messagePanel.classList.add("is-hidden");
  }
}

function showMessage(title, copy, buttonText) {
  ui.messageTitle.textContent = title;
  ui.messageCopy.textContent = copy;
  ui.messageBtn.textContent = buttonText;
  ui.messagePanel.classList.remove("is-hidden");
}

function resize() {
  const rect = canvas.parentElement.getBoundingClientRect();
  state.dpr = Math.min(window.devicePixelRatio || 1, DPR_LIMIT);
  state.w = Math.max(320, rect.width);
  state.h = Math.max(420, rect.height);
  canvas.width = Math.floor(state.w * state.dpr);
  canvas.height = Math.floor(state.h * state.dpr);
  ctx.setTransform(state.dpr, 0, 0, state.dpr, 0, 0);
  state.base.y = state.h - 80;
  state.player.y = state.h - 112;
  state.player.x = clamp(state.player.x, 48, state.w - 48);
  seedWeather();
}

function seedWeather() {
  state.stars = Array.from({ length: Math.round(state.w / 18) }, () => ({
    x: rand(0, state.w),
    y: rand(0, state.h),
    r: rand(0.5, 1.8),
    alpha: rand(0.08, 0.35)
  }));
  state.rain = Array.from({ length: Math.round(state.w / 8) }, () => ({
    x: rand(-120, state.w + 120),
    y: rand(-state.h, state.h),
    len: rand(14, 40),
    speed: rand(420, 780),
    alpha: rand(0.08, 0.26)
  }));
}

function update(delta) {
  if (!state.running || state.paused || state.upgradeOpen || state.gameOver || state.victory) {
    updateWeather(delta);
    updateParticles(delta);
    return;
  }

  state.time += delta;
  state.wave = Math.min(12, 1 + Math.floor(state.time / 30));
  state.bossTimer -= delta;
  updateWeather(delta);
  updatePlayer(delta);
  updateDrones(delta);
  updateShooting(delta);
  updateMortar(delta);
  updateBullets(delta);
  updateEnemies(delta);
  updatePickups(delta);
  updateBlasts(delta);
  updateParticles(delta);
  spawnDirector(delta);

  if (state.time >= WIN_TIME) {
    state.victory = true;
    state.running = false;
    showMessage("Broadcast held", `Final score: ${state.score}. Relay Seven still burns green.`, "Run Again");
  }

  updateUi();
}

function updateWeather(delta) {
  for (const drop of state.rain) {
    drop.x += delta * 120;
    drop.y += delta * drop.speed;
    if (drop.y > state.h + 60) {
      drop.y = rand(-160, -20);
      drop.x = rand(-120, state.w + 20);
    }
    if (drop.x > state.w + 140) drop.x = rand(-160, -40);
  }
  state.shake = Math.max(0, state.shake - delta * 24);
}

function updatePlayer(delta) {
  const p = state.player;
  if (state.input.targetX !== null) {
    p.x += (state.input.targetX - p.x) * Math.min(1, delta * 12);
  }
  if (state.input.left) p.x -= p.speed * delta;
  if (state.input.right) p.x += p.speed * delta;
  p.x = clamp(p.x, 42, state.w - 42);
}

function updateShooting(delta) {
  const p = state.player;
  p.fireTimer -= delta;
  const interval = Math.max(0.105, 0.42 / p.fireRate);
  if (p.fireTimer > 0) return;
  const target = nearestEnemy(p.x, p.y, 900);
  if (!target) return;
  p.fireTimer = interval;
  shootAt(p.x, p.y - 10, target.x, target.y, p.damage, "#dff9ff", 760, p.pierce, p.frost, p.chain, 0);
  if (p.split > 0) {
    const spread = Math.min(3, p.split);
    for (let i = 1; i <= spread; i += 1) {
      const angle = Math.atan2(target.y - p.y, target.x - p.x);
      const offset = 0.16 * i;
      shootAngle(p.x - 10, p.y - 8, angle - offset, p.damage * 0.62, "#73ecff", 720, p.pierce, p.frost, p.chain);
      shootAngle(p.x + 10, p.y - 8, angle + offset, p.damage * 0.62, "#73ecff", 720, p.pierce, p.frost, p.chain);
    }
  }
  addMuzzle(p.x, p.y - 28);
}

function shootAt(x, y, tx, ty, damage, color, speed, pierce, frost, chain, radius) {
  const angle = Math.atan2(ty - y, tx - x);
  shootAngle(x, y, angle, damage, color, speed, pierce, frost, chain, radius);
}

function shootAngle(x, y, angle, damage, color, speed, pierce, frost, chain, radius = 4) {
  state.bullets.push({
    x,
    y,
    px: x,
    py: y,
    vx: Math.cos(angle) * speed,
    vy: Math.sin(angle) * speed,
    radius,
    damage,
    color,
    pierce,
    frost,
    chain,
    life: 1.35,
    hit: new Set()
  });
}

function updateDrones(delta) {
  const desired = Math.min(3, state.player.drones);
  while (state.drones.length < desired) {
    state.drones.push({ angle: rand(0, TAU), fireTimer: rand(0, 0.4) });
  }
  if (state.drones.length > desired) {
    state.drones.length = desired;
  }
  state.drones.forEach((drone, index) => {
    drone.angle += delta * (1.8 + index * 0.3);
    drone.fireTimer -= delta;
    if (drone.fireTimer <= 0) {
      const orbit = dronePosition(drone, index);
      const target = nearestEnemy(orbit.x, orbit.y, 560);
      if (target) {
        drone.fireTimer = 0.58;
        shootAt(orbit.x, orbit.y, target.x, target.y, state.player.damage * 0.55, "#bca8ff", 660, 0, 0, 0, 3);
      }
    }
  });
}

function dronePosition(drone, index) {
  const radius = 38 + index * 8;
  return {
    x: state.player.x + Math.cos(drone.angle + index * 2.1) * radius,
    y: state.player.y - 16 + Math.sin(drone.angle + index * 2.1) * radius * 0.55
  };
}

function updateMortar(delta) {
  if (state.player.mortar <= 0) return;
  state.player.mortarTimer -= delta;
  const interval = Math.max(0.95, 2.8 - state.player.mortar * 0.38);
  if (state.player.mortarTimer > 0) return;
  const target = densestEnemyCluster();
  if (!target) return;
  state.player.mortarTimer = interval;
  spawnBlast(target.x, target.y, 56 + state.player.mortar * 8, 28 + state.player.damage * 0.8, "#ff8b5c");
  for (let i = 0; i < 18; i += 1) {
    state.particles.push({
      x: target.x,
      y: target.y,
      vx: Math.cos((i / 18) * TAU) * rand(80, 240),
      vy: Math.sin((i / 18) * TAU) * rand(80, 240),
      life: rand(0.25, 0.55),
      maxLife: 0.55,
      size: rand(2, 5),
      color: "#ffca52"
    });
  }
}

function updateBullets(delta) {
  for (let i = state.bullets.length - 1; i >= 0; i -= 1) {
    const b = state.bullets[i];
    b.px = b.x;
    b.py = b.y;
    b.x += b.vx * delta;
    b.y += b.vy * delta;
    b.life -= delta;
    let spent = b.life <= 0 || b.x < -80 || b.x > state.w + 80 || b.y < -120 || b.y > state.h + 120;
    for (const enemy of state.enemies) {
      if (spent) break;
      if (b.hit.has(enemy.id)) continue;
      if (Math.hypot(enemy.x - b.x, enemy.y - b.y) <= enemy.radius + b.radius) {
        b.hit.add(enemy.id);
        damageEnemy(enemy, b.damage, b.frost, b.chain);
        b.pierce -= 1;
        if (b.pierce < 0) spent = true;
      }
    }
    if (spent) {
      state.bullets.splice(i, 1);
    }
  }
}

function updateEnemies(delta) {
  for (let i = state.enemies.length - 1; i >= 0; i -= 1) {
    const enemy = state.enemies[i];
    const dx = state.player.x - enemy.x;
    const wallPull = state.base.y - enemy.y;
    const bias = enemy.type === "skitter" ? 0.22 : 0.12;
    const dirX = clamp(dx / Math.max(1, Math.abs(wallPull)), -0.55, 0.55) * bias;
    const slow = enemy.slow > 0 ? 0.48 : 1;
    enemy.slow = Math.max(0, enemy.slow - delta);
    enemy.x += dirX * enemy.speed * slow * delta;
    enemy.y += enemy.speed * slow * delta;
    enemy.wobble += delta * enemy.wobbleSpeed;
    if (enemy.y + enemy.radius >= state.base.y) {
      breach(enemy);
      state.enemies.splice(i, 1);
      continue;
    }
    if (enemy.hp <= 0) {
      killEnemy(enemy);
      state.enemies.splice(i, 1);
    }
  }
}

function updatePickups(delta) {
  for (let i = state.pickups.length - 1; i >= 0; i -= 1) {
    const pickup = state.pickups[i];
    const dx = state.player.x - pickup.x;
    const dy = state.player.y - pickup.y;
    const dist = Math.hypot(dx, dy);
    if (dist < 170) {
      pickup.vx += (dx / Math.max(1, dist)) * 900 * delta;
      pickup.vy += (dy / Math.max(1, dist)) * 900 * delta;
    }
    pickup.x += pickup.vx * delta;
    pickup.y += pickup.vy * delta;
    pickup.vx *= 0.98;
    pickup.vy *= 0.98;
    pickup.life -= delta;
    if (dist < 26) {
      gainXp(pickup.value);
      state.pickups.splice(i, 1);
      continue;
    }
    if (pickup.life <= 0) {
      state.pickups.splice(i, 1);
    }
  }
}

function updateBlasts(delta) {
  for (let i = state.blasts.length - 1; i >= 0; i -= 1) {
    const blast = state.blasts[i];
    blast.life -= delta;
    if (!blast.applied) {
      blast.applied = true;
      for (const enemy of state.enemies) {
        const dist = Math.hypot(enemy.x - blast.x, enemy.y - blast.y);
        if (dist <= blast.radius + enemy.radius) {
          damageEnemy(enemy, blast.damage * (1 - dist / (blast.radius * 1.8)), 0.2, 0);
        }
      }
      state.shake = Math.max(state.shake, 7);
    }
    if (blast.life <= 0) {
      state.blasts.splice(i, 1);
    }
  }
  for (let i = state.chainBolts.length - 1; i >= 0; i -= 1) {
    state.chainBolts[i].life -= delta;
    if (state.chainBolts[i].life <= 0) state.chainBolts.splice(i, 1);
  }
}

function updateParticles(delta) {
  for (let i = state.particles.length - 1; i >= 0; i -= 1) {
    const p = state.particles[i];
    p.x += p.vx * delta;
    p.y += p.vy * delta;
    p.vy += 160 * delta;
    p.life -= delta;
    if (p.life <= 0) state.particles.splice(i, 1);
  }
  for (let i = state.floaters.length - 1; i >= 0; i -= 1) {
    const f = state.floaters[i];
    f.y -= delta * 32;
    f.life -= delta;
    if (f.life <= 0) state.floaters.splice(i, 1);
  }
}

function spawnDirector(delta) {
  state.spawnTimer -= delta;
  const pressure = 1 + state.time / 95;
  if (state.spawnTimer <= 0) {
    spawnPack();
    state.spawnTimer = clamp(1.05 - state.wave * 0.06, 0.24, 1.05) / pressure;
  }
  if (state.bossTimer <= 0) {
    spawnBoss();
    state.bossTimer = 78;
  }
}

let enemyId = 0;

function spawnPack() {
  const count = 1 + Math.floor(state.wave / 3) + (Math.random() < 0.22 ? 1 : 0);
  for (let i = 0; i < count; i += 1) {
    const roll = Math.random();
    let type = "walker";
    if (state.wave >= 3 && roll > 0.72) type = "skitter";
    if (state.wave >= 5 && roll > 0.86) type = "brute";
    spawnEnemy(type);
  }
}

function spawnEnemy(type) {
  const x = rand(24, state.w - 24);
  const y = rand(-110, -30);
  const difficulty = 1 + state.time / 115;
  const stats = {
    walker: { hp: 42, speed: 54, radius: 16, damage: 5, xp: 2, color: "#7ee857" },
    skitter: { hp: 28, speed: 98, radius: 13, damage: 4, xp: 2, color: "#40d7ff" },
    brute: { hp: 116, speed: 38, radius: 24, damage: 13, xp: 5, color: "#ff7f5a" },
    boss: { hp: 680, speed: 27, radius: 42, damage: 28, xp: 22, color: "#ff5a65" }
  }[type];
  state.enemies.push({
    id: enemyId += 1,
    type,
    x,
    y,
    hp: stats.hp * difficulty,
    maxHp: stats.hp * difficulty,
    speed: stats.speed * (1 + state.wave * 0.018),
    radius: stats.radius,
    damage: stats.damage,
    xp: stats.xp,
    color: stats.color,
    slow: 0,
    wobble: rand(0, TAU),
    wobbleSpeed: rand(2, 5)
  });
}

function spawnBoss() {
  const x = rand(state.w * 0.24, state.w * 0.76);
  spawnEnemy("boss");
  const boss = state.enemies[state.enemies.length - 1];
  boss.x = x;
  boss.y = -70;
  addFloater(x, 56, "BOSS");
}

function nearestEnemy(x, y, range) {
  let best = null;
  let bestDist = range;
  for (const enemy of state.enemies) {
    const d = Math.hypot(enemy.x - x, enemy.y - y);
    if (d < bestDist) {
      bestDist = d;
      best = enemy;
    }
  }
  return best;
}

function densestEnemyCluster() {
  let best = null;
  let bestScore = 0;
  for (const enemy of state.enemies) {
    let score = 0;
    for (const other of state.enemies) {
      const d = distance(enemy, other);
      if (d < 125) score += 1 + (125 - d) / 125;
    }
    if (score > bestScore) {
      bestScore = score;
      best = enemy;
    }
  }
  return bestScore >= 1 ? best : null;
}

function damageEnemy(enemy, amount, frost, chain) {
  enemy.hp -= amount;
  if (frost > 0) {
    enemy.slow = Math.max(enemy.slow, 0.45 + frost);
  }
  if (chain > 0 && Math.random() < Math.min(0.18 + chain * 0.08, 0.46)) {
    const next = state.enemies
      .filter((candidate) => candidate !== enemy && candidate.hp > 0 && distance(candidate, enemy) < 150)
      .sort((a, b) => distance(a, enemy) - distance(b, enemy))[0];
    if (next) {
      next.hp -= amount * (0.28 + chain * 0.05);
      state.chainBolts.push({
        x1: enemy.x,
        y1: enemy.y,
        x2: next.x,
        y2: next.y,
        life: 0.13
      });
    }
  }
}

function killEnemy(enemy) {
  state.score += Math.round(enemy.maxHp + enemy.xp * 12);
  state.pickups.push({
    x: enemy.x,
    y: enemy.y,
    vx: rand(-30, 30),
    vy: rand(-45, -10),
    value: enemy.xp,
    life: 8
  });
  addFloater(enemy.x, enemy.y, `+${enemy.xp}`);
  for (let i = 0; i < 10; i += 1) {
    state.particles.push({
      x: enemy.x,
      y: enemy.y,
      vx: rand(-130, 130),
      vy: rand(-170, 30),
      life: rand(0.25, 0.65),
      maxLife: 0.65,
      size: rand(2, 5),
      color: enemy.color
    });
  }
}

function breach(enemy) {
  const reduced = enemy.damage * Math.max(0.45, 1 - state.base.armor);
  state.base.hp = clamp(state.base.hp - reduced, 0, state.base.maxHp);
  state.shake = Math.max(state.shake, 9);
  spawnBlast(enemy.x, state.base.y, enemy.radius * 1.2, 0, "#ff5a65");
  addFloater(enemy.x, state.base.y - 40, `-${Math.round(reduced)}`);
  if (state.base.hp <= 0) {
    state.gameOver = true;
    state.running = false;
    showMessage("Wall breached", `You survived ${formatTime(state.time)} and scored ${state.score}.`, "Retry");
  }
}

function spawnBlast(x, y, radius, damage, color) {
  state.blasts.push({
    x,
    y,
    radius,
    damage,
    color,
    life: 0.32,
    applied: false
  });
}

function addMuzzle(x, y) {
  for (let i = 0; i < 5; i += 1) {
    state.particles.push({
      x,
      y,
      vx: rand(-70, 70),
      vy: rand(-180, -60),
      life: rand(0.08, 0.18),
      maxLife: 0.18,
      size: rand(2, 4),
      color: "#dff9ff"
    });
  }
}

function addFloater(x, y, text) {
  state.floaters.push({
    x,
    y,
    text,
    life: 0.8
  });
}

function gainXp(amount) {
  state.xp += amount;
  while (state.xp >= state.xpNext) {
    state.xp -= state.xpNext;
    state.level += 1;
    state.xpNext = Math.round(state.xpNext * 1.28 + 4);
    state.pendingUpgrades += 1;
  }
  if (state.pendingUpgrades > 0 && !state.upgradeOpen) {
    openUpgrade();
  }
}

function openUpgrade() {
  state.upgradeOpen = true;
  ui.upgradeCards.innerHTML = "";
  const options = drawUpgrades(3);
  for (const option of options) {
    const card = document.createElement("button");
    card.className = "upgrade-card";
    card.type = "button";
    card.style.setProperty("--accent", option.accent);
    card.innerHTML = `<span aria-hidden="true"></span><strong>${option.name}</strong><p>${option.text}</p>`;
    card.addEventListener("click", () => {
      option.apply();
      state.pendingUpgrades = Math.max(0, state.pendingUpgrades - 1);
      if (state.pendingUpgrades > 0) {
        openUpgrade();
      } else {
        state.upgradeOpen = false;
        ui.upgradePanel.classList.remove("is-open");
      }
      updateUi();
    });
    ui.upgradeCards.appendChild(card);
  }
  ui.upgradePanel.classList.add("is-open");
}

function drawUpgrades(count) {
  const copy = [...upgradePool];
  const picks = [];
  while (picks.length < count && copy.length > 0) {
    const index = Math.floor(Math.random() * copy.length);
    picks.push(copy.splice(index, 1)[0]);
  }
  return picks;
}

function draw() {
  const sx = state.shake > 0 ? rand(-state.shake, state.shake) : 0;
  const sy = state.shake > 0 ? rand(-state.shake, state.shake) : 0;
  ctx.save();
  ctx.clearRect(0, 0, state.w, state.h);
  ctx.translate(sx, sy);
  drawBackground();
  drawBase();
  drawPickups();
  drawEnemies();
  drawDrones();
  drawPlayer();
  drawBullets();
  drawBlasts();
  drawParticles();
  drawFloaters();
  drawRain();
  ctx.restore();
}

function drawBackground() {
  const sky = ctx.createLinearGradient(0, 0, 0, state.h);
  sky.addColorStop(0, "#111923");
  sky.addColorStop(0.52, "#0b141a");
  sky.addColorStop(1, "#111017");
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, state.w, state.h);

  for (const star of state.stars) {
    ctx.globalAlpha = star.alpha;
    ctx.fillStyle = "#dff9ff";
    ctx.beginPath();
    ctx.arc(star.x, star.y, star.r, 0, TAU);
    ctx.fill();
  }
  ctx.globalAlpha = 1;

  ctx.fillStyle = "rgba(64, 215, 255, 0.07)";
  for (let i = 0; i < 5; i += 1) {
    const y = state.h * 0.24 + i * 48;
    ctx.beginPath();
    ctx.moveTo(0, y + Math.sin(state.time + i) * 8);
    for (let x = 0; x <= state.w; x += 80) {
      ctx.lineTo(x, y + Math.sin(state.time * 0.5 + i + x * 0.01) * 14);
    }
    ctx.lineTo(state.w, state.h);
    ctx.lineTo(0, state.h);
    ctx.closePath();
    ctx.fill();
  }

  ctx.strokeStyle = "rgba(143, 242, 78, 0.12)";
  ctx.lineWidth = 1;
  for (let x = -120; x < state.w + 120; x += 62) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x + state.h * 0.34, state.h);
    ctx.stroke();
  }
}

function drawBase() {
  const y = state.base.y;
  const hpPct = state.base.hp / state.base.maxHp;
  ctx.fillStyle = "#151b23";
  ctx.fillRect(0, y, state.w, state.h - y);

  ctx.fillStyle = "#24313c";
  for (let x = -20; x < state.w + 40; x += 68) {
    ctx.fillRect(x, y - 28, 54, 36);
    ctx.fillStyle = "#1b2630";
    ctx.fillRect(x + 6, y - 21, 42, 22);
    ctx.fillStyle = "#24313c";
  }

  ctx.fillStyle = "#0b0f14";
  ctx.fillRect(22, y - 52, state.w - 44, 12);
  const barW = state.w - 48;
  ctx.fillStyle = "rgba(255, 255, 255, 0.12)";
  ctx.fillRect(24, y - 48, barW, 4);
  const hpGrad = ctx.createLinearGradient(24, 0, 24 + barW, 0);
  hpGrad.addColorStop(0, "#ff5a65");
  hpGrad.addColorStop(0.45, "#ffca52");
  hpGrad.addColorStop(1, "#8ff24e");
  ctx.fillStyle = hpGrad;
  ctx.fillRect(24, y - 48, barW * hpPct, 4);

  ctx.strokeStyle = "rgba(255, 255, 255, 0.14)";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(0, y - 30);
  ctx.lineTo(state.w, y - 30);
  ctx.stroke();
}

function drawPlayer() {
  const p = state.player;
  ctx.save();
  ctx.translate(p.x, p.y);
  ctx.shadowColor = "#40d7ff";
  ctx.shadowBlur = 20;
  ctx.fillStyle = "#203241";
  roundedRect(-19, -7, 38, 34, 7);
  ctx.fillStyle = "#e7f6ff";
  roundedRect(-13, -24, 26, 24, 8);
  ctx.fillStyle = "#40d7ff";
  ctx.fillRect(-7, -17, 14, 5);
  ctx.fillStyle = "#151a22";
  roundedRect(-5, -44, 10, 34, 3);
  ctx.fillStyle = "#ffca52";
  ctx.fillRect(-9, -46, 18, 8);
  ctx.shadowBlur = 0;
  ctx.fillStyle = "rgba(143, 242, 78, 0.18)";
  ctx.beginPath();
  ctx.ellipse(0, 28, 38, 12, 0, 0, TAU);
  ctx.fill();
  ctx.restore();
}

function drawDrones() {
  state.drones.forEach((drone, index) => {
    const pos = dronePosition(drone, index);
    ctx.save();
    ctx.translate(pos.x, pos.y);
    ctx.rotate(drone.angle);
    ctx.shadowColor = "#9e85ff";
    ctx.shadowBlur = 16;
    ctx.fillStyle = "#2b2440";
    roundedRect(-11, -8, 22, 16, 5);
    ctx.fillStyle = "#cfc4ff";
    ctx.fillRect(-4, -13, 8, 26);
    ctx.restore();
  });
}

function drawEnemies() {
  for (const enemy of state.enemies) {
    const pulse = Math.sin(enemy.wobble) * 0.08;
    ctx.save();
    ctx.translate(enemy.x, enemy.y);
    ctx.scale(1 + pulse, 1 - pulse * 0.4);
    ctx.shadowColor = enemy.color;
    ctx.shadowBlur = enemy.type === "boss" ? 28 : 14;
    ctx.fillStyle = enemy.color;
    ctx.beginPath();
    ctx.arc(0, 0, enemy.radius, 0, TAU);
    ctx.fill();
    ctx.fillStyle = "rgba(2, 6, 9, 0.7)";
    ctx.beginPath();
    ctx.arc(-enemy.radius * 0.34, -enemy.radius * 0.18, enemy.radius * 0.16, 0, TAU);
    ctx.arc(enemy.radius * 0.34, -enemy.radius * 0.18, enemy.radius * 0.16, 0, TAU);
    ctx.fill();
    ctx.strokeStyle = "rgba(2, 6, 9, 0.55)";
    ctx.lineWidth = Math.max(2, enemy.radius * 0.12);
    ctx.beginPath();
    ctx.moveTo(-enemy.radius * 0.48, enemy.radius * 0.32);
    ctx.quadraticCurveTo(0, enemy.radius * 0.52, enemy.radius * 0.48, enemy.radius * 0.32);
    ctx.stroke();
    ctx.shadowBlur = 0;
    ctx.restore();

    const pct = clamp(enemy.hp / enemy.maxHp, 0, 1);
    if (pct < 0.98 || enemy.type === "boss") {
      ctx.fillStyle = "rgba(0, 0, 0, 0.5)";
      ctx.fillRect(enemy.x - enemy.radius, enemy.y - enemy.radius - 10, enemy.radius * 2, 4);
      ctx.fillStyle = enemy.type === "boss" ? "#ff5a65" : "#8ff24e";
      ctx.fillRect(enemy.x - enemy.radius, enemy.y - enemy.radius - 10, enemy.radius * 2 * pct, 4);
    }
  }
}

function drawBullets() {
  ctx.lineCap = "round";
  for (const b of state.bullets) {
    ctx.strokeStyle = b.color;
    ctx.lineWidth = Math.max(2, b.radius);
    ctx.shadowColor = b.color;
    ctx.shadowBlur = 14;
    ctx.beginPath();
    ctx.moveTo(b.px, b.py);
    ctx.lineTo(b.x, b.y);
    ctx.stroke();
  }
  ctx.shadowBlur = 0;

  for (const bolt of state.chainBolts) {
    ctx.strokeStyle = `rgba(255, 225, 93, ${clamp(bolt.life / 0.13, 0, 1)})`;
    ctx.lineWidth = 3;
    ctx.shadowColor = "#ffe15d";
    ctx.shadowBlur = 18;
    ctx.beginPath();
    ctx.moveTo(bolt.x1, bolt.y1);
    const mx = (bolt.x1 + bolt.x2) / 2 + rand(-12, 12);
    const my = (bolt.y1 + bolt.y2) / 2 + rand(-12, 12);
    ctx.lineTo(mx, my);
    ctx.lineTo(bolt.x2, bolt.y2);
    ctx.stroke();
  }
  ctx.shadowBlur = 0;
}

function drawPickups() {
  for (const pickup of state.pickups) {
    ctx.save();
    ctx.translate(pickup.x, pickup.y);
    ctx.rotate(state.time * 2);
    ctx.shadowColor = "#8ff24e";
    ctx.shadowBlur = 16;
    ctx.fillStyle = "#8ff24e";
    ctx.beginPath();
    ctx.moveTo(0, -8);
    ctx.lineTo(8, 0);
    ctx.lineTo(0, 8);
    ctx.lineTo(-8, 0);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}

function drawBlasts() {
  for (const blast of state.blasts) {
    const pct = clamp(blast.life / 0.32, 0, 1);
    ctx.strokeStyle = hexToRgba(blast.color, pct * 0.8);
    ctx.fillStyle = hexToRgba(blast.color, pct * 0.12);
    ctx.lineWidth = 4;
    ctx.shadowColor = blast.color;
    ctx.shadowBlur = 24;
    ctx.beginPath();
    ctx.arc(blast.x, blast.y, blast.radius * (1.1 - pct * 0.35), 0, TAU);
    ctx.fill();
    ctx.stroke();
  }
  ctx.shadowBlur = 0;
}

function drawParticles() {
  for (const p of state.particles) {
    const alpha = clamp(p.life / p.maxLife, 0, 1);
    ctx.fillStyle = hexToRgba(p.color, alpha);
    ctx.beginPath();
    ctx.arc(p.x, p.y, p.size * alpha, 0, TAU);
    ctx.fill();
  }
}

function drawFloaters() {
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.font = "800 15px Inter, system-ui, sans-serif";
  for (const floater of state.floaters) {
    ctx.fillStyle = `rgba(237, 247, 255, ${clamp(floater.life / 0.8, 0, 1)})`;
    ctx.fillText(floater.text, floater.x, floater.y);
  }
}

function drawRain() {
  ctx.lineCap = "round";
  for (const drop of state.rain) {
    ctx.strokeStyle = `rgba(143, 242, 78, ${drop.alpha})`;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(drop.x, drop.y);
    ctx.lineTo(drop.x - drop.len * 0.22, drop.y - drop.len);
    ctx.stroke();
  }
}

function roundedRect(x, y, w, h, r) {
  const radius = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + radius, y);
  ctx.arcTo(x + w, y, x + w, y + h, radius);
  ctx.arcTo(x + w, y + h, x, y + h, radius);
  ctx.arcTo(x, y + h, x, y, radius);
  ctx.arcTo(x, y, x + w, y, radius);
  ctx.closePath();
  ctx.fill();
}

function hexToRgba(hex, alpha) {
  const normalized = hex.replace("#", "");
  const bigint = parseInt(normalized, 16);
  const r = (bigint >> 16) & 255;
  const g = (bigint >> 8) & 255;
  const b = bigint & 255;
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

function updateUi() {
  ui.time.textContent = formatTime(state.time);
  ui.wave.textContent = String(state.wave);
  ui.score.textContent = String(state.score);
  ui.base.textContent = `${Math.ceil(state.base.hp)}%`;
  ui.level.textContent = String(state.level);
  ui.xp.textContent = `${state.xp} / ${state.xpNext}`;
  ui.rate.textContent = `${state.player.fireRate.toFixed(2)}x`;
  const modules = [];
  if (state.player.split > 0) modules.push(`Split ${state.player.split}`);
  if (state.player.pierce > 0) modules.push(`Pierce ${state.player.pierce}`);
  if (state.player.frost > 0) modules.push("Cryo");
  if (state.player.drones > 0) modules.push(`Drone ${state.player.drones}`);
  if (state.player.mortar > 0) modules.push(`Mortar ${state.player.mortar}`);
  if (state.player.chain > 0) modules.push(`Spark ${state.player.chain}`);
  ui.module.textContent = modules.length ? modules.join(" | ") : "Core Rifle";
}

function getPointerX(event) {
  const rect = canvas.getBoundingClientRect();
  return clamp(event.clientX - rect.left, 38, state.w - 38);
}

canvas.addEventListener("pointerdown", (event) => {
  canvas.setPointerCapture(event.pointerId);
  state.input.pointerDown = true;
  state.input.targetX = getPointerX(event);
  if (!state.running && !state.upgradeOpen) startGame();
});

canvas.addEventListener("pointermove", (event) => {
  if (!state.input.pointerDown) return;
  state.input.targetX = getPointerX(event);
});

canvas.addEventListener("pointerup", () => {
  state.input.pointerDown = false;
  state.input.targetX = null;
});

window.addEventListener("keydown", (event) => {
  if (event.repeat) return;
  if (event.key === "ArrowLeft" || event.key.toLowerCase() === "a") state.input.left = true;
  if (event.key === "ArrowRight" || event.key.toLowerCase() === "d") state.input.right = true;
  if (event.key === " " || event.key.toLowerCase() === "p") togglePause();
  if (event.key.toLowerCase() === "r") resetGame();
});

window.addEventListener("keyup", (event) => {
  if (event.key === "ArrowLeft" || event.key.toLowerCase() === "a") state.input.left = false;
  if (event.key === "ArrowRight" || event.key.toLowerCase() === "d") state.input.right = false;
});

ui.start.addEventListener("click", startGame);
ui.messageBtn.addEventListener("click", () => {
  if (state.paused) {
    togglePause();
  } else {
    startGame();
  }
});
ui.pause.addEventListener("click", togglePause);
ui.restart.addEventListener("click", resetGame);

let last = performance.now();
function frame(now) {
  const delta = Math.min(0.033, (now - last) / 1000 || 0);
  last = now;
  update(delta);
  draw();
  requestAnimationFrame(frame);
}

resetGame();
resize();
window.addEventListener("resize", resize);
requestAnimationFrame(frame);
