"""Build the world preview's compact cartographic layers from pinned Natural Earth files.

Territory follows Natural Earth's Republic of Korea point of view (POV) first. A
special line drawn inside one Korean-view area is dropped, matching the UN world
map, which does not separate breakaway or unrecognized entities from their state.
"""

import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen


REVISION = "9380cca83db5f9aef52d5e762765100745f84b27"
BASE_URL = f"https://raw.githubusercontent.com/nvkelso/natural-earth-vector/{REVISION}/geojson/"
DATA = Path(__file__).resolve().parent.parent / "planning/world/data"
OUTPUT = DATA / "boundary-lines.mjs"
COUNTRY_OUTPUT = DATA / "world-countries.mjs"
SOURCES = {
    "ne_50m_land": "e874b27a51d146452be360cafb3cc50c86001074a67d534113e6534682f9826b",
    "ne_50m_admin_0_boundary_lines_land": "2faac4f6b34386f3d21b6e018cf151f241f00e5c936d44dd17d7d9bfb147fa48",
    "ne_50m_admin_0_boundary_lines_disputed_areas": "1c4493dd213af9f02234f7385969b3b49a1095d6bbe80d90776af91ad442f396",
    "ne_10m_admin_0_disputed_areas": "9cafef8b7dfb6b164dc58f218f981f4ace9f716f6c03795d4c62d1ac9f3d50f5",
    "ne_10m_admin_0_countries_kor": "0dd7351fd445628d190d40a3f7b756fea21fd058e63e400ad498e4108ea0130c",
}
DROPPED = {"Unrecognized", "Admin-1 boundary"}
COUNTRY_TOLERANCE = 0.1
MIN_RING_SPAN = 0.4
# Islands kept at world scale whatever their size: Dokdo, Ulleungdo and the northwest islands.
KEEP_ISLANDS = {"KOR": ((131.866, 37.242), (130.86, 37.50), (124.68, 37.96), (125.70, 37.66))}
ORDINARY = "International boundary (verify)"
SPECIAL = {
    "Disputed (please verify)", "Line of control (please verify)",
    "Indefinite (please verify)", "Indeterminant frontier",
    "Claim boundary", "Breakaway", "Elusive frontier",
}


def load(name, source_dir):
    filename = name + ".geojson"
    if source_dir is None:
        with urlopen(BASE_URL + filename, timeout=30) as response:
            data = response.read()
    else:
        data = (source_dir / filename).read_bytes()
    if hashlib.sha256(data).hexdigest() != SOURCES[name]:
        raise ValueError(f"Natural Earth source digest differs: {filename}")
    return json.loads(data)["features"]


def segments(points):
    return zip(points, points[1:])


def segment_key(a, b):
    return tuple(sorted((a, b)))


def rounded(line):
    points = []
    for lon, lat in line:
        x, y = round(lon, 4), round(lat, 4)
        point = (int(x) if x == int(x) else x, int(y) if y == int(y) else y)
        if not points or points[-1] != point:
            points.append(point)
    return points


def distance_squared(point, start, end):
    dx, dy = end[0] - start[0], end[1] - start[1]
    offset_x, offset_y = point[0] - start[0], point[1] - start[1]
    length = dx * dx + dy * dy
    fraction = min(1, max(0, (offset_x * dx + offset_y * dy) / length)) if length else 0
    return (offset_x - dx * fraction) ** 2 + (offset_y - dy * fraction) ** 2


def simplify(points, tolerance):
    """Simplify a polyline while keeping endpoints. Preserve a narrow ring below."""
    end = len(points) - 1
    kept = {0, end}
    stack = [(0, end)]
    while stack:
        left, right = stack.pop()
        largest = tolerance * tolerance
        pivot = None
        for index in range(left + 1, right):
            distance = distance_squared(points[index], points[left], points[right])
            if distance > largest:
                largest, pivot = distance, index
        if pivot is not None:
            kept.add(pivot)
            stack.extend(((left, pivot), (pivot, right)))
    return [points[index] for index in sorted(kept)]


def flatten(points):
    return [dimension for point in points for dimension in point]


def polygon_parts(feature):
    geometry = feature["geometry"]
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"]
    raise ValueError(f"Unexpected polygon layer geometry: {geometry['type']}")


def encode_polygon(raw, tolerance):
    rings = []
    for raw_ring in raw:
        points = rounded(raw_ring)
        if len(points) < 4 or points[0] != points[-1]:
            raise ValueError("Polygon ring collapsed or is open")
        simple = simplify(points, tolerance)
        rings.append(flatten(simple if len(simple) >= 4 else points))
    return rings


def line_parts(feature):
    geometry = feature["geometry"]
    if geometry["type"] == "LineString":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiLineString":
        return geometry["coordinates"]
    raise ValueError(f"Unexpected line layer geometry: {geometry['type']}")


def without_segments(lines, blocked):
    for line in lines:
        run = line[:1]
        for first, second in segments(line):
            if segment_key(first, second) in blocked:
                if len(run) > 1:
                    yield run
                run = [second]
            else:
                run.append(second)
        if len(run) > 1:
            yield run


def korean_class(properties):
    """Natural Earth leaves a POV field blank where that view matches the default."""
    return properties.get("FCLASS_KO") or properties.get("FEATURECLA")


def ring_contains(ring, x, y):
    inside = False
    previous = ring[-1]
    for current in ring:
        if (current[1] > y) != (previous[1] > y):
            if x < (previous[0] - current[0]) * (y - current[1]) / (previous[1] - current[1]) + current[0]:
                inside = not inside
        previous = current
    return inside


class KoreanAreas:
    """Point lookup against the Korean-view Admin 0 polygons."""

    def __init__(self, features):
        self.parts = []
        for feature in features:
            code = feature["properties"]["ADM0_A3"]
            for part in polygon_parts(feature):
                xs = [point[0] for point in part[0]]
                ys = [point[1] for point in part[0]]
                self.parts.append((code, (min(xs), min(ys), max(xs), max(ys)), part))
        self.codes = {code for code, _, _ in self.parts}
        self.indeterminate = {feature["properties"]["ADM0_A3"] for feature in features
                              if feature["properties"]["TYPE"] == "Indeterminate"}
        self.size = {}
        for feature in features:
            code = feature["properties"]["ADM0_A3"]
            self.size[code] = self.size.get(code, 0) + polygon_area(feature)

    def at(self, x, y):
        for code, (left, bottom, right, top), rings in self.parts:
            if left <= x <= right and bottom <= y <= top and ring_contains(rings[0], x, y) \
                    and not any(ring_contains(hole, x, y) for hole in rings[1:]):
                return code
        return None


def same_area_on_both_sides(line, areas, offset=0.03):
    """Sample the line and report whether each side always lies in one Korean-view area."""
    samples = 0
    for first, second in list(segments(line))[:: max(1, len(line) // 6)]:
        dx, dy = second[0] - first[0], second[1] - first[1]
        length = (dx * dx + dy * dy) ** .5
        if not length:
            continue
        mx, my = (first[0] + second[0]) / 2, (first[1] + second[1]) / 2
        nx, ny = -dy / length * offset, dx / length * offset
        left, right = areas.at(mx + nx, my + ny), areas.at(mx - nx, my - ny)
        if left is None or right is None:
            continue
        if left != right:
            return False
        samples += 1
    return samples > 0


def classified_lines(features, areas, regular, special):
    for feature in features:
        properties = feature["properties"]
        classification = korean_class(properties)
        if classification in DROPPED:
            continue
        if classification == ORDINARY:
            target = regular
        elif classification in SPECIAL:
            target = special
        else:
            raise ValueError(f"Unrecognized Natural Earth boundary class: {classification}")
        for line in line_parts(feature):
            points = rounded(line)
            if len(points) > 1 and not same_area_on_both_sides(points, areas):
                target.append(points)


def boundary_layers(source_dir, areas):
    regular = []
    special = []
    classified_lines(load("ne_50m_admin_0_boundary_lines_land", source_dir), areas, regular, special)
    classified_lines(load("ne_50m_admin_0_boundary_lines_disputed_areas", source_dir), areas, regular, special)
    seen = set()
    unique_special = []
    for line in special:
        unique_special.extend(without_segments([line], seen))
        seen.update(segment_key(first, second) for first, second in segments(line))
    return [flatten(simplify(line, 0.006)) for line in without_segments(regular, seen)], [flatten(line) for line in unique_special]


def claimants(feature, areas):
    """Delivery areas that hold or claim this polygon in any Natural Earth point of view."""
    properties = feature["properties"]
    return sorted({value for key, value in properties.items() if key.startswith("ADM0_A3") and value in areas.codes})


def polygon_area(feature):
    total = 0
    for part in polygon_parts(feature):
        ring = part[0]
        total += abs(sum(ring[i][0] * ring[i - 1][1] - ring[i - 1][0] * ring[i][1] for i in range(len(ring)))) / 2
    return total


def dispute_kind(feature, areas):
    """Return "disputed", "neutral" or None for one Natural Earth disputed-area polygon.

    Korean territory, Dokdo included, is never shown as disputed. A polygon that is a
    delivery region's whole territory (Taiwan, Kosovo, Falklands...) keeps that
    region's own medal instead of a dispute colour.
    """
    owner = feature["properties"]["ADM0_A3_KO"]
    claims = claimants(feature, areas)
    if owner == "KOR" or "KOR" in claims:
        return None
    if owner not in areas.codes:
        return "disputed" if len(claims) >= 2 else "neutral"
    if len(claims) < 2 or owner in areas.indeterminate or polygon_area(feature) >= .8 * areas.size[owner]:
        return None
    return "disputed"


def ring_span(ring):
    xs, ys = ring[0::2], ring[1::2]
    return max(max(xs) - min(xs), max(ys) - min(ys))


def keeps_island(code, ring):
    xs, ys = ring[0::2], ring[1::2]
    return any(min(xs) - .02 <= x <= max(xs) + .02 and min(ys) - .02 <= y <= max(ys) + .02
               for x, y in KEEP_ISLANDS.get(code, ()))


def compact_ring(raw_ring, digits):
    points = [(round(lon, digits), round(lat, digits)) for lon, lat in raw_ring]
    return [point for index, point in enumerate(points) if not index or point != points[index - 1]]


def country_rows(features):
    """Compact Korean-view Admin 0 polygons, keeping every area's largest ring."""
    rows = []
    for feature in features:
        code = feature["properties"]["ADM0_A3"]
        rings = []
        for part in polygon_parts(feature):
            for raw_ring in part:
                points = compact_ring(raw_ring, 2)
                if len(points) < 4 and code in KEEP_ISLANDS:
                    points = compact_ring(raw_ring, 4)
                if len(points) < 4:
                    continue
                simple = simplify(points, COUNTRY_TOLERANCE)
                rings.append(flatten(simple if len(simple) >= 4 or code in KEEP_ISLANDS else points))
        if not rings:
            continue
        largest = max(rings, key=ring_span)
        kept = [ring for ring in rings
                if ring is largest or ring_span(ring) >= MIN_RING_SPAN or keeps_island(code, ring)]
        rows.append([code, kept])
    return rows


def generate(source_dir):
    korea = load("ne_10m_admin_0_countries_kor", source_dir)
    areas = KoreanAreas(korea)
    ordinary_lines, special_lines = boundary_layers(source_dir, areas)
    disputes = load("ne_10m_admin_0_disputed_areas", source_dir)
    return {
        "landRings": [encode_polygon(part, 0.023)
                      for feature in load("ne_50m_land", source_dir) for part in polygon_parts(feature)],
        "ordinaryLines": ordinary_lines,
        "specialLines": special_lines,
        "neutralRings": [encode_polygon(part, 0.003)
                         for feature in disputes if dispute_kind(feature, areas) == "neutral"
                         for part in polygon_parts(feature)],
        "disputedAreas": [[claimants(feature, areas), encode_polygon(part, 0.003)]
                          for feature in disputes if dispute_kind(feature, areas) == "disputed"
                          for part in polygon_parts(feature)],
    }, country_rows(korea)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, help="Use a directory of pinned GeoJSON inputs instead of HTTPS")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--country-output", type=Path, default=COUNTRY_OUTPUT)
    args = parser.parse_args()
    data, countries = generate(args.source_dir)
    with args.output.open("w", encoding="utf-8", newline="\n") as output:
        output.write("// Natural Earth public-domain cartography. See README.md.\n")
        output.write(f"// Generated by tools/world_boundary_data.py from {REVISION}.\n")
        for name, items in data.items():
            output.write(f"export const {name} = [\n")
            for item in items:
                output.write("  " + json.dumps(item, separators=(",", ":")) + ",\n")
            output.write("];\n")
    with args.country_output.open("w", encoding="utf-8", newline="\n") as output:
        output.write("// Natural Earth Admin 0 Countries 1:10m, Republic of Korea point of view (public domain). See README.md.\n")
        output.write(f"// Generated by tools/world_boundary_data.py from {REVISION}.\n")
        output.write("export const countries = [\n")
        for row in countries:
            output.write(json.dumps(row, separators=(",", ":")) + ",\n")
        output.write("];\n")
    print(", ".join(f"{name}={len(items)}" for name, items in data.items()), f"countries={len(countries)}")


if __name__ == "__main__":
    main()
