// Sorting and labels for the destination list. Regions without a figure always sit at the bottom.

export const SORTS = {
  population: { label: "인구", descending: true, source: "UN 세계인구전망 2024 · 2026년 추계" },
  children: { label: "어린이 인구", descending: true, source: "UN 2026년 추계 · 만 0~17세" },
  area: { label: "면적", descending: true, source: "세계은행 국토 면적 · 최신 연도" },
  name: { label: "가나다", descending: false, source: "한국어 이름순" },
  gdp: { label: "총 GDP", descending: true, source: "세계은행 2025년 · 미국 달러" },
  gdpPerCapita: { label: "1인당 GDP", descending: true, source: "세계은행 2025년 · 미국 달러" },
};

const collator = new Intl.Collator("ko-KR");
const compact = new Intl.NumberFormat("ko-KR", { notation: "compact", maximumFractionDigits: 1 });
const whole = new Intl.NumberFormat("ko-KR");

export function compareRegions(first, second, { key, descending }) {
  if (key === "name") {
    const order = collator.compare(first.name, second.name);
    return descending ? -order : order;
  }
  const [a, b] = [first[key], second[key]];
  if (a === null || b === null) {
    if (a === b) return collator.compare(first.name, second.name);
    return a === null ? 1 : -1;
  }
  return (descending ? b - a : a - b) || collator.compare(first.name, second.name);
}

export function regionMetric(key, value) {
  if (value === null || value === undefined) return "자료 없음";
  if (key === "population" || key === "children") return (value >= 10000 ? compact.format(value) : whole.format(value)) + "명";
  if (key === "area") return (value >= 10000 ? compact.format(value) : whole.format(value)) + "㎢";
  if (key === "gdp") return "$" + compact.format(value);
  if (key === "gdpPerCapita") return "$" + whole.format(value);
  return "";
}
