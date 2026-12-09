import { deliveryStyle, earnedMilestone, formatPercent, MILESTONES, nextMilestone, quoteDelivery, territoryMedal } from "./dispatch-rules.mjs";
import { orderBatch, putOrder, reservedAmount } from "./dispatch-batch.mjs";
import { createReception } from "./dispatch-receive.mjs";

import { regions, REGION_FIELDS } from "./data/regions.mjs";
import { compareRegions, regionMetric, SORTS } from "./dispatch-regions.mjs";

const rows = regions.map(values => Object.fromEntries(REGION_FIELDS.map((field, index) => [field, values[index]])));
const get = id => document.getElementById(id);
const format = new Intl.NumberFormat("ko-KR").format;
const systemMotion = matchMedia("(prefers-reduced-motion: reduce)");
const normalize = value => value.normalize("NFKC").replace(/\s+/g, "").toLowerCase();
const arrivalSound = { first: "good", ten: "great", half: "great", complete: "perfect" };
const medalLabel = { bronze: "동색 영토", silver: "은색 영토", gold: "금색 영토" };

function playSound(sound, volume) {
  if (!get("sound").checked) return;
  const audio = new Audio("../../assets/audio/" + sound + ".ogg");
  audio.volume = volume;
  audio.play().catch(() => {});
}

function createMilestoneMarkers() {
  return MILESTONES.map(level => {
    const marker = document.createElement("li");
    marker.style.setProperty("--marker", level.percent + "%");
    const symbol = document.createElement("i");
    symbol.setAttribute("aria-hidden", "true");
    symbol.textContent = level.symbol;
    marker.append(symbol, level.percent + "%");
    get("milestones").append(marker);
    return { ...level, marker };
  });
}

function setup(fixture, createDeliveryMap) {
  const places = rows.map(place => ({ ...place, target: place.children }));
  for (const [id, [children]] of Object.entries(fixture.population.samples)) {
    if (places.find(place => place.id === id)?.target !== children) throw new Error("Region data differs from the UN fixture: " + id);
  }
  const initialReady = fixture.wallet.steps.find(([op]) => op === "delivery")[2][1];
  const markers = createMilestoneMarkers();
  let sort = { key: "population", descending: true };
  let state = { place: places.find(place => place.id === "798"), ready: initialReady, sent: {}, dispatched: 0, stage: "ready", award: null };
  let orders = [];
  let route;
  let routeSummary;
  let currentFlight;
  const reception = createReception(get("world-receive"));

  const motion = get("motion");
  const reduceMotion = () => motion.checked || systemMotion.matches;
  function syncMotion() {
    motion.disabled = systemMotion.matches;
    document.body.dataset.motion = reduceMotion() ? "reduce" : "normal";
    if (reduceMotion() && state.stage === "flying") get("skip").click();
  }
  const syncSystemMotion = () => {
    if (systemMotion.matches) motion.checked = true;
    syncMotion();
  };
  syncSystemMotion();
  motion.addEventListener("change", syncMotion);
  systemMotion.addEventListener("change", syncSystemMotion);

  const map = createDeliveryMap(get("world-map"), {
    places, onSelect: id => select(id),
    onCamera: ({ zoom }) => { get("zoom-value").textContent = Math.round(zoom * 100) + "%"; },
  });
  const placeButtons = new Map(places.map(place => {
    const button = document.createElement("button");
    button.type = "button";
    const rank = document.createElement("b");
    const label = document.createElement("span");
    const region = document.createElement("small");
    const metric = document.createElement("em");
    const stat = document.createElement("small");
    rank.className = "place-rank";
    label.className = "place-label";
    region.className = "place-area";
    metric.className = "place-metric";
    stat.className = "place-stat";
    label.textContent = place.name;
    region.textContent = place.region;
    label.append(region);
    button.append(rank, label, metric, stat);
    button.addEventListener("click", () => select(place.id, true));
    return [place.id, { button, rank, metric, stat }];
  }));

  function quantity() {
    return quoteDelivery(get("amount").value, {
      ready: state.ready - (route ? 0 : reservedAmount(orders, state.place.id)),
      sent: state.sent[state.place.id] || 0, target: state.place.target,
    });
  }

  function orderPlaces() {
    const option = SORTS[sort.key];
    const ordered = [...places].sort((first, second) => compareRegions(first, second, sort));
    let rank = 0;
    for (const place of ordered) {
      const { button, rank: rankLabel, metric } = placeButtons.get(place.id);
      const value = place[sort.key];
      const measured = sort.key === "name" || value !== null;
      rank += measured ? 1 : 0;
      rankLabel.textContent = measured ? String(rank) : "–";
      metric.textContent = sort.key === "name" ? "" : regionMetric(sort.key, value);
      metric.dataset.missing = String(!measured);
      button.setAttribute("aria-label", place.name + ", " + (measured ? rank + "위" : "자료 없음")
        + (sort.key === "name" ? "" : ", " + option.label + " " + regionMetric(sort.key, value)));
      get("places").append(button);
    }
    get("sort-order").textContent = sort.descending ? "높은 순 ↓" : "낮은 순 ↑";
    if (sort.key === "name") get("sort-order").textContent = sort.descending ? "하→가 ↓" : "가→하 ↑";
    get("sort-order").setAttribute("aria-label", "정렬 방향: " + (sort.descending ? "내림차순" : "오름차순"));
    get("sort-note").textContent = option.source + " · 자료가 없는 곳은 맨 아래";
    renderPlaces();
  }

  function renderPlaces() {
    const query = normalize(get("search").value);
    let visible = 0;
    for (const place of places) {
      const { button, stat } = placeButtons.get(place.id);
      const sent = state.sent[place.id] || 0;
      const matches = [place.name, place.region, ...place.aliases.split(" ")].some(term => normalize(term).includes(query));
      visible += matches ? 1 : 0;
      button.hidden = !matches;
      button.disabled = state.stage === "flying";
      button.setAttribute("aria-pressed", String(place.id === state.place.id));
      stat.textContent = sent === place.target ? "✓ 완료" : formatPercent(sent, place.target);
    }
    get("empty").hidden = visible > 0;
    get("place-count").textContent = query ? visible + "곳 찾음" : places.length + "곳";
  }

  function scrollToSelected() {
    placeButtons.get(state.place.id)?.button.scrollIntoView({ block: "nearest" });
  }

  function renderGauges(sent, projected) {
    const target = state.place.target;
    const percent = formatPercent(sent, target);
    get("ready").textContent = format(state.ready);
    get("delivered").textContent = format(state.dispatched);
    get("sack-fill").style.width = (state.ready * 100 / initialReady) + "%";
    get("sack-capacity").textContent = "처음 " + format(initialReady) + "개";
    get("percent").textContent = percent;
    const medal = territoryMedal(sent, target);
    get("territory-status").dataset.medal = medal || "";
    get("territory-status").textContent = medalLabel[medal] || "";
    get("territory-status").hidden = !medal;
    get("progress").max = target;
    get("progress").value = sent;
    get("progress").setAttribute("aria-valuetext", percent);
    get("region-fill").style.width = (sent * 100 / target) + "%";
    get("region-projected").style.width = (projected * 100 / target) + "%";
    get("sent").textContent = format(sent) + "개";
    get("target").textContent = format(target) + "명";
    for (const level of markers) {
      const reached = sent * 100 >= target * level.percent;
      level.marker.dataset.achieved = String(reached);
      level.marker.dataset.new = String(state.award?.id === level.id);
      level.marker.setAttribute("aria-label", level.percent + "% " + (reached ? "달성" : "미달성"));
    }
  }

  function renderForm({ raw, amount, limit, remaining, valid, projected }, goal) {
    const tier = valid ? deliveryStyle(amount) : null;
    get("limit").textContent = "최대 " + format(limit) + "개 · 남은 인원 " + format(remaining) + "명";
    get("next").disabled = !goal || goal.amount > limit;
    get("ten").disabled = limit < 10000;
    get("hundred").disabled = limit < 100000;
    get("max").disabled = limit === 0;
    get("max").textContent = limit && limit === remaining ? "남은 인원 채우기" : "최대로";
    get("send").disabled = !valid || orders.length > 0;
    get("send").textContent = valid ? format(amount) + "개 보내기" : "선물 보내기";
    get("route-jump").hidden = orders.length === 0;
    get("route-jump").textContent = "경로에 " + orders.length + "곳 · 한꺼번에 보내기 ↓";
    get("amount").disabled = limit === 0;
    get("amount").setAttribute("aria-invalid", String(!!raw && !valid));
    get("route-add").disabled = !valid;
    get("route-add").textContent = orders.some(({ id }) => id === state.place.id) ? "경로 수량 바꾸기" : "이 나라를 경로에 담기";
    get("error").textContent = remaining === 0 ? "이곳의 어린이 배달을 완료했어요."
      : limit === 0 ? "보낼 선물이 모두 도착했어요."
      : raw && !valid ? "1개부터 " + format(limit) + "개까지 정수로 입력해 주세요." : "";
    get("flight-preview").hidden = !tier;
    get("tier-label").textContent = tier?.title || "";
    get("projected-label").textContent = tier ? "도착 후 " + formatPercent(projected, state.place.target) : "";
  }

  function render() {
    const order = quantity();
    const goal = nextMilestone(order.sent, state.place.target);
    const busy = state.stage === "flying";
    const ready = state.stage === "ready";
    get("place-name").textContent = state.place.name;
    get("place-region").textContent = state.place.region;
    renderGauges(order.sent, ready ? order.projected : order.sent);
    get("next-goal").textContent = goal
      ? "다음 별 " + goal.percent + "%까지 " + format(goal.amount) + "개 남음"
      : "모든 배달 별을 밝혔어요.";
    renderForm(order, goal);
    get("search").disabled = busy;
    get("map-search").hidden = busy;
    get("form").hidden = !ready;
    get("flight").hidden = !busy;
    get("skip").hidden = !busy;
    get("receipt").hidden = state.stage !== "arrived";
    get("more").hidden = order.limit === 0;
    for (const id of ["zoom-in", "zoom-out", "zoom-reset"]) get(id).disabled = busy;
    renderPlaces();
    renderRoute();
  }

  function select(id, center = false) {
    if (state.stage === "flying") return;
    const place = places.find(place => place.id === id);
    if (!place) return;
    state = { ...state, place, stage: "ready", award: null };
    get("map-phase").textContent = place.name + " 선택";
    get("arrival-banner").hidden = true;
    get("amount").value = "";
    if (center) map.focusOn(id);
    else map.select(id);
    render();
  }

  function setAmount(amount) {
    if (amount > 0) get("amount").value = format(amount);
    render();
  }

  function showArrival(place, amount, award, instant) {
    const banner = get("arrival-banner");
    banner.dataset.milestone = award?.id || "";
    banner.dataset.instant = String(instant);
    get("arrival-symbol").textContent = award?.symbol || "✓";
    get("arrival-title").textContent = award?.title || "선물이 도착했어요";
    get("arrival-count").textContent = place.name + " · " + format(amount) + "개";
    banner.hidden = false;
  }

  function renderRoute() {
    const entries = route?.entries ?? orders;
    const status = get("route-status");
    const list = get("route-list");
    const camera = get("camera-strip");
    const focused = document.activeElement?.dataset.routeId;
    list.replaceChildren();
    camera.replaceChildren();
    for (const order of entries) {
      const place = places.find(({ id }) => id === order.id);
      const button = document.createElement("button");
      button.type = "button";
      if (route) {
        const landed = route.done.includes(order.id);
        const selected = route.active === order.id;
        button.textContent = place.name + (landed ? " · 도착" : " · " + format(order.amount) + "개");
        button.dataset.routeId = order.id;
        button.disabled = landed && !selected;
        button.setAttribute("aria-pressed", String(selected));
        button.onclick = () => switchRouteCamera(order.id);
        camera.append(button);
        if (focused === order.id && !button.disabled) button.focus({ preventScroll: true });
      } else {
        button.textContent = place.name + " · " + format(order.amount) + "개 ×";
        button.setAttribute("aria-label", place.name + "을 경로에서 빼기");
        button.onclick = () => { orders = orders.filter(({ id }) => id !== order.id); render(); };
        list.append(button);
      }
    }
    camera.hidden = !route;
    get("route-priority").disabled = state.stage === "flying";
    get("route-launch").disabled = !orders.length || state.stage === "flying";
    status.textContent = route ? route.done.length + " / " + entries.length + "곳 도착"
      : orders.length ? orders.length + "곳 · 총 " + format(reservedAmount(orders)) + "개를 담았어요."
      : routeSummary || "나라별 수량을 정한 뒤 경로에 담으세요.";
  }

  function switchRouteCamera(id) {
    if (!route || route.active === id || route.done.includes(id)) return;
    currentFlight?.cancel();
    startRouteScene(id, true);
  }

  function startRouteScene(id, inTransit = false) {
    const order = route.entries.find(entry => entry.id === id);
    const place = places.find(entry => entry.id === id);
    route = { ...route, active: id };
    state = { ...state, place, stage: "ready", award: null };
    get("amount").value = format(order.amount);
    animateDelivery(place, order.amount, state.sent[id] || 0, inTransit);
  }

  function send(event) {
    event.preventDefault();
    const { sent, amount, valid } = quantity();
    if (state.stage !== "ready" || !valid || orders.length) return;
    animateDelivery(state.place, amount, sent);
  }

  function animateDelivery(place, amount, sent, inTransit = false) {
    const nextSent = sent + amount;
    const award = earnedMilestone(sent, nextSent, place.target);
    const tier = deliveryStyle(amount);
    const reducedMotion = reduceMotion();
    let settled = false;
    let skipped = false;
    let anchors;
    const clearScene = () => {
      reception.stop();
      get("rain-caption").hidden = true;
      delete get("map-frame").dataset.rain;
      delete get("map-frame").dataset.cinematic;
    };
    currentFlight = { cancel() { map.cancel(); clearScene(); } };
    get("arrival-banner").hidden = true;
    state = { ...state, stage: "flying" };
    get("flight-tier").textContent = tier.title;
    get("flight-detail").textContent = place.name + " · " + format(amount) + "개 배달 중";
    get("map-phase").textContent = "출발 · " + place.name;
    render();
    if (!reducedMotion) {
      if (tier.id === "large") get("map-frame").dataset.cinematic = "true";
      const compact = matchMedia("(max-width: 820px), (max-height: 540px)").matches;
      get("world-map").closest(".map-panel").scrollIntoView({ block: compact ? "start" : "nearest" });
      get("skip").focus({ preventScroll: true });
    }
    get("skip").onclick = () => { skipped = true; map.skip(); };
    const phases = { flight: "이동 중 · " + place.name, drop: place.name + " · " + tier.title,
      receive: place.name + " · 아이들이 선물을 받아요", arrival: place.name + " 도착" };
    function settle() {
      if (settled) return;
      settled = true;
      state = { ...state, ready: state.ready - amount, dispatched: state.dispatched + amount,
        sent: { ...state.sent, [place.id]: nextSent }, award };
      if (route) route = { ...route, done: [...route.done, place.id] };
      map.markDelivered(place.id, { medal: territoryMedal(nextSent, place.target),
        milestone: earnedMilestone(0, nextSent, place.target)?.id, instant: reducedMotion || skipped });
      get("rain-caption").hidden = true;
      delete get("map-frame").dataset.rain;
      showArrival(place, amount, award, reducedMotion || skipped);
      get("flight-detail").textContent = place.name + " · " + format(amount) + "개 도착";
      playSound(arrivalSound[award?.id] || "good", 0.4);
      render();
    }
    map.play({
      id: place.id, amount, reducedMotion, milestone: award?.id ?? null, inTransit,
      onReceiveLayout: layout => { anchors = layout.anchors; reception.position(anchors); },
      onPhase: phase => {
        get("map-phase").textContent = phases[phase];
        if (phase === "drop" && tier.id !== "small") {
          get("map-frame").dataset.rain = tier.id;
          get("rain-title").textContent = tier.title;
          get("rain-amount").textContent = format(amount) + "개";
          get("rain-caption").hidden = false;
          playSound("release", 0.22);
        }
        if (phase === "receive" && !skipped && !reducedMotion) {
          get("rain-caption").hidden = true;
          reception.play({ amount, milestone: award?.id, anchors });
        }
        if (phase === "arrival") settle();
      },
      onFinish: () => {
        if (state.stage !== "flying") return;
        settle();
        clearScene();
        currentFlight = undefined;
        if (route) {
          const next = route.entries.find(({ id }) => !route.done.includes(id));
          if (next) { startRouteScene(next.id, true); return; }
          routeSummary = route.done.length + "곳에 선물 " + format(reservedAmount(route.entries)) + "개가 모두 도착했어요.";
          route = undefined;
        }
        state = { ...state, stage: "arrived" };
        get("map-phase").textContent = place.name + " 도착";
        const receipt = get("receipt");
        receipt.dataset.milestone = award?.id || "";
        get("receipt-title").textContent = place.name + "에 도착!";
        const milestone = get("receipt-milestone");
        milestone.hidden = !award;
        milestone.textContent = award?.title || "";
        get("receipt-amount").textContent = format(amount) + "개";
        get("receipt-ready").textContent = format(state.ready) + "개";
        render();
        receipt.focus();
      },
    });
  }

  get("sort-key").addEventListener("change", event => {
    sort = { key: event.target.value, descending: SORTS[event.target.value].descending };
    orderPlaces();
    scrollToSelected();
  });
  get("sort-order").addEventListener("click", () => {
    sort = { ...sort, descending: !sort.descending };
    orderPlaces();
    scrollToSelected();
  });
  get("search").addEventListener("input", renderPlaces);
  get("search").addEventListener("keydown", event => {
    if (event.isComposing || event.keyCode === 229) return;
    const first = get("places").querySelector("button:not([hidden])");
    if (!first) return;
    if (event.key === "ArrowDown") {
      event.preventDefault();
      first.focus();
    } else if (event.key === "Enter") {
      event.preventDefault();
      first.click();
    }
  });
  get("map-search").addEventListener("click", () => get("search").focus());
  get("amount").addEventListener("input", render);
  get("form").addEventListener("submit", send);
  get("route-add").addEventListener("click", () => {
    if (state.stage !== "ready") return;
    const { amount, sent, valid } = quantity();
    if (!valid) return;
    const updated = putOrder(orders, { id: state.place.id, amount, sent, target: state.place.target }, state.ready);
    if (updated.error) return;
    orders = updated.orders;
    routeSummary = undefined;
    render();
  });
  get("route-launch").addEventListener("click", () => {
    if (state.stage === "flying" || !orders.length) return;
    route = { entries: orderBatch(orders, get("route-priority").value), done: [], active: null };
    orders = [];
    startRouteScene(route.entries[0].id);
  });
  get("next").addEventListener("click", () => setAmount(nextMilestone(quantity().sent, state.place.target)?.amount));
  get("ten").addEventListener("click", () => setAmount(10000));
  get("hundred").addEventListener("click", () => setAmount(100000));
  get("max").addEventListener("click", () => setAmount(quantity().limit));
  get("more").addEventListener("click", () => {
    select(state.place.id);
    get("amount").focus();
  });
  get("again").addEventListener("click", () => {
    get("search").value = "";
    select(state.place.id);
    get("search").focus();
  });
  get("zoom-in").addEventListener("click", () => map.zoomBy(1.45));
  get("zoom-out").addEventListener("click", () => map.zoomBy(1 / 1.45));
  get("zoom-reset").addEventListener("click", () => map.resetView());
  const boundaryGuide = get("map-boundary-guide");
  const guideButton = get("open-boundary-guide");
  guideButton.addEventListener("click", () => {
    boundaryGuide.open = !boundaryGuide.open;
    guideButton.setAttribute("aria-expanded", String(boundaryGuide.open));
    if (boundaryGuide.open) boundaryGuide.scrollIntoView({ block: "nearest" });
  });
  boundaryGuide.addEventListener("toggle", () => guideButton.setAttribute("aria-expanded", String(boundaryGuide.open)));
  const preview = new URLSearchParams(location.search).get("show");
  const rainPreview = preview === "gift-rain";
  if (preview === "world-route") {
    const amounts = { "410": 100000, "798": 3632, "768": 10000 };
    orders = places.filter(({ id }) => amounts[id]).map(({ id, target }) => ({ id, target, amount: amounts[id], sent: 0 }));
  }
  orderPlaces();
  select(rainPreview ? "410" : state.place.id);
  scrollToSelected();
  setAmount(rainPreview ? 100000 : orders[0]?.amount ?? nextMilestone(0, state.place.target)?.amount);
}

try {
  const [response, { createDeliveryMap }] = await Promise.all([
    fetch("./examples.json"), import("./dispatch-map.mjs"),
  ]);
  if (!response.ok) throw new Error("World delivery examples are unavailable.");
  const fixture = await response.json();
  setup(fixture, createDeliveryMap);
  get("load-status").hidden = true;
  get("atlas").hidden = false;
  const notice = get("map-notice");
  notice.addEventListener("close", () => get("world-map").focus({ preventScroll: true }), { once: true });
  notice.showModal();
} catch (error) {
  console.error(error);
  get("load-status").textContent = "세계지도를 불러오지 못했어요. 페이지를 새로고침해 주세요.";
}
