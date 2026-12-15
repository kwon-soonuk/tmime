# 문서 (Research docs)

모든 문서는 2026-12-14에 작성한 학습·연구용 초안이고 한국어입니다. 원래 표와 그림이 있는 편집 문서였고, 여기 있는 것은 Markdown으로 내보낸 사본입니다. 원문의 그림과 차트는 Markdown에서 빠졌고 그 자리에 제목만 남겨 두었습니다. 라이트페이퍼 v0.2와 v0.3은 그림을 mermaid로 옮겼습니다.

## 읽는 순서

| 순서 | 문서 | 한 줄 요약 |
| --- | --- | --- |
| 1 | [코인 5종 초안 비교](five-coins/README.md) | L3·L2·L1·체인 없음 둘로 서로 다른 코인 다섯 개를 설계하고 비교. 다섯 모두 "새 체인이 꼭 필요하진 않다"고 판정했고 Sum만 "조건부로 필요" |
| 2 | [Encore 팬덤 앱체인 L3 라이트페이퍼 v0](encore-litepaper-v0.md) | 처음 고른 방향. 팬 활동 기록(CHEER)으로 티켓 우선권과 투표권을 배분하는 L3 |
| 3 | [크립토 실패 사례 연구](failure-case-study.md) | 2016~2026년 사고 38건에서 뽑은 설계 교훈과 36개 항목 안전 체크리스트 |
| 4 | [규제 지형 맵 (한국 · EU · 미국)](token-regulation-map.md) | "내 토큰은 증권일까"를 세 관할 기준으로 판정. 2026-12-14 기준이며 법률 자문이 아님 |
| 5 | [평가 기준표와 첫 채점](evaluation-rubric.md) | 초안 6개를 가중합 + Gate로 채점. B 등급 없음, Sum은 보안 Gate 탈락 |
| 6 | [Gnomon 라이트페이퍼 (시간 기반 양자내성 코인)](gnomon-litepaper.md) | "모든 권한에 시계를 단다". 이더리움 L2 ZK 롤업, 하이브리드 양자내성 계정, 3단 업그레이드 레인 |
| 7 | [Gnomon 스트레스 테스트](gnomon-stress-test.md) | v0 판정은 재설계. 치명 3건(긴급 패치 레인, 검증 컨트랙트, 탈출 창)과 보강안 |
| 8 | [Gnomon 라이트페이퍼 v0.2](gnomon-litepaper-v0.2.md) | 스트레스 테스트 반영판. 긴급 레인 축소, 유출 한도, 시계 예산, 권한 목록표. [프로토타입](../gnomon-prototype/README.md)이 이 판을 코드로 강제 |
| 9 | [Gnomon 라이트페이퍼 v0.3](gnomon-litepaper-v0.3.md) | 2026년 12월 뉴스 반영판. 서명 방식마다 만료 날짜를 두는 암호 시계, 계정 서명 재검토 |
| 10 | [Sum v1 보안 예산 연구 노트](sum-v1-research-note.md) | 데이터 L1은 수요가 연 약 $8M이 되기 전에는 스스로의 보안 비용을 못 낸다는 모델 결과 |

코인 5종 비교의 개별 초안: [Encore](five-coins/1-encore-l3.md) · [Gil](five-coins/2-gil-l2.md) · [Sum](five-coins/3-sum-l1.md) · [Dari](five-coins/4-dari-bitcoin.md) · [Madang](five-coins/5-madang-token.md)

## 주의

- 투자 권유도 법률 자문도 아닙니다. 공급량, 배분, 가격, 수요 같은 수치는 설명용 가정입니다.
- 규제와 시장 사실은 2026-12-14 기준이고 바뀔 수 있습니다. 각 문서 끝의 출처를 확인하세요.
- 프로젝트 이름(Encore, Gil, Sum, Dari, Madang, Gnomon)과 토큰 이름은 모두 가칭이며 상표 검토를 하지 않았습니다.
