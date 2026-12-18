// Bidirectional Web UI <-> Godot 4 Bridge (Villa Cosecha 3D)
// Renders the exact original Villa Cosecha HTML/CSS UI floating over Godot's 3D <canvas>.

(function () {
  const queue = [];
  let catalog = null;
  let state = {
    coins: 380, gems: 25, xp: 0, xp_need: 25, level: 1, wave: 1,
    season: 'Primavera', is_night: false, casa_lvl: 1, granero_lvl: 1,
    granero_used: 0, granero_cap: 140, land_expansions: 0, weapon_idx: -1,
    active_tool: 'plant', selected_crop: 'trigo', selected_building: 'canon',
    quality: 'high', muted: false, inv: {}, orders: [], spells_stock: {},
    talents: { agronomo: 0, industrial: 0, comandante: 0 },
    stats: {}, claimed_achievements: {}, discovered_muts: [],
    guardian_seals: [], relics: [], whale_progress: 0, whale_rescued: false,
    fertilizer_stock: 5, horse_wins: 0, boss: {}
  };

  let fishTimer = null;
  let fishVal = 50;
  let fishDir = 1;
  let currentSheet = null;
  let buildCat = 'farm';

  // Load full Villa Cosecha catalog JSON
  fetch('villa_cosecha_data.json')
    .then(r => r.json())
    .then(d => { catalog = d; })
    .catch(() => {});

  // ---- PUBLIC BRIDGE API: Web -> Godot 4 ----
  window.godotSend = function (action, payload) {
    const json = payload ? JSON.stringify(payload) : '{}';
    if (window.godotReady && typeof window._godotReceive === 'function') {
      window._godotReceive(action, json);
    } else {
      queue.push([action, json]);
    }
  };

  window.hideLoadingScreen = function () {
    const ld = document.getElementById('loading');
    if (!ld || ld.dataset.closing === '1') return;
    ld.dataset.closing = '1';
    ld.classList.add('out');
    ld.style.pointerEvents = 'none';
    setTimeout(() => { if (ld.parentNode) ld.remove(); }, 550);
  };

  window.onGodotReady = function () {
    window.hideLoadingScreen();
    while (queue.length) {
      const [a, p] = queue.shift();
      if (typeof window._godotReceive === 'function') window._godotReceive(a, p);
    }
    window.godotSend('request_sync');
  };

  // ---- PUBLIC BRIDGE API: Godot 4 -> Web ----
  window.onGodotEvent = function (type, payload) {
    if (type === 'state_sync') {
      state = Object.assign(state, payload);
      renderHud();
      if (currentSheet && currentSheet !== 'fishing') openSheet(currentSheet, true);
    } else if (type === 'toast') {
      showToast(payload.msg || '', payload.color);
    } else if (type === 'building_selected') {
      openBuildingSheet(payload);
    } else if (type === 'plot_selected') {
      // Optional quick feedback handled by Godot 3D floating text
    }
  };

  function itemName(id) {
    if (catalog && catalog.ITEMS && catalog.ITEMS[id]) return catalog.ITEMS[id].name || id;
    if (catalog && catalog.CROPS && catalog.CROPS[id]) return catalog.CROPS[id].name || id;
    if (catalog && catalog.MUTS && catalog.MUTS[id]) return catalog.MUTS[id].name || id;
    return id;
  }
  function itemEmoji(id) {
    if (catalog && catalog.ITEMS && catalog.ITEMS[id]) return catalog.ITEMS[id].e || '📦';
    if (catalog && catalog.CROPS && catalog.CROPS[id]) return catalog.CROPS[id].e || '🌱';
    if (catalog && catalog.MUTS && catalog.MUTS[id]) return catalog.MUTS[id].e || '🧬';
    return '📦';
  }
  function itemPrice(id) {
    if (catalog && catalog.ITEMS && catalog.ITEMS[id]) return catalog.ITEMS[id].price || 10;
    return 10;
  }

  function showToast(msg) {
    const box = document.getElementById('toasts');
    if (!box) return;
    const el = document.createElement('div');
    el.className = 'toast';
    el.textContent = msg;
    box.appendChild(el);
    setTimeout(() => { el.style.opacity = '0'; setTimeout(() => el.remove(), 350); }, 3600);
  }

  function renderHud() {
    const set = (id, v) => { const e = document.getElementById(id); if (e) e.textContent = v; };
    set('v-lvl', state.level);
    set('v-coins', state.coins);
    set('v-gems', state.gems);
    set('v-inv', state.granero_used + '/' + state.granero_cap);
    set('v-heart', '100%');
    set('v-troph', state.wave);

    const xpFill = document.getElementById('xpfill');
    if (xpFill) xpFill.style.width = Math.min(100, Math.round((state.xp / Math.max(1, state.xp_need)) * 100)) + '%';

    const env = document.getElementById('env');
    if (env) env.textContent = (state.is_night ? '🌙 ' : '☀️ ') + state.season;

    // Active tool / placement bar
    const pb = document.getElementById('placebar');
    const pn = document.getElementById('place-name');
    if (pb && pn) {
      if (state.active_tool === 'build' || state.active_tool === 'plow') {
        pb.classList.add('on');
        pn.textContent = state.active_tool === 'plow' ? '⛏ Arar Parcela ($15)' : ('🏗 Construir: ' + ((catalog && catalog.BUILD && catalog.BUILD[state.selected_building]?.name) || state.selected_building));
      } else {
        pb.classList.remove('on');
      }
    }

    // Active brush indicator
    const br = document.getElementById('brush');
    if (br) {
      let txt = '';
      if (state.active_tool === 'plant') txt = itemEmoji(state.selected_crop) + ' Sembrar: ' + itemName(state.selected_crop);
      else if (state.active_tool === 'water') txt = '💧 Regadera (x2)';
      else if (state.active_tool === 'fertilize') txt = '🌿 Fertilizante (' + state.fertilizer_stock + ')';
      br.textContent = txt;
      br.classList.toggle('on', !!txt);
    }

    // Epic Boss HUD Bar
    const bh = document.getElementById('boss-hud');
    if (bh) {
      if (state.boss && state.boss.name) {
        const b = state.boss;
        const pct = Math.max(0, Math.min(100, Math.round((b.hp / Math.max(1, b.max_hp)) * 100)));
        const arm = b.armor > 0 ? ('🛡 Armadura: ' + b.armor) : '⚡ ARMADURA ROTA (x2)';
        bh.classList.add('on');
        bh.innerHTML = `<div style="background:rgba(46,12,32,.92);border:2px solid #ffd34d;border-radius:14px;padding:8px 14px;color:#fff9e6;min-width:290px;text-align:center;box-shadow:0 6px 18px rgba(0,0,0,.45)">
          <div style="font-weight:700;color:#ffd34d">☠ ${b.name} · Fase ${b.phase} · ${arm}</div>
          <div style="background:#2a1420;height:14px;border-radius:8px;overflow:hidden;margin-top:5px"><div style="background:linear-gradient(90deg,#e74c3c,#ff9f43);height:100%;width:${pct}%"></div></div>
          <div style="font-size:11px;margin-top:3px">${b.hp} / ${b.max_hp} HP · Toca al Boss o usa 🚀 Cohete / ❄ Hielo</div>
        </div>`;
      } else {
        bh.classList.remove('on');
        bh.innerHTML = '';
      }
    }
  }

  // ---- SHEET / MODAL ENGINE (Uses original #sheet .sheet-card) ----
  function showSheetHtml(html, name) {
    currentSheet = name || null;
    if (fishTimer) { clearInterval(fishTimer); fishTimer = null; }
    const sheet = document.getElementById('sheet');
    const body = document.getElementById('sheet-body');
    if (!sheet || !body) return;
    body.innerHTML = html;
    sheet.classList.add('on');
  }

  function closeSheet() {
    currentSheet = null;
    if (fishTimer) { clearInterval(fishTimer); fishTimer = null; }
    const sheet = document.getElementById('sheet');
    if (sheet) sheet.classList.remove('on');
  }

  function openSheet(which, silent) {
    if (!silent) window.godotSend('request_sync');
    if (which === 'shop') renderShopSheet();
    else if (which === 'inv') renderInvSheet();
    else if (which === 'orders') renderOrdersSheet();
    else if (which === 'raid') renderRaidSheet();
    else if (which === 'family') renderFamilySheet();
    else if (which === 'settings') renderSettingsSheet();
    else if (which === 'fishing') renderFishingSheet();
    else if (which === 'smith') renderSmithSheet();
    else if (which === 'spin') renderSpinSheet();
    else if (which === 'quests') renderAchievementsSheet();
  }

  function renderShopSheet() {
    const crops = (catalog && catalog.CROPS) || {};
    let cropBtns = Object.keys(crops).map(cid => {
      const c = crops[cid];
      return `<button class="btn small" style="margin:3px" onclick="window.__vcPickCrop('${cid}')">${c.e || '🌱'} ${c.name} ($${c.cost})</button>`;
    }).join('');

    const catKeys = {
      farm: Object.keys((catalog && catalog.TREES) || {}).concat(['aspersor', 'colmena', 'regadera_ballena']),
      pens: Object.keys((catalog && catalog.PENS) || {}),
      factories: Object.keys((catalog && catalog.MACHINES) || {}),
      defense: ['muro', 'canon', 'faro', 'trampa', 'caseta']
    };
    const buildBtns = (catKeys[buildCat] || []).map(bk => {
      const info = (catalog && catalog.BUILD && catalog.BUILD[bk]) || { name: bk, cost: 95 };
      return `<button class="btn small" style="margin:3px" onclick="window.__vcBuild('${bk}')">🏗 ${info.name} ($${info.cost || 95})</button>`;
    }).join('');

    showSheetHtml(`
      <h2>🌻 Tienda de Villa Cosecha</h2>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px">
        <button class="btn small" onclick="window.godotSend('select_tool',{tool:'water'});window.__vcClose()">💧 Regar</button>
        <button class="btn small" onclick="window.godotSend('select_tool',{tool:'fertilize'});window.__vcClose()">🌿 Fertilizar (${state.fertilizer_stock})</button>
        <button class="btn small" onclick="window.godotSend('select_tool',{tool:'plow'});window.__vcClose()">⛏ Arar Parcela ($15)</button>
        <button class="btn small" onclick="window.godotSend('expand_land')">🪧 Expandir Valle (#${state.land_expansions + 1})</button>
      </div>
      <h3>🌾 Semillas (27 Cultivos)</h3>
      <div style="display:flex;flex-wrap:wrap;margin-bottom:12px">${cropBtns}</div>
      <h3>🏗 Construir Edificios</h3>
      <div style="display:flex;gap:6px;margin-bottom:8px">
        <button class="btn small ghost" onclick="window.__vcBuildCat('farm')">🌳 Árboles/Granja</button>
        <button class="btn small ghost" onclick="window.__vcBuildCat('pens')">🐄 Corrales (4)</button>
        <button class="btn small ghost" onclick="window.__vcBuildCat('factories')">🏭 Fábricas (14)</button>
        <button class="btn small ghost" onclick="window.__vcBuildCat('defense')">🛡 Defensas</button>
      </div>
      <div style="display:flex;flex-wrap:wrap">${buildBtns}</div>
    `, 'shop');
  }

  function renderInvSheet() {
    const entries = Object.keys(state.inv || {});
    const rows = entries.length ? entries.map(id => {
      const q = state.inv[id];
      return `<div style="display:flex;justify-content:space-between;align-items:center;padding:5px 0;border-bottom:1px solid rgba(61,36,20,.15)">
        <span>${itemEmoji(id)} <b>${itemName(id)}</b> x${q} ($${itemPrice(id)} c/u)</span>
        <button class="btn small" onclick="window.godotSend('sell_item',{id:'${id}',qty:1})">Vender 1</button>
      </div>`;
    }).join('') : '<p>Tu granero está vacío. ¡Cosecha tus cultivos 3D!</p>';

    showSheetHtml(`
      <h2>📦 Granero e Inventario (${state.granero_used}/${state.granero_cap})</h2>
      <div style="display:flex;gap:8px;margin-bottom:10px">
        <button class="btn small" onclick="window.godotSend('sell_all')">💰 Vender Todo</button>
        <button class="btn small" onclick="window.godotSend('upgrade_granero')">⬆ Mejorar Granero (Nv.${state.granero_lvl})</button>
        <button class="btn small" onclick="window.godotSend('upgrade_casa')">🏠 Mejorar Casa (Nv.${state.casa_lvl})</button>
      </div>
      ${rows}
    `, 'inv');
  }

  function renderOrdersSheet() {
    const rows = (state.orders || []).map((o, i) => `
      <div style="background:#fff6cf;border:2px solid #ca763b;border-radius:12px;padding:10px;margin-bottom:8px;display:flex;justify-content:space-between;align-items:center">
        <div><b>${o.npc}</b> pide ${o.qty}x ${itemEmoji(o.item)} ${itemName(o.item)}<br><small>Recompensa: +${o.coins} 🪙, +${o.xp} XP${o.gems ? ' +' + o.gems + ' 💎' : ''}</small></div>
        <button class="btn small" onclick="window.godotSend('fulfill_order',{index:${i}})">Entregar</button>
      </div>`).join('');
    showSheetHtml(`
      <h2>📋 Tablón de Pedidos</h2>
      ${rows}
      <button class="btn small ghost" onclick="window.godotSend('refresh_orders')">🔄 Nuevos Pedidos</button>
    `, 'orders');
  }

  function renderRaidSheet() {
    const troops = (catalog && catalog.TROOPS) || {};
    const troopBtns = Object.keys(troops).map(tid => {
      const t = troops[tid];
      return `<button class="btn small" style="margin:3px" onclick="window.godotSend('recruit_troop',{id:'${tid}'})">🛡 ${t.name || tid} ($${t.cost || 80})</button>`;
    }).join('');
    showSheetHtml(`
      <h2>⚔ Combate, 8 Tropas, 4 Bosses y Ballena</h2>
      <h3>☠ Invocar Bosses Reales de Villa Cosecha (Oleada ${state.wave})</h3>
      <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px">
        <button class="btn small" onclick="window.godotSend('spawn_wave',{boss_idx:-1});window.__vcClose()">⚔ Oleada Normal</button>
        <button class="btn small red" onclick="window.godotSend('spawn_wave',{boss_idx:0});window.__vcClose()">💀 Rey Esqueleto</button>
        <button class="btn small red" onclick="window.godotSend('spawn_wave',{boss_idx:1});window.__vcClose()">👺 Rey Goblin</button>
        <button class="btn small red" onclick="window.godotSend('spawn_wave',{boss_idx:2});window.__vcClose()">🧟 Zombi Gigante</button>
        <button class="btn small red" onclick="window.godotSend('spawn_wave',{boss_idx:3});window.__vcClose()">🦑 Calamar Gigante</button>
      </div>
      <h3>✨ Poderes y Hechizos de Combate</h3>
      <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px">
        <button class="btn small" onclick="window.godotSend('use_skill',{skill:'tonico'})">🧪 Tónico (${state.spells_stock.tonico || 0})</button>
        <button class="btn small" onclick="window.godotSend('use_skill',{skill:'furia'})">🔥 Furia (${state.spells_stock.furia || 0})</button>
        <button class="btn small" onclick="window.godotSend('use_skill',{skill:'humo'})">💨 Humo (${state.spells_stock.humo || 0})</button>
        <button class="btn small" onclick="window.godotSend('use_skill',{skill:'ice'})">❄ Hielo ($45)</button>
        <button class="btn small" onclick="window.godotSend('use_skill',{skill:'rocket'})">🚀 Cohete ($60)</button>
      </div>
      <h3>🐳 Evento Cooperativo: La Ballena Encallada (${state.whale_progress}%)</h3>
      <button class="btn small" style="margin-bottom:10px" onclick="window.godotSend('feed_whale')">Aportar Comida ($40)</button>
      <h3>🛡 Reclutar Tropas (8 tipos)</h3>
      <div style="display:flex;flex-wrap:wrap">${troopBtns}</div>
    `, 'raid');
  }

  function renderSmithSheet() {
    const weapons = (catalog && catalog.WEAPONS) || [];
    const wHtml = weapons.map((w, i) => `
      <button class="btn small" style="margin:3px" onclick="window.godotSend('forge_weapon',{index:${i}})">
        ${w.e || '⚔'} ${w.name} (x${w.dmg}) ${state.weapon_idx === i ? '✓' : '$' + w.cost}
      </button>`).join('');
    const spells = (catalog && catalog.SPELLS) || {};
    const sHtml = Object.keys(spells).map(sid => {
      const s = spells[sid];
      return `<button class="btn small" style="margin:3px" onclick="window.godotSend('craft_spell',{id:'${sid}'})">${s.e} ${s.name} ($${s.coins})</button>`;
    }).join('');
    showSheetHtml(`
      <h2>⚒ Mina, Herrería y Alquimia</h2>
      <button class="btn" style="margin-bottom:10px" onclick="window.godotSend('mine_ore')">⛏ Extraer Minerales (Hierro/Cobre/Plata/Titanio)</button>
      <h3>⚔ Armas (5)</h3><div style="display:flex;flex-wrap:wrap;margin-bottom:10px">${wHtml}</div>
      <h3>🧪 Hechizos (3)</h3><div style="display:flex;flex-wrap:wrap">${sHtml}</div>
    `, 'smith');
  }

  function renderFishingSheet() {
    showSheetHtml(`
      <h2>🎣 Estanque de Pesca (7 Especies)</h2>
      <p>Pulsa <b>¡Pescar!</b> cuando la barra esté en la zona verde central (35%–68%).</p>
      <div style="background:#26384a;border-radius:10px;height:26px;overflow:hidden;position:relative;margin:12px 0">
        <div style="position:absolute;left:35%;width:33%;height:100%;background:rgba(91,227,122,.35)"></div>
        <div id="vc-fish-fill" style="background:#ffd34d;height:100%;width:50%"></div>
      </div>
      <button class="btn" onclick="window.__vcCatchFish()">🎣 ¡PESCAR AHORA!</button>
    `, 'fishing');
    fishVal = 50; fishDir = 1;
    fishTimer = setInterval(() => {
      fishVal += fishDir * 3.5;
      if (fishVal >= 100) { fishVal = 100; fishDir = -1; }
      else if (fishVal <= 0) { fishVal = 0; fishDir = 1; }
      const f = document.getElementById('vc-fish-fill');
      if (f) f.style.width = fishVal + '%';
    }, 35);
  }

  function renderFamilySheet() {
    showSheetHtml(`
      <h2>❤️ Familia, Guardianes, Hipódromo y Talentos</h2>
      <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:10px">
        <button class="btn small" onclick="window.godotSend('claim_guardian')">🦊 Sello Diario de 240 Guardianes (${state.guardian_seals.length}/240)</button>
        <button class="btn small" onclick="window.godotSend('race_horse')">🐎 Carrera de Caballos ($30 · Victorias: ${state.horse_wins})</button>
        <button class="btn small" onclick="window.__vcOpen('fishing')">🎣 Ir a Pescar</button>
        <button class="btn small" onclick="window.__vcOpen('smith')">⚒ Ir a Mina/Herrería</button>
      </div>
      <h3>🌟 Talentos</h3>
      <div style="display:flex;gap:6px">
        <button class="btn small" onclick="window.godotSend('buy_talent',{branch:'agronomo'})">🌱 Agrónomo Nv.${state.talents.agronomo || 0}</button>
        <button class="btn small" onclick="window.godotSend('buy_talent',{branch:'industrial'})">🏭 Industrial Nv.${state.talents.industrial || 0}</button>
        <button class="btn small" onclick="window.godotSend('buy_talent',{branch:'comandante'})">⚔ Comandante Nv.${state.talents.comandante || 0}</button>
      </div>
    `, 'family');
  }

  function renderSpinSheet() {
    showSheetHtml(`
      <h2>🎡 Ruleta Diaria de Villa Cosecha</h2>
      <p>Gira para ganar Monedas, Gemas 💎, Fertilizantes o XP.</p>
      <button class="btn" onclick="window.godotSend('daily_spin')">🎡 ¡GIRAR RULETA!</button>
    `, 'spin');
  }

  function renderAchievementsSheet() {
    const achs = (catalog && catalog.ACHIEVEMENTS) || [];
    const rows = achs.map(a => {
      const val = (state.stats && state.stats[a.stat]) || 0;
      const tiers = a.tiers.map((t, ti) => {
        const key = a.id + '_' + ti;
        const done = state.claimed_achievements && state.claimed_achievements[key];
        const ready = !done && val >= t;
        return `<button class="btn small" ${ready ? '' : 'disabled'} onclick="window.godotSend('claim_achievement',{id:'${a.id}',tier:${ti}})">${done ? '✓' : '+' + [1, 3, 8][ti] + '💎'}</button>`;
      }).join(' ');
      return `<div style="display:flex;justify-content:space-between;align-items:center;padding:6px 0;border-bottom:1px solid rgba(61,36,20,.15)">
        <span>${a.e} <b>${a.name}</b> (${val}/${a.tiers[0]})</span><div>${tiers}</div>
      </div>`;
    }).join('');
    showSheetHtml(`<h2>🏆 Logros y Mutaciones (${state.discovered_muts.length}/12)</h2>${rows}`, 'quests');
  }

  function renderSettingsSheet() {
    showSheetHtml(`
      <h2>⚙️ Ajustes de Villa Cosecha 3D</h2>
      <p>Calidad gráfica actual: <b>${(state.quality || 'high').toUpperCase()}</b> · Zoom con rueda para ver todo el valle.</p>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px">
        <button class="btn small" onclick="window.godotSend('set_quality',{quality:'low'})">Bajo (Móvil)</button>
        <button class="btn small" onclick="window.godotSend('set_quality',{quality:'medium'})">Medio</button>
        <button class="btn small" onclick="window.godotSend('set_quality',{quality:'high'})">Alto (Sombras)</button>
      </div>
      <div style="display:flex;gap:6px;flex-wrap:wrap">
        <button class="btn small" onclick="window.godotSend('cycle_day_night')">☀ Cambiar Día / Atardecer / Noche</button>
        <button class="btn small" onclick="window.godotSend('cycle_season')">🌸 Cambiar Estación</button>
        <button class="btn small" onclick="window.godotSend('toggle_mute')">${state.muted ? '🔇 Activar Audio' : '🔊 Silenciar Audio'}</button>
      </div>
    `, 'settings');
  }

  function openBuildingSheet(b) {
    if (b.type === 'granero' || b.type === 'mercado') return openSheet('inv');
    if (b.type === 'tablon') return openSheet('orders');
    if (b.type === 'estanque') return openSheet('fishing');
    if (b.type === 'herreria' || b.type === 'mina') return openSheet('smith');
    if (b.type === 'cuartel') return openSheet('raid');

    let extra = '';
    if (b.is_ready) {
      extra += `<button class="btn" style="margin-bottom:8px" onclick="window.godotSend('building_action',{op:'collect'})">★ RECOLECTAR PRODUCCIÓN ★</button>`;
    }
    if (b.is_pen) {
      extra += `<p>Animales: <b>${b.animals}</b></p>
        <div style="display:flex;gap:6px;margin-bottom:8px">
          <button class="btn small" onclick="window.godotSend('building_action',{op:'feed'})">🌾 Alimentar</button>
          <button class="btn small" onclick="window.godotSend('building_action',{op:'buy_animal'})">➕ Comprar Animal</button>
        </div>`;
    }
    if (b.is_machine && b.recipes && b.recipes.length) {
      extra += `<h3>🏭 Recetas de ${b.name}</h3><div style="display:flex;flex-wrap:wrap;gap:5px;margin-bottom:8px">` +
        b.recipes.map((r, i) => `<button class="btn small" onclick="window.godotSend('building_action',{op:'recipe',index:${i}})">${itemEmoji(r.out)} ${itemName(r.out)}</button>`).join('') + `</div>`;
    }
    showSheetHtml(`
      <h2>🏗 ${b.name} (Nivel ${b.level} / 6)</h2>
      ${extra}
      <button class="btn small" onclick="window.godotSend('building_action',{op:'upgrade'})">⬆ Mejorar a Nv.${b.level + 1} ($${b.upgrade_cost})</button>
    `, null);
  }

  // Global inline handlers
  window.__vcPickCrop = (cid) => { window.godotSend('select_tool', { tool: 'plant', crop: cid }); closeSheet(); };
  window.__vcBuild = (bk) => { window.godotSend('build_structure', { type: bk }); closeSheet(); };
  window.__vcBuildCat = (c) => { buildCat = c; renderShopSheet(); };
  window.__vcOpen = (w) => openSheet(w);
  window.__vcClose = closeSheet;
  window.__vcCatchFish = () => window.godotSend('fish_catch', { score: fishVal });

  // Bind original data-a buttons once DOM is ready
  document.addEventListener('DOMContentLoaded', () => {
    const sc = document.getElementById('sheet-close');
    if (sc) sc.addEventListener('click', closeSheet);

    document.body.addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-a]');
      if (!btn) return;
      const a = btn.getAttribute('data-a');
      const v = btn.getAttribute('data-v');
      if (a === 'nav') openSheet(v);
      else if (a === 'backpack') openSheet('inv');
      else if (a === 'placeNo') { window.godotSend('select_tool', { tool: 'plant' }); }
      else if (a === 'placeOk') { showToast('Haz clic en el terreno 3D para colocarlo.'); }
      else if (a === 'vg') openSheet('family');
      else if (a === 'openArcade') openSheet('fishing');
      else if (a === 'manual') openSheet('smith');
      else if (a === 'vallePage' || a === 'qtrackToggle') openSheet('quests');
      else if (a === 'bankCoins' || a === 'bankGems' || a === 'openPremiumStore') openSheet('shop');
      else if (a === 'openXmas') openSheet('raid');
      else if (a === 'edit') { window.godotSend('select_tool', { tool: 'plow' }); }
      else if (a === 'valleToggle') openSheet('family');
    });

    const env = document.getElementById('env');
    if (env) {
      env.style.pointerEvents = 'auto';
      env.style.cursor = 'pointer';
      env.addEventListener('click', () => window.godotSend('cycle_day_night'));
    }
  });
})();
