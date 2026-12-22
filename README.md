# 한몫상점 · PATCH 02 / v0.2.0

5일 동안 50명의 손님을 맞이하며 상품을 모으고 조합하는 모바일 세로형 상점 로그라이크입니다. 최종 현금 25,000G를 목표로 합니다. 일반 상품은 팔아도 유지되고, 명시된 1회용 상품만 소모됩니다.

- 상품 36종 / 손님 8유형 / 초기 지원 6종 / 운영 지원 6종 / 당일 변수 6종
- 상품 판매 → 매입 또는 건너뛰기 → 다음 손님. 대화 진행 버튼 없음
- 보유 조합, 공유 성장 중첩, 손님 취향, 유료 재입고, 원자적 창고 교체
- 기기 자동 저장, JSON 백업 가져오기·내보내기, 발견 도감, 최근 10회 기록

## PATCH 02

- 세 후보의 현재 효과·조건 진행도와 선택 요약을 거래 화면에 표시합니다.
- 매입·교체 미리보기는 현재 손님을 가정하며 가격 하락, 조건 해제, 공유 중첩 손실을 함께 보여줍니다.
- 보유 목록의 계열 필터·정렬, 성장·정산·할인 요약, 거래 수령액 상위 상품과 최고 거래를 제공합니다.
- v1 저장은 v2로 이전합니다. 진행·후보·난수·도감·최고 기록은 보존하고 과거의 미기록 상품별 수입은 추정하지 않습니다.
- 상품 풀과 가격·목표·추첨 규칙은 기존 값을 유지합니다.

## 개발

Godot 4.7.2 / GDScript / Compatibility / single-thread Web. `bash scripts/bootstrap_godot.sh`로 엔진·템플릿·한국어 폰트를 준비한 뒤 `project.godot`을 열거나 `bash scripts/build_web.sh`로 검증과 Web 내보내기를 실행합니다. 이미 설치한 4.7.2 실행 파일은 `GODOT_BIN=/absolute/path/to/godot`로 지정할 수 있습니다.

## 배포

Cloudflare 대시보드 인증 오류로 초기 연결이 보류되어, 같은 Web 출력물을 GitHub Pages에 임시 공개합니다. main 검증이 모두 통과한 뒤 `deploy-preview`가 배포합니다. 공개 테스트 주소는 `https://zkxkvl-a11y.github.io/trade-shop-roguelike/`입니다. 실제 배포 성공 여부는 Actions의 `deploy-preview`와 공개 `/version.json`으로 확인합니다. 다른 호스트로 이전할 때 저장은 자동 이동하지 않으므로 게임 내 백업을 사용합니다.


Cloudflare Pages: main / 저장소 루트 / `bash scripts/build_web.sh` / 출력 `build/web`. 첫 빌드에서 고정된 엔진·템플릿·폰트를 다운로드합니다. 파일별 25MiB 한도를 검사하며 WASM은 분할 전후의 바이트 일치를 확인합니다. 배포 버전과 commit은 `/version.json`에 기록됩니다.

## 문서

- [개발 계획](docs/MASTER_PLAN_KO.md)
- [구현·저장·검증 안내](docs/PATCH01_IMPLEMENTATION_KO.md)
- [아트·폰트·오디오 출처](assets/PROVENANCE.md)
- [작업 규칙](AGENTS.md)

- [PATCH 02 계획](docs/PATCH02_PLAN_KO.md)
- [PATCH 02 구현 안내](docs/PATCH02_IMPLEMENTATION_KO.md)
