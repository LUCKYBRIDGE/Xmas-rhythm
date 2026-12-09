// Screen layout preferences for the world delivery preview: what is folded away and how big the map is.
export const LAYOUT_KEY = "santa-world-layout-v1";

export const DEFAULT_LAYOUT = Object.freeze({
  view: "page", // "page" | "map": the map fills the screen and the panel floats over it.
  drawer: true, // Floating panel open while the map is enlarged.
  list: true, // Destination list (sort and results) unfolded.
  route: true, // Multi-destination route unfolded.
  overlays: true, // Legend and hints drawn over the map.
  pins: false, // House pins for small or delivered regions. Off so the map stays clear.
  disputes: "medal", // "medal" follows the claimants' medals, "red" stays red, "sparkle" always twinkles.
});

export const DISPUTE_MODES = Object.freeze(["medal", "red", "sparkle"]);

export function readLayout(storage) {
  try {
    const saved = JSON.parse(storage?.getItem(LAYOUT_KEY) ?? "null");
    if (!saved || typeof saved !== "object") return { ...DEFAULT_LAYOUT };
    const layout = { ...DEFAULT_LAYOUT };
    for (const key of Object.keys(DEFAULT_LAYOUT)) {
      if (typeof saved[key] === typeof DEFAULT_LAYOUT[key]) layout[key] = saved[key];
    }
    if (!["page", "map"].includes(layout.view)) layout.view = DEFAULT_LAYOUT.view;
    if (!DISPUTE_MODES.includes(layout.disputes)) layout.disputes = DEFAULT_LAYOUT.disputes;
    return layout;
  } catch {
    return { ...DEFAULT_LAYOUT };
  }
}

export function saveLayout(storage, layout) {
  try {
    storage?.setItem(LAYOUT_KEY, JSON.stringify(layout));
  } catch {
    // Private browsing can refuse storage; the layout then lasts for this visit only.
  }
}
