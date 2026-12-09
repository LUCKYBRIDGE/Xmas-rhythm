---
name: santa-rhythm-world-delivery
description: 리듬 산타의 세계지도, 공용 선물 지갑, 라운드 정산, 배달률, 연령 해금과 백업을 설계하거나 구현·검수할 때 사용한다.
---

# 리듬 산타 세계 배달

1. `planning/world-delivery.md`의 상태와 실제 진입점·저장 코드를 대조해 작업 범위를 확인한다. 화면은 `planning/world/experience.md`, 단위·트랜잭션·백업은 `planning/world/contract.md`, 구현 순서와 재현 ID는 `planning/world/acceptance.md`를 기준으로 삼는다.
2. 정산 작업에서 펀치는 최종 `data.gifts`, 배달은 마디 재연주가 반영된 최종 판정 결과를 사용한다. 한 묶음은 1만 개이며 지도 수량은 1개 단위다. 최초 지급 한 번, 같은 요청의 중복 처리, 무료 연습과 중도 종료, 두 탭 동시 요청을 함께 검사한다. UI 성공 표시는 저장 커밋 뒤에 한다.
3. 지도나 자료를 바꾸면 `planning/world/examples.json`의 집계와 4개 표본으로 수량 표기 경계를 검증한다. 목표보다 1개 적을 때는 100%가 표시되지 않아야 한다. 전체 237곳은 실제 지역 데이터와 대조하고 인구 원자료 확인에는 `planning/world/acceptance.md`의 UN 파일 두 개를 사용한다. 인구·도형 출처와 자료 버전, 기존 기록 이전 조건은 계약에 연결한다.
4. 세계 배달 시안은 `make world-check`와 `make world-serve`로 검증하고, 게임 변경이 있으면 `make check`도 실행한다. 직접 재생 URL과 E/U 시나리오는 `planning/world/acceptance.md`를 따른다. 투발루에 1개, 누적 50%, 100%를 보내 각각 동색·은색·금색으로 실제 영토가 채워지는지 본다. 여러 나라에서는 수량·달성 우선과 시점 변경을 각각 확인하고 중복 차감이 생기지 않는지 확인한다. 건너뛰기와 효과 줄이기에서도 잔액과 영수증이 같아야 한다. 설계 예시, 시안, 실제 게임 연동의 확인 범위를 각각 기록한다.

이어받는 작업이라면 검증된 단계와 남은 결정을 `planning/world-delivery.md`에 연결한다.
