"""Build the world preview's 237 delivery regions with sortable statistics.

Population and children come from UN World Population Prospects 2024 (1 July 2026,
medium variant, with the January 2026 Togo update). GDP and GDP per capita are
World Bank 2025 values in current US dollars, because no 2026 figure exists yet.
Area is the latest World Bank surface area. A missing figure stays null; the map
lists those regions after every measured one.
"""

import argparse
import csv
from decimal import Decimal
import gzip
import hashlib
import io
import json
from pathlib import Path
import zipfile


ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "planning/world/data/regions.mjs"
SOURCE_DIR = ROOT / ".local/region-source"
BOUNDARY_DIR = ROOT / ".local/world-boundary-source"
COUNTRIES = ROOT / "planning/world/data/world-countries.mjs"
UN_BASE = "https://population.un.org/wpp/assets/Excel%20Files/1_Indicator%20(Standard)/"
WB_BASE = "https://api.worldbank.org/v2/country/all/indicator/"
SOURCES = {
    "age.csv.gz": ("31804a296b663716236cd26c46415271cc9386fb3b2be56aff6467ad32283dc8",
                   UN_BASE + "CSV_FILES/WPP2024_PopulationBySingleAgeSex_Medium_2024-2100.csv.gz"),
    "update.zip": ("eb7846bf5d937ee15060198e1130e770b885e58c24035b314966681ed929ca9f",
                   UN_BASE + "WPP2024_CSV_files_update.zip"),
    "wb-gdp.json": ("3911f7349278201ba13d99a8ee89028d3b6cc363ee99df366d2096523245acd6",
                    WB_BASE + "NY.GDP.MKTP.CD?format=json&per_page=20000&date=2025"),
    "wb-gdppc.json": ("3a088a4a19d5151a87637e52c42302cb63b06918133f1278eedb4e8ec9702709",
                      WB_BASE + "NY.GDP.PCAP.CD?format=json&per_page=20000&date=2025"),
    "wb-area.json": ("b23ba9ee2a0d8f657c718062680848a2bc9659df302de0dbcebff28871c8e421",
                     WB_BASE + "AG.SRF.TOTL.K2?format=json&per_page=20000&date=2015:2025"),
}
KOREA_VIEW = ("ne_10m_admin_0_countries_kor.geojson",
              "0dd7351fd445628d190d40a3f7b756fea21fd058e63e400ad498e4108ea0130c")

SUBREGIONS = {
    "5500": "중앙아시아", "5501": "남아시아", "906": "동아시아", "910": "동아프리카",
    "911": "중앙아프리카", "912": "북아프리카", "913": "남부 아프리카", "914": "서아프리카",
    "915": "카리브해", "916": "중앙아메리카", "918": "북아메리카", "920": "동남아시아",
    "922": "서아시아", "923": "동유럽", "924": "북유럽", "925": "남유럽", "926": "서유럽",
    "927": "오스트레일리아·뉴질랜드", "928": "멜라네시아", "931": "남아메리카",
    "954": "미크로네시아", "957": "폴리네시아",
}
# Common Korean names used by the Korean government where Natural Earth's label differs.
NAMES = {
    "CHN": "중국", "TWN": "대만", "PRK": "북한", "VAT": "바티칸", "TUR": "튀르키예",
    "AUS": "호주", "ZAF": "남아프리카공화국", "DMA": "도미니카연방", "DOM": "도미니카공화국",
    "CAF": "중앙아프리카공화국", "COG": "콩고공화국", "COD": "콩고민주공화국", "GNQ": "적도기니",
    "NCL": "뉴칼레도니아", "BES": "보네르·신트외스타티위스·사바", "GUF": "프랑스령 기아나",
    "GLP": "과들루프", "XKX": "코소보", "MTQ": "마르티니크", "MYT": "마요트", "REU": "레위니옹",
    "TKL": "토켈라우", "GGY": "건지", "JEY": "저지",
}
ALIASES = {
    "KOR": "한국 남한", "PRK": "조선 조선민주주의인민공화국", "TWN": "타이완 중화민국",
    "CHN": "중화인민공화국", "VAT": "교황청 바티칸시국", "USA": "미합중국", "GBR": "영국 연합왕국",
    "TUR": "터키", "AUS": "오스트레일리아", "PSE": "팔레스타인국",
}
# Natural Earth merges these regions into a larger state, or names them differently.
SHAPES = {"XKX": "KOS", "PSE": "PSX", "ESH": "SAH"}
POINTS = {
    "BES": (-68.26, 12.18), "GUF": (-53.1, 3.9), "GLP": (-61.55, 16.25), "MTQ": (-61.0, 14.65),
    "MYT": (45.15, -12.8), "REU": (55.53, -21.13), "TKL": (-171.85, -9.2),
    # Keep the preview's tuned landmarks for its original four destinations.
    "TUV": (179.196, -8.521), "KOR": (127.84, 36.18), "TGO": (1.03, 8.62), "VAT": (12.453, 41.903),
}
FIELDS = ["id", "iso3", "name", "region", "aliases", "code", "lon", "lat",
          "population", "children", "area", "gdp", "gdpPerCapita"]


def read(name, directory):
    data = (directory / name).read_bytes()
    digest = SOURCES[name][0] if name in SOURCES else KOREA_VIEW[1]
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Source digest differs: {name}")
    return data


def ages_2026(stream):
    """Return {LocID: (name, iso3, parent, {age: people})} for the 2026 medium variant."""
    places = {}
    for row in csv.DictReader(stream):
        if (row["Time"], row["Variant"], row["LocTypeID"]) != ("2026", "Medium", "4"):
            continue
        place = places.setdefault(row["LocID"].zfill(3), (row["Location"], row["ISO3_code"], row["ParentID"], {}))
        people = Decimal(row["PopTotal"]) * 1000
        if people != people.to_integral_value():
            raise ValueError((row["LocID"], row["AgeGrpStart"], people))
        place[3][int(row["AgeGrpStart"])] = int(people)
    return places


def population(directory):
    with gzip.open(io.BytesIO(read("age.csv.gz", directory)), "rt", encoding="utf-8-sig", newline="") as stream:
        places = ages_2026(stream)
    with zipfile.ZipFile(io.BytesIO(read("update.zip", directory))) as archive, \
            archive.open("WPP2024_PopulationBySingleAgeSex_Medium_Update.csv") as data:
        revised = ages_2026(io.TextIOWrapper(data, encoding="utf-8-sig", newline=""))
    if set(revised) != {"768"}:
        raise ValueError("The WPP update should only revise Togo")
    places.update(revised)
    if len(places) != 237 or any(set(ages) != set(range(101)) for *_, ages in places.values()):
        raise ValueError("WPP 2026 should list 237 locations with ages 0 to 100+")
    return places


def world_bank(name, directory):
    values = {}
    for row in json.loads(read(name, directory))[1]:
        if row["value"] is None:
            continue
        code, year = row["countryiso3code"], int(row["date"])
        if code and year > values.get(code, (0, None))[0]:
            values[code] = (year, row["value"])
    return values


def shape_codes():
    text = COUNTRIES.read_text(encoding="utf-8")
    return {line[2:5] for line in text.splitlines() if line.startswith('["')}


def korea_view(directory):
    features = json.loads(read(KOREA_VIEW[0], directory))["features"]
    lookup = {}
    for feature in features:
        properties = feature["properties"]
        for key in ("ADM0_A3", "ISO_A3", "ISO_A3_EH"):
            lookup.setdefault(properties[key], properties)
    return lookup


def generate(source_dir, boundary_dir):
    places = population(source_dir)
    gdp = world_bank("wb-gdp.json", source_dir)
    per_capita = world_bank("wb-gdppc.json", source_dir)
    area = world_bank("wb-area.json", source_dir)
    names = korea_view(boundary_dir)
    shapes = shape_codes()
    rows = []
    for location, (english, iso3, parent, ages) in sorted(places.items()):
        if parent not in SUBREGIONS:
            raise ValueError(f"Missing Korean subregion name for {parent}")
        natural_earth = names.get(SHAPES.get(iso3, iso3))
        name = NAMES.get(iso3) or (natural_earth and natural_earth["NAME_KO"])
        if not name:
            raise ValueError(f"Missing Korean name for {iso3} {english}")
        code = SHAPES.get(iso3, natural_earth and natural_earth["ADM0_A3"])
        lon, lat = POINTS.get(iso3) or (natural_earth["LABEL_X"], natural_earth["LABEL_Y"])
        aliases = {english, iso3, *ALIASES.get(iso3, "").split()}
        if natural_earth and natural_earth["NAME_KO"] != name:
            aliases.add(natural_earth["NAME_KO"])
        rows.append([
            location, iso3, name, SUBREGIONS[parent], " ".join(sorted(alias for alias in aliases if alias)),
            code if code in shapes else None, round(lon, 3), round(lat, 3),
            sum(ages.values()), sum(ages[age] for age in range(18)),
            round(area[iso3][1]) if iso3 in area else None,
            round(gdp[iso3][1]) if iso3 in gdp and gdp[iso3][0] == 2025 else None,
            round(per_capita[iso3][1]) if iso3 in per_capita and per_capita[iso3][0] == 2025 else None,
        ])
    years = {"area": sorted({year for year, _ in area.values()})}
    return rows, years


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=SOURCE_DIR)
    parser.add_argument("--boundary-dir", type=Path, default=BOUNDARY_DIR)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    rows, years = generate(args.source_dir, args.boundary_dir)
    with args.output.open("w", encoding="utf-8", newline="\n") as output:
        output.write("// Generated by tools/world_region_data.py. Sources: planning/world/data/README.md.\n")
        output.write("// UN WPP 2024 (2026-07-01, medium, Togo 2026-01 update) · World Bank WDI 2025 GDP · latest surface area.\n")
        output.write(f"export const REGION_FIELDS = {json.dumps(FIELDS)};\n")
        output.write("export const regions = [\n")
        for row in rows:
            output.write("  " + json.dumps(row, ensure_ascii=False, separators=(",", ":")) + ",\n")
        output.write("];\n")
    missing = {field: sum(row[index] is None for row in rows) for index, field in enumerate(FIELDS) if index >= 10}
    print(f"regions={len(rows)} missing={missing} areaYears={years['area'][0]}-{years['area'][-1]}")


if __name__ == "__main__":
    main()
