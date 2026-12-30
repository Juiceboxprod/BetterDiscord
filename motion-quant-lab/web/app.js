const $ = id => document.getElementById(id);
const money = n => n == null ? "—" : "$" + Number(n).toLocaleString("en-US", {minimumFractionDigits: 2, maximumFractionDigits: 2});
let coin = "BTC", state = null, audio = null, muted = false, seq = 0, formKey = "";
const lastKey = {};

function store(k, v) {
  if (v === undefined) return localStorage.getItem("mql-" + k);
  localStorage.setItem("mql-" + k, v);
}

/* ---------- sounds and effects ---------- */
function tone(freq, at, len = 0.18, type = "triangle") {
  if (!audio || muted) return;
  const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime + at;
  o.type = type; o.frequency.value = freq;
  g.gain.setValueAtTime(0.22, t); g.gain.exponentialRampToValueAtTime(0.001, t + len);
  o.connect(g).connect(audio.destination); o.start(t); o.stop(t + len);
}
const sounds = {
  BUY: () => [0, 1, 2].forEach(r => [880, 1175, 1568].forEach((f, i) => tone(f, r * 0.5 + i * 0.1))),
  SELL: () => [0, 1, 2].forEach(r => { tone(660, r * 0.4, 0.2, "square"); tone(440, r * 0.4 + 0.18, 0.2, "square"); }),
  yay: () => [523, 659, 784, 1047, 784, 1047].forEach((f, i) => tone(f, i * 0.11, 0.3)),
  logged: () => { tone(523, 0); tone(392, 0.15); },
};
function confetti() {
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const c = $("fx"), x = c.getContext("2d");
  c.width = innerWidth; c.height = innerHeight;
  const bits = Array.from({length: 160}, () => ({
    x: innerWidth / 2, y: innerHeight / 2, vx: (Math.random() - 0.5) * 16, vy: -Math.random() * 15 - 3,
    color: ["#19e68c", "#ffd23f", "#ff4d6d", "#7aa2ff"][Math.floor(Math.random() * 4)]}));
  let frames = 0;
  (function draw() {
    x.clearRect(0, 0, c.width, c.height);
    if (++frames > 110) return;
    for (const b of bits) { b.vy += 0.4; b.x += b.vx; b.y += b.vy; x.fillStyle = b.color; x.fillRect(b.x, b.y, 8, 8); }
    requestAnimationFrame(draw);
  })();
}
function alarm(action, name) {
  const h = $("hero");
  h.classList.remove("flashBUY", "flashSELL"); void h.offsetWidth; h.classList.add("flash" + action);
  sounds[action]();
  if (window.Notification && Notification.permission === "granted")
    new Notification(`${action} ${name}`, {body: "Motion Quant Lab signal. Open the app for the reason."});
}

/* ---------- data ---------- */
async function getState(c, rule) {
  const r = await fetch(`/api/state?coin=${c}&rule=${rule}`);
  if (!r.ok) throw new Error("server error " + r.status);
  return r.json();
}
/* Both coins are watched. An open trade is judged by the rule it was opened with. */
async function refresh() {
  const mine = ++seq, rule = $("rule").value;
  try {
    const all = {};
    for (const c of ["BTC", "ETH"]) {
      let s = await getState(c, rule);
      if (s.trade && s.trade.rule !== rule) s = await getState(c, s.trade.rule);
      all[c] = s;
    }
    if (mine !== seq) return;
    for (const [c, s] of Object.entries(all)) {
      const a = s.signal.action, key = `${s.rule}|${s.signal.key}`;
      if (lastKey[c] !== key && (a === "BUY" || a === "SELL") && $("start").hidden) {
        // A SELL only rings when you actually hold the coin.
        if (a === "BUY" || s.trade) { alarm(a, c); lastKey[c] = key; }
      }
    }
    state = all[coin];
    render();
    document.title = Object.values(all).map(s => `${s.coin} ${s.signal.action}`).join(" · ");
  } catch (e) {
    if (mine !== seq) return;
    state = null;
    $("mode").textContent = "⚠️ Lost contact with the app. Check your Alpaca account directly."; $("mode").className = "";
    $("hero").className = "card WAIT"; $("signal").textContent = "WAIT";
    $("price").textContent = "—"; $("age").textContent = "";
    $("why").replaceChildren(el("li", "Lost contact with the app. Is its window still open?"));
  }
}
function el(tag, text, cls) {
  const e = document.createElement(tag);
  if (text != null) e.textContent = text;
  if (cls) e.className = cls;
  return e;
}

function render() {
  const s = state, sig = s.signal;
  $("hero").className = `card ${sig.action} ${[...$("hero").classList].filter(c => c.startsWith("flash")).join(" ")}`;
  $("signal").textContent = sig.action === "BUY" || sig.action === "SELL" ? sig.action + "!" : sig.action;
  $("price").textContent = money(s.price);
  $("age").textContent = s.price == null ? "no live price" : `${s.coin} · ${s.source} · ${Math.max(0, s.quote_age)}s ago`;
  $("why").replaceChildren(...sig.why.map(w => el("li", w)));
  if (s.rule !== $("rule").value) $("why").append(el("li", `Judged by the ${s.rule} rule you bought with.`, "dim"));
  renderForm(); renderLive(); drawChart(); renderScore();
  $("foot").textContent = `Forward log: ${s.forward_days} coin-days recorded live. Signals use closed daily candles, so they change at most once a day; your stop is checked against the live price while this app is open.`;
}

/* ---------- logging real trades ---------- */
function renderForm() {
  const t = state.trade, key = coin + (t ? t.id : "buy");
  document.querySelectorAll(".buyOnly").forEach(e => e.hidden = !!t);
  $("formTitle").textContent = t ? `I sold my ${coin} (real money)` : `I bought ${coin} (real money)`;
  $("priceLabel").textContent = t ? "Price you got" : "Price you paid";
  $("submit").textContent = t ? "Log my sell 💰" : "Log my buy 🎉";
  if (key !== formKey) { $("form").reset(); $("error").textContent = ""; formKey = key; }
  $("fStop").placeholder = t ? "" : state.signal.stop || "";
  renderSuggestion();
}
function renderSuggestion() {
  if (!state) return;
  const p = state.price, stop = +$("fStop").value || state.signal.stop, bank = +$("bankroll").value, risk = +$("risk").value;
  let text = "Enter your money above for a suggested size.";
  if (state.trade) text = `Open: ${money(state.trade.dollars)} bought at ${money(state.trade.buy_price)}. Stop ${money(state.trade.stop)}.`;
  else if (!p || !stop || state.signal.stale) text = "No suggestion without current data.";
  else if (bank > 0 && risk > 0 && risk <= 100 && stop > 0 && stop < p) {
    const loss = (p - stop) / p + 0.01, dollars = Math.min(bank, bank * risk / 100 / loss);
    text = `${state.signal.action === "BUY" ? "Suggested" : "No buy signal. If you buy anyway"}: spend about ${money(dollars)}, stop at ${money(stop)}. ` +
           `A sale at the stop loses about ${money(dollars * loss)} with costs; a fast drop can lose more.`;
  }
  $("suggest").textContent = text;
}
$("form").addEventListener("submit", async e => {
  e.preventDefault();
  if (!state) return;
  const t = state.trade;
  const body = {coin, rule: $("rule").value, price: $("fPrice").value, fee: $("fFee").value,
                dollars: $("fDollars").value, stop: $("fStop").value || $("fStop").placeholder};
  $("submit").disabled = true;
  try {
    const r = await fetch(t ? "/api/sell" : "/api/buy",
      {method: "POST", headers: {"Content-Type": "application/json", "X-MQL": "1"}, body: JSON.stringify(body)});
    const j = await r.json();
    if (!r.ok) { $("error").textContent = j.error; return; }
    if (!t || j.pnl > 0) { sounds.yay(); confetti(); } else sounds.logged();
    formKey = "";
    await refresh();
  } finally { $("submit").disabled = false; }
});

/* ---------- real orders through Alpaca ---------- */
let busy = false, liveError = "", known = null;
async function post(path, body) {
  const r = await fetch(path, {method: "POST", headers: {"Content-Type": "application/json", "X-MQL": "1"}, body: JSON.stringify(body)});
  const j = await r.json();
  if (!r.ok) throw new Error(j.error);
  return j;
}
const MODES = {
  real: "🔴 REAL MONEY: the buttons here spend your actual cash",
  practice: "🔵 PRACTICE: Alpaca practice account, no real money moves",
  off: "⚪ NOT CONNECTED: this screen cannot spend money (you can log trades made elsewhere)",
};
function showMode(a) {
  const mode = !a.connected ? "off" : a.paper ? "practice" : "real";
  $("mode").textContent = MODES[mode] + (a.auto ? " · 🤖 AUTO IS ON" : "");
  $("mode").className = document.body.className = mode;
  $("scoreTitle").textContent = mode === "practice" ? "Practice scoreboard" : "Real money scoreboard";
}
function renderLive() {
  const a = state.account, t = state.trade;
  showMode(a);
  $("live").hidden = !a.connected; $("connectHint").hidden = a.connected;
  $("manual").hidden = a.connected && (!t || (t.broker && !liveError.includes("by hand")));
  celebrate(state.trades);
  if (!a.connected) return;
  $("liveTitle").textContent = `Alpaca ${a.paper ? "PRACTICE" : "REAL MONEY"} · cash ${money(a.cash)}`;
  if (!$("dollars").value && document.activeElement !== $("dollars")) $("dollars").value = a.dollars || "";
  $("order").textContent = `${t ? "SELL" : "BUY"} ${coin} NOW ${a.paper ? "(practice)" : "(real $)"}`;
  $("order").classList.toggle("sell", !!t);
  $("order").disabled = busy || (t ? !t.broker : state.signal.stale);
  $("auto").textContent = `🤖 Auto trade: ${a.auto ? "ON (" + a.auto_rule + ")" : "OFF"}`;
  $("auto").classList.toggle("on", a.auto);
  const stop = t && t.broker ? (t.stop_cid ? `Stop order at ${money(t.stop)} is at Alpaca.` : `No stop order at Alpaca! ${t.stop_error || ""}`) : "";
  const own = a.auto && t && t.broker && !t.auto ? "Auto will not sell this one: you bought it yourself." : "";
  $("liveNote").textContent = [liveError, a.error, a.note, own, stop].filter(Boolean).join(" ");
}
/* Ring for trades made while watching, including automatic ones. */
function celebrate(trades) {
  const now = new Map(trades.filter(t => t.broker).map(t => [t.id, t]));
  if (known && !$("start").hidden) return;
  if (known) for (const [id, t] of now) {
    const old = known.get(id);
    if (!old || (!old.closed && t.closed)) {
      if (!t.closed || t.pnl > 0) { sounds.yay(); confetti(); } else sounds.logged();
    }
  }
  known = now;
}
$("order").onclick = async () => {
  busy = true; liveError = ""; $("order").disabled = true;
  try {
    await post("/api/order", {coin, rule: $("rule").value, side: state.trade ? "sell" : "buy", dollars: $("dollars").value});
  } catch (e) { liveError = e.message; }
  busy = false;
  await refresh();
};
$("auto").onclick = async () => {
  const on = !state.account.auto, kind = state.account.paper ? "PRACTICE" : "REAL MONEY", rule = $("rule").value, dollars = $("dollars").value;
  if (on && !confirm(`Auto trade ${kind} orders with the ${rule} rule?\n\nUp to $${dollars || 0} per coin, without asking again. ` +
      `If it says BUY now, it buys right away. This rule failed testing and you can lose money.`)) return;
  liveError = "";
  try { await post("/api/auto", {on, rule, dollars}); } catch (e) { liveError = e.message; }
  await refresh();
};

/* ---------- scoreboard ---------- */
function renderScore() {
  const s = state.stats;
  $("stats").replaceChildren(...[
    ["Profit / loss", money(s.total_pnl), s.total_pnl > 0 ? "up" : s.total_pnl < 0 ? "down" : ""],
    ["Trades closed", s.closed], ["Winners", s.wins], ["Followed-the-signal streak 🔥", s.streak],
  ].map(([label, value, cls]) => { const d = el("div", label, "dim"); d.append(el("b", value, cls || "")); return d; }));
  $("cards").replaceChildren(...state.trades.map(t => {
    const d = el("div", null, "trade");
    d.append(el("b", t.closed ? `${t.coin} closed: ${money(t.pnl)} (${t.r}× planned risk)` : `${t.coin} open`,
                t.closed ? (t.pnl > 0 ? "up" : "down") : ""));
    d.append(el("div", `${new Date(t.opened * 1000).toLocaleDateString()} · bought ${money(t.buy_price)}` +
                       (t.closed ? ` · sold ${money(t.sell_price)} · fees ${money(t.buy_fee + t.sell_fee)}` : ` · stop ${money(t.stop)}`)));
    d.append(el("div", `Signal at buy: ${t.signal_at_buy}${t.closed ? " · at sell: " + t.signal_at_sell : ""}`, "dim"));
    d.append(el("div", t.why_at_buy[0], "dim"));
    return d;
  }));
  if (!state.trades.length) $("cards").replaceChildren(el("p", "No trades yet. Your review cards show up here.", "dim"));
}

/* ---------- chart ---------- */
function drawChart() {
  const c = $("chart"), x = c.getContext("2d"), pts = state.chart, ratio = devicePixelRatio || 1;
  const w = c.clientWidth, h = 260;
  c.width = w * ratio; c.height = h * ratio; c.style.height = h + "px"; x.scale(ratio, ratio);
  if (!pts.length) { x.fillStyle = "#a49cc9"; x.fillText("No price data.", 10, 20); c.onmousemove = null; return; }
  const marks = state.markers.filter(m => m.date >= pts[0].date);
  const all = pts.map(p => p.close).concat(marks.map(m => m.price));
  const lo = Math.min(...all), hi = Math.max(...all);
  const X = i => 8 + i * (w - 80) / (pts.length - 1), Y = v => 16 + (h - 32) * (1 - (v - lo) / (hi - lo || 1));
  x.strokeStyle = "#7aa2ff"; x.lineWidth = 2; x.beginPath();
  pts.forEach((p, i) => i ? x.lineTo(X(i), Y(p.close)) : x.moveTo(X(i), Y(p.close))); x.stroke();
  x.fillStyle = "#a49cc9"; x.font = "11px sans-serif";
  x.fillText(money(hi), w - 68, 20); x.fillText(money(lo), w - 68, h - 14);
  for (const m of marks) {
    const i = pts.findIndex(p => p.date === m.date); if (i < 0) continue;
    const buy = m.side === "BUY", px = X(i), py = Y(m.price) + (buy ? 8 : -8), d = buy ? 1 : -1;
    x.fillStyle = buy ? "#19e68c" : "#ff4d6d";
    x.beginPath(); x.moveTo(px, py - 7 * d); x.lineTo(px - 6, py + 5 * d); x.lineTo(px + 6, py + 5 * d); x.fill();
  }
  c.onmousemove = e => {
    const i = Math.max(0, Math.min(pts.length - 1, Math.round((e.offsetX - 8) / ((w - 80) / (pts.length - 1)))));
    const m = marks.find(m => m.date === pts[i].date);
    $("tip").textContent = `${pts[i].date}: closed ${money(pts[i].close)}` + (m ? ` · rule ${m.side} at open ${money(m.price)}` : "");
  };
}

async function evidence() {
  const data = await (await fetch("/api/evidence")).json();
  const pct = v => (v >= 0 ? "+" : "") + Math.round(v * 100) + "%";
  const table = el("table"), head = el("tr");
  ["Rule", "Coin", "Rule made", "Just holding made", "Worst drop", "Passed?"].forEach(t => head.append(el("th", t)));
  table.append(head);
  for (const [rule, coins] of Object.entries(data.rules))
    for (const [c, v] of Object.entries(coins)) {
      const h = v.holdout, tr = el("tr");
      [$("rule").querySelector(`[value=${rule}]`).textContent, c, pct(h.rule.net_return), pct(h.hold.net_return),
       Math.round(h.rule.max_drawdown * 100) + "%", h.passes ? "Yes" : "No"].forEach(t => tr.append(el("td", t)));
      table.append(tr);
    }
  $("evidence").replaceChildren(el("p", data.qualified.length ? "Passed: " + data.qualified.join(", ")
    : "No rule passed. Some made money, but none clearly beat simply holding after allowing for luck."), table);
}

/* ---------- wiring ---------- */
$("go").onclick = () => {
  audio = new (window.AudioContext || window.webkitAudioContext)();
  $("start").hidden = true; sounds.yay();
  if (window.Notification && Notification.permission === "default") Notification.requestPermission();
  refresh();
};
$("coins").onclick = e => {
  if (!e.target.dataset.coin) return;
  coin = e.target.dataset.coin;
  [...$("coins").children].forEach(b => b.classList.toggle("on", b === e.target));
  refresh();
};
$("rule").value = store("rule") || "trend";
$("rule").onchange = () => { store("rule", $("rule").value); refresh(); };
$("sound").onclick = () => { muted = !muted; $("sound").textContent = muted ? "🔇 Muted" : "🔊 Sound on"; };
$("test").onclick = () => { sounds.BUY(); setTimeout(sounds.SELL, 1700); };
for (const id of ["bankroll", "risk"]) {
  $(id).value = store(id) || (id === "risk" ? 2 : "");
  $(id).oninput = () => { store(id, $(id).value); renderSuggestion(); };
}
$("fStop").oninput = renderSuggestion;
evidence();
refresh();
setInterval(refresh, 15000);
addEventListener("resize", () => state && drawChart());
