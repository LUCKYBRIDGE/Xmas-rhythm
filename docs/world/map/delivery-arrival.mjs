import { REGION_FIELDS, regions } from "./data/regions.mjs";
import { formatPercent, territoryMedal } from "./dispatch-rules.mjs";
import { drawArrivalMap } from "./delivery-arrival-map.mjs";
import { arrivalArt, createArrivalScene, ARRIVAL_DURATION_MS } from "./delivery-arrival-scene.mjs";
import { startArrivalPlayback } from "./delivery-arrival-playback.mjs";

let stylesheet;
function loadStyle() {
  if (stylesheet) return stylesheet;
  stylesheet = new Promise((resolve, reject) => {
    const link = document.createElement("link");
    link.rel = "stylesheet";
    link.href = new URL("./delivery-arrival.css", import.meta.url).href;
    link.onload = resolve;
    link.onerror = () => {
      link.remove();
      stylesheet = undefined;
      reject(new Error("배달 장면의 스타일을 불러오지 못했어요."));
    };
    document.head.append(link);
  });
  return stylesheet;
}

export function prepareDeliveryArrival() {
  return Promise.all([loadStyle(), arrivalArt().ready]);
}

function createPostcard({ areaId, name, amount, sent, target }) {
  const dialog = document.createElement("dialog");
  dialog.className = "arrival-dialog";
  dialog.setAttribute("aria-labelledby", "arrival-country");
  dialog.innerHTML = `
    <article class="arrival-card">
      <header class="arrival-heading">
        <div><p class="arrival-location"></p><h1 id="arrival-country"></h1></div>
        <div class="arrival-postmark" aria-hidden="true"><span>✦</span><b></b></div>
      </header>
      <div class="arrival-stage" aria-hidden="true">
        <canvas class="arrival-map"></canvas><canvas class="arrival-scene"></canvas>
      </div>
      <footer class="arrival-receipt">
        <div class="arrival-numbers">
          <p class="arrival-message" role="status"></p>
          <p class="arrival-count"><strong></strong><span>개</span></p>
          <p class="arrival-progress"></p>
        </div>
        <button type="button" class="arrival-action" autofocus><span></span><i aria-hidden="true">›</i></button>
      </footer>
    </article>`;
  const row = regions.find(region => region[REGION_FIELDS.indexOf("id")] === areaId);
  dialog.querySelector("#arrival-country").textContent = name;
  dialog.querySelector(".arrival-location").textContent = [row?.[REGION_FIELDS.indexOf("region")], "배달 목적지"].filter(Boolean).join("  /  ");
  dialog.querySelector(".arrival-postmark b").textContent = row?.[REGION_FIELDS.indexOf("iso3")] || "";
  dialog.querySelector(".arrival-count strong").textContent = amount.toLocaleString("ko-KR");
  dialog.querySelector(".arrival-progress").textContent = "어린이 누적 배달률 " + formatPercent(sent, target);
  return dialog;
}

// The caller supplies the acknowledged receipt and resumes Godot input after dismissal.
export async function showDeliveryArrival(receipt) {
  await loadStyle();
  const dialog = createPostcard(receipt);
  const action = dialog.querySelector(".arrival-action");
  const label = action.querySelector("span");
  const message = dialog.querySelector(".arrival-message");
  const motion = matchMedia("(prefers-reduced-motion: reduce)");
  const controller = new AbortController();
  const options = { signal: controller.signal };
  const medal = territoryMedal(receipt.sent, receipt.target);
  let scene, playback, observer, anchor;
  let received = false;
  const hasNewGifts = receipt.amount > 0;
  function receive() {
    received = true;
    dialog.classList.add("is-received");
    if (hasNewGifts) message.textContent = "아이들이 받은 선물";
    else if (receipt.sent >= receipt.target) message.textContent = "어린이들이 이미 모두 받았어요";
    else message.textContent = "이번에 도착한 선물이 없어요";
    label.textContent = "연주 결과 보기";
  }
  function startPlayback(still) {
    playback = startArrivalPlayback({
      duration: ARRIVAL_DURATION_MS, reducedMotion: still,
      draw: time => scene.draw(time, anchor), onReceive: receive,
    });
  }
  function skip() {
    if (playback) playback.skip();
    else startPlayback(true);
  }
  function activate() {
    if (received) dialog.close();
    else skip();
  }
  document.body.append(dialog);
  try {
    message.textContent = "산타가 전하는 선물";
    label.textContent = "건너뛰기";
    if (!hasNewGifts) {
      const count = dialog.querySelector(".arrival-count");
      if (receipt.heldForLater > 0) {
        count.classList.add("arrival-overflow");
        count.textContent = receipt.heldForLater.toLocaleString("ko-KR") + "개는 보낼 선물로 모았어요";
      } else count.hidden = true;
    }
    dialog.showModal();
    const stage = dialog.querySelector(".arrival-stage");
    const map = dialog.querySelector(".arrival-map");
    const drawMap = () => drawArrivalMap(map, receipt.areaId, medal);
    anchor = drawMap();
    const art = arrivalArt();
    scene = createArrivalScene(dialog.querySelector(".arrival-scene"), receipt.amount, art);
    let previousSize = stage.getBoundingClientRect();
    observer = new ResizeObserver(([entry]) => {
      const { width, height } = entry.contentRect;
      if (width === previousSize.width && height === previousSize.height) return;
      previousSize = entry.contentRect;
      anchor = drawMap();
      playback?.redraw();
    });
    observer.observe(stage);
    art.ready.then(() => {
      if (controller.signal.aborted) return;
      if (playback) playback.redraw();
      else startPlayback(receipt.reducedMotion || motion.matches);
    }).catch(() => { if (!controller.signal.aborted) skip(); });
    if (!hasNewGifts || receipt.reducedMotion || motion.matches) skip();
    motion.addEventListener("change", e => { if (e.matches) skip(); }, options);
    action.addEventListener("click", activate, options);
    dialog.addEventListener("cancel", e => { e.preventDefault(); activate(); }, options);
    // Game keys must stay inside the modal. Native button activation and Escape still work.
    for (const event of ["keydown", "keyup", "keypress"]) {
      dialog.addEventListener(event, e => e.stopPropagation(), options);
    }
    await new Promise(resolve => dialog.addEventListener("close", resolve, { once: true }));
  } finally {
    controller.abort();
    observer?.disconnect();
    playback?.stop();
    scene?.dispose();
    dialog.remove();
  }
}
