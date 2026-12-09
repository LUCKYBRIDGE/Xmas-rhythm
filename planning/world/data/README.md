# 세계 배달 시안 지도 자료

`world-countries.mjs`는 Natural Earth **Admin 0 – Countries, 1:10m, v5.1.1**의 **대한민국 관점(POV) 판** `ne_10m_admin_0_countries_kor`에서 만든 247개 지역 도형이다. 각 행은 `[ADM0_A3, [ring, ...]]`이고 링은 `[경도, 위도, ...]`다. 소수 둘째 자리로 반올림하고 0.1° 오차로 정점을 줄인다. 지역마다 가장 큰 링과 폭 0.4° 이상인 링을 남기며, 독도·울릉도·백령도·연평도는 크기와 관계없이 남긴다. [Natural Earth 자료 설명](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/) · [이용 조건](https://www.naturalearthdata.com/about/terms-of-use/)

원본은 커밋 `9380cca83db5f9aef52d5e762765100745f84b27`의 `geojson/ne_10m_admin_0_countries_kor.geojson`이다. [고정 원본](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_admin_0_countries_kor.geojson)

지도는 Equal Earth 구면 투영으로 그리고, 이 축척에서 경계가 빠진 투발루와 교황청은 독립 핀으로 표시한다. 국경 자료와 배달 대상 인구는 별도 출처를 사용한다. 237곳과 지도 도형을 연결하는 출시용 대응표는 [저장 계약](../contract.md)을 따른다. [Equal Earth 투영](https://proj.org/en/stable/operations/projections/eqearth.html)

배달 카메라가 내려갈 때는 `receiver-country-boundaries.mjs`의 Natural Earth **Admin 0 – Countries, 1:10m** 경계를 사용한다. 어린이와 선물의 도착점을 고르는 대한민국·토고·투발루·바티칸 도형은 모든 링을 소수 여섯 자리로 유지한다. 주변국 도형을 그릴 때는 0.024° 오차 기준으로 정점을 줄이고 소수 셋째 자리로 저장한다. 두 파일은 동일 커밋을 기준으로 한다. [1:10m 자료 설명](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-0-countries/) · [고정 원본](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_admin_0_countries.geojson)

투발루의 세계 보기에서 나라를 선택하면 확대는 1:10m 자료에 들어 있는 수도 푸나푸티의 육지 도형을 따라간다. 배달 시안이 투발루 전체에 보낸 수량은 나라별 영수증에 표시한다. [UNESCO 푸나푸티 자료](https://whc.unesco.org/en/tentativelists/6707/)

## 해안선과 경계

`boundary-lines.mjs`는 같은 Natural Earth 커밋의 1:50m 육지·육상 경계·분쟁 보조 경계와 1:10m 분쟁 구역 도형을 묶는다. 세계 보기의 육지와 해안선은 국가 채색과 독립된 레이어다. 일반 국경은 실선으로, 대한민국 관점 분류에서 통제선·미확정·주장선인 경계는 점선으로 그린다. 1:10m 분쟁 구역 중 대한민국 관점에서 어느 지역에도 속하지 않는 폴리곤만 메달색을 중립색과 사선 무늬로 덮고, 시각적 선물 착지점을 잡을 때 제외한다. 자세한 규칙은 아래 [영토 표기 기준](#영토-표기-기준)에 있다. 국가의 배달 합계와 대상 인구는 기존 자료를 따른다. [Natural Earth의 분쟁 경계 정책](https://www.naturalearthdata.com/about/disputed-boundaries-policy/)

지도 선은 자료가 해당 커밋에서 분류한 경계다. 게임은 전시 상태를 실시간으로 추적하거나 전황에 따라 배달을 막지 않는다. 세계지도 표기의 참고 자료는 유엔 지리정보팀의 2026년 7월 세계지도다. 앱에 포함한 도형은 Natural Earth에서 가져왔다. [유엔 공식 세계지도](https://www.un.org/geospatial/en/content/map-world-1) · [유엔 경계 데이터 이용 조건](https://developers.google.com/earth-engine/datasets/catalog/UN_Geodata_BNDA_simplified_current)

`python3 tools/world_boundary_data.py`로 다시 만든다. 도구는 네 원본의 SHA-256을 검증한 뒤 세계 보기에서 필요한 정점만 남긴다. 동일한 구간이 일반 경계와 분쟁 경계에 들어 있으면 점선 레이어에만 남긴다.

## 영토 표기 기준

세계지도는 **대한민국 정부 관점을 먼저, 유엔(UN) 세계지도를 다음으로** 따른다. 국가로 승인되지 않았더라도 고유한 문화와 제도를 갖춘 지역(대만·홍콩·마카오·팔레스타인·서사하라·코소보·포클랜드 제도 등)은 별도 배달 지역으로 둔다. 이 지도는 국가의 영역을 확정하는 지도가 아니며, 세계지도에 처음 들어갈 때 같은 내용을 안내한다.

| 대상 | 표시 |
| --- | --- |
| 독도 | 대한민국 영토. 분쟁 무늬나 별도 경계를 그리지 않는다. |
| 한반도 | 군사분계선을 점선으로 그린다. DMZ에는 중립 무늬를 입히지 않는다. |
| 승인받지 않은 분리 지역 | 크림·돈바스·압하지야·남오세티야·트란스니스트리아·북키프로스·소말릴란드 등은 대한민국 관점 소속국 안에 표시하고 나누는 선을 그리지 않는다. 유엔 세계지도도 이들을 따로 구분하지 않는다. |
| 분쟁지역 | 둘 이상의 배달 지역이 관할하거나 주장하는 구역(카슈미르·크림·골란고원·쿠릴 열도 남부·센카쿠 열도·파라셀 제도 등)은 **빨간 사선**으로 칠한다. 주장하는 지역이 모두 은색이 되면 은색, 모두 금색이 되면 금색으로 바뀐다. 화면의 `분쟁지역` 설정으로 항상 빨간색이나 항상 반짝임을 고를 수 있고, 분쟁지역을 누르면 주장 지역들이 반짝인다. 주장 지역은 Natural Earth의 관점별 `ADM0_A3_*` 값에서 뽑는다. 선물 착지점에서는 제외한다. |
| 독도·한반도 | 대한민국이 관련된 구역은 분쟁지역으로 칠하지 않는다. 독도는 언제나 대한민국이다. |
| 지역 전체가 걸린 경우 | 대만·코소보·서사하라·포클랜드처럼 분쟁 구역이 한 배달 지역의 전부이면 그 지역의 메달색을 그대로 쓴다. |
| 귀속 미정 구역 | 대한민국 관점에서 어느 지역에도 속하지 않고 주장 지역이 하나뿐인 곳(비르타윌 주변·남부 파타고니아 빙원 등)은 회색 사선으로 덮고 착지점에서 제외한다. |
| 경계선 | `FCLASS_KO`(비어 있으면 Natural Earth 기본 분류)를 쓴다. 국경은 실선, 통제선·미확정·주장선은 점선이다. `Unrecognized`, `Admin-1 boundary`와 한 지역 안을 지나는 선은 그리지 않는다. |


## 배달 지역과 정렬 통계

`regions.mjs`는 `python3 tools/world_region_data.py`가 만든다. 먼저 `tools/world_boundary_data.py`로 `world-countries.mjs`를 만든 뒤 실행한다. 원본은 `.local/region-source/`에 두며 도구가 SHA-256을 검사한다.

| 항목 | 출처와 기준 |
| --- | --- |
| 237개 지역, 인구, 어린이(만 0~17세) | UN World Population Prospects 2024, 2026년 7월 1일 중위 추계. 토고는 2026년 1월 보정본 |
| 총 GDP, 1인당 GDP | 세계은행 WDI 2025년, 미국 달러 현재가. 2026년 값이 아직 없어 2025년을 쓴다. 2025년 값이 없으면 비워 둔다. IMF 2026년 전망 API는 자동 수집을 막아 쓰지 않았다. |
| 면적 | 세계은행 국토 면적(AG.SRF.TOTL.K2), 지역별 최신 연도(2021~2024) |
| 한국어 이름 | Natural Earth 대한민국 관점의 `NAME_KO`. 대만·북한·중국·튀르키예·호주 등은 정부와 언론에서 흔히 쓰는 이름으로 바꾸고 원래 이름은 검색 별칭에 둔다. |

목적지 목록은 인구·어린이 인구·면적·가나다·총 GDP·1인당 GDP로 정렬하고, 방향을 오름차순과 내림차순으로 바꿀 수 있다. 값이 없는 지역은 어느 방향에서도 맨 아래에 두고 순위 대신 `–`를 표시한다. 대만은 세계은행 자료에 없어 GDP 정렬에서 아래에 놓인다. 지도 도형이 없거나 세계 보기에서 1° 미만인 지역은 핀을 함께 그린다.
