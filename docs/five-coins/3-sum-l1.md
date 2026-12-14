# 3. Sum · L1 · DePIN 관측 데이터

**숨(SUM)은 시민이 설치한 저가 대기질·소음 센서의 측정값을 자체 L1의 validator가 직접 검증하고 타임스탬프를 찍는 체인이다. 지자체·연구자·보험사는 이를 '증거로 쓸 수 있는' 환경 데이터로 산다.** 전제는 하나다. 환경 데이터의 가치는 양이 아니라 "누가, 언제, 어떻게 보증했는가"에서 나온다는 것이다. 가장 큰 위험은 구매 수요가 작아 보안 비용을 인플레이션으로만 메우는 상태다. 2026년 Akash가 바로 이 구조였던 자체 Cosmos 체인을 버렸다.

## 1. 문제와 thesis

도시의 공기와 소음은 골목마다 다르다. 그런데 공공 측정소는 촘촘하지 않다. 저가 센서는 늘었지만 구매자는 그 값을 믿지 못한다. 문제는 센서가 아니라 신뢰를 어디서 얻느냐다.

용어부터 정리한다.

- DePIN: 개인이 장비를 설치·운영하고 토큰으로 보상받는 탈중앙 물리 인프라 네트워크.
- L1: 자체 validator와 합의 규칙을 가진 기본 블록체인.
- Validator: 블록을 만들고 투표하는 검증 노드.

**Thesis:** 센서 데이터 검증을 consensus 안에 넣는다. 그리고 "틀리게 보증하면 stake를 잃는다"는 규칙으로 묶는다. 그러면 저가 센서 데이터도 돈을 주고 살 만한 증거 데이터가 된다.

| 시기 | 사례 | 결과 | 교훈 |
| --- | --- | --- | --- |
| 2026-11 | [Helium Q3 2026](https://solanacompass.com/news/helium-q3-2026-tokenholder-report-data-credits-fall-to-718k-as-venue-wi-fi-lifts-access-points-33-and-hnt-issuance-hits-1358m) | 분기 Data Credit 정산이 $718K로 직전 분기보다 79% 줄었다. 요금 인하(HIP-143) 영향이다. HIP-149로 실효 최대 공급이 약 206M에서 347M HNT로 늘었다. Nova Labs가 후원한 보고서를 2차로 요약한 기사다. | 실제로 돌아가는 BME도 수요가 작다. 수요는 한 통신사에 약 63% 쏠려 있다. 부족한 보상은 추가 발행으로 메웠다. |
| 2025-10 \~ 2026-11 | [Akash](https://solanacompass.com/news/akash-network-votes-to-move-to-solana-as-prop-346-passes-with-97-support) | 자체 Cosmos 체인에서 [BME(AEP-76)](https://akash.network/roadmap/aep-76/)를 2026-03 확정했다. 그 뒤 Prop 346이 찬성 97.3%로 통과해 Solana로 옮긴다. | 쓰지 않는 체인에 보안 비용을 내는 문제는 BME로도 풀리지 않았다. 약 100명의 validator가 하루 약 1만5천 건의 거래를 지켰다. Sum에 가장 직접적인 반례다. |
| 2026-08 | [SkyMapper](https://nansen.ai/post/avalanche-q2-2026-report) | Avalanche L1에서 과학 관측을 검증한다(POSO). SkyBridge 52대, 실시간 기여자 약 50명이다. 2026년 말까지 망원경 1,000대가 목표다. | 관측 데이터 검증을 위한 전용 L1 선례다. 목표를 달성했는지는 확인하지 못했다. |
| 2024-12 | [DIMO](https://decrypt.co/295607/drive-earn-platform-dimo-ethereum-polygon-base) | Polygon에서 Base로 옮기기로 했다. 이유는 기업 신뢰도, 결제·지갑 도구, 파트너십이다([공식 글](https://dimo.org/news/dimo-is-migrating-to-base)). | DePIN은 성능보다 구매자와 파트너에 닿기 쉬운 곳으로 움직인다. |
| 2024-09 | [Nodle](https://paragraph.com/@nodle/LyLwaLt8LEbuWMcTLleu) | Polkadot parachain에서 ZKsync Era로 보상과 토큰을 옮겼다. 이유는 확장성, Ethereum 보안, 상호운용성이다. | 자기 체인을 떠난 DePIN 사례다. |
| 2023-11\~ | [Hivemapper](https://docs.hivemapper.com/honey-token/honey-burn-and-mint/) | Map Credit 가격을 $0.0075로 고정했다. 소각분의 75%는 영구 소각하고 25%는 다시 발행한다(주 50만 HONEY 상한). 법정화폐 결제분은 재단이 HONEY를 사서 소각한다. | 구매자가 토큰을 만지지 않는 법정화폐 경로가 BME의 현실적인 형태다. |
| 2023-04 | [Helium → Solana](https://solana.com/news/helium-upgrades-to-solana) | 자체 L1을 버리고 Solana로 옮겼다. 창업자는 기존 설계를 "Jenga 같은 탑"이라고 불렀다([Decrypt](https://decrypt.co/110319/helium-founder-why-crypto-wireless-network-moving-solana?amp=1)). | 대표적인 L1 이탈 사례다. 검증 로직(oracle)은 체인 밖으로 뺐다. |
| 현행 문서 | [WeatherXM](https://docs.weatherxm.com/introduction) | Arbitrum One에서 운영한다. 측정값과 GPS 위치를 기기에서 서명한다. 품질은 QoD 알고리즘으로 판정한다. | 서명된 센서 데이터만 다룬다면 자체 체인은 필수가 아니다. |
| 시기 미확인 | [MapMetrics](https://blockworks.com/news/mapmetrics-leaves-solana-for-peaq) | Solana에서 DePIN 특화 L1인 peaq로 옮겼다. 이유는 기기 ID와 DePIN 모듈이다. | 반대 방향으로 옮긴 사례도 있다. 다만 공용 L1이지 단독 주권 체인은 아니다. |

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 격리된 처리량이 필요한가 | 아니오 | 원시 데이터는 체인 밖에 둔다. 체인에는 시간별·hex별 요약값만 올린다. 그러면 초당 수십 건이면 충분하다(가정). Akash도 하루 약 1만5천 건을 위해 체인 전체를 유지했다. |
| 수수료·MEV 수익을 직접 가져가야 하나 | 아니오 | MEV는 거래 순서를 조작해 얻는 수익이다. 데이터 시장에는 MEV가 거의 없다. 가치는 소각으로 거둔다. 이는 Hivemapper처럼 앱 토큰으로도 할 수 있다. |
| 자체 gas token이 필요한가 | 부분적 | 센서 제출은 수수료를 면제하고, 구매자는 DC만 쓰게 만들기 쉽다. 하지만 L2의 수수료 대납으로도 비슷하게 만들 수 있다. |
| Validator·consensus를 직접 정해야 하나 | 예. 유일하게 강한 근거 | [Vote extension](https://docs.cosmos.network/sdk/latest/guides/abci/vote-extensions)을 쓰면 validator의 품질 판정을 블록에 넣을 수 있다. 틀린 판정은 slashing할 수 있다. 결과적으로 validator가 곧 데이터 감사인이 된다. |

**자체 비판:** 네 질문 중 "예"는 하나뿐이다. 그 하나로 L1 운영비 전체를 정당화할 수 있을지는 실제 수요가 증명해야 한다. 같은 Cosmos·BME 조합이던 Akash는 이를 증명하지 못했다.

## 2. 사용자와 핵심 루프

| 참여자 | 원하는 것 | 주는 것 | 받는 것 |
| --- | --- | --- | --- |
| 센서 운영자(시민·소상공인) | 장비값 회수, 우리 동네 데이터 공개 | 설치 공간, 전기, 인터넷, bond | 품질에 따라 가중된 SUM 보상 |
| Validator | staking 수익 | 블록 생산, 품질 판정 | 인플레이션 보상, 수수료 |
| 데이터 구매자(지자체·연구자·보험사) | 검증된 고해상도 데이터, 감사 가능한 이력 | 법정화폐 또는 SUM | DC로 사는 데이터·API·검증 증명서 |
| 하드웨어 제조사 | 판매량 | 보안칩을 넣은 인증 센서, 기기 키 등록 | 인증 제조사 지위 |
| 현장 감사인 | 건당 수수료 | 교정 장비를 들고 무작위로 방문 점검 | SUM 수수료 |
| SUM 보유자·위임자 | 거버넌스 참여, staking 수익 | validator에 위임 | 보상, 투표권 |

1. **설치·등록:** 운영자가 인증 센서를 단다. 기기 키와 SUM bond를 체인에 등록한다.
2. **측정·제출:** 센서가 서명한 측정값을 체인 밖 저장소에 올린다. 체인에는 hex·시간 단위 Merkle root만 올린다.
3. **검증·보상:** VRF로 뽑힌 validator 7명이 품질 판정을 vote extension으로 블록에 싣는다. 판정 점수에 따라 그 epoch의 SUM 보상이 발행된다.
4. **구매·소각:** 구매자는 SUM을 소각해 DC를 받는다. 그 DC로 데이터를 산다. 소각량이 발행량보다 크면 총 공급이 줄어든다.

**용어:**

- bond: 조작이 드러나면 몰수되는 예치금.
- Merkle root: 대량의 데이터를 지문 값 하나로 요약한 것. 원본이 조금만 바뀌어도 값이 달라진다.
- VRF: 아무도 미리 조작할 수 없고, 나중에 검증할 수 있는 난수.
- vote extension: validator가 블록 투표에 데이터를 덧붙이는 CometBFT 기능.
- epoch: 보상을 계산하는 주기. 여기서는 1시간으로 가정한다.
- hex: 지도를 육각형 격자로 나눈 한 칸.

## 3. 아키텍처

v0의 구성은 이렇다. Cosmos SDK v0.54와 CometBFT로 25명 규모의 PoS 체인을 만든다. 그 위에 attest 모듈(센서 검증)과 credit 모듈(DC)을 올리고, IBC v2로 다른 체인과 연결한다.

| 결정 | v0 선택 | 대안 | 이유와 대가 |
| --- | --- | --- | --- |
| 레이어 | 주권 L1(app-chain) | Solana 앱, Ethereum L2 | 검증 규칙을 합의 단계에 넣으려면 validator를 직접 정해야 한다. 대가는 보안 예산을 스스로 마련해야 한다는 점이다. |
| 스택 | Cosmos SDK v0.54 + CometBFT. BlockSTM과 native PoA는 쓰지 않는다. | Avalanche L1 | Cosmos는 vote extension과 IBC를 기본으로 제공한다. BlockSTM은 문서상 아직 실험 기능이다. PoA는 운영에 Enterprise 라이선스가 필요하다. Avalanche는 validator당 월 약 1.33 AVAX(2025-01 문서 기준)로 싸고 SkyMapper 선례도 있다. 하지만 유지비가 AVAX에 묶인다. Cosmos의 대가는 Akash가 지적한 포크 유지비다. |
| 성능 | 블록 약 1초, 초당 수십 건(가정) | 로드맵 목표인 5,000 TPS·500ms | Ledger 2026.1은 validator 5대로 약 2,000 TPS를 냈다. Sum에게는 넘치는 성능이다. 성능은 차별점이 아니다. |
| Validator 수 | genesis 25명, 감사를 거친 뒤 50명까지 | 100명 이상 | 로드맵의 성능 목표가 validator 10\~25명 기준이다. 대가는 인원이 적어 카르텔을 만들기 쉽다는 점이다. |
| Stake | 자기 stake 최소 250,000 SUM. validator 한 명의 voting power는 10%로 제한(설명용 가정) | 무제한 위임 | 10% 상한은 자체 규칙으로 구현해야 한다. 대가는 큰 위임자가 떠날 수 있다는 점이다. |
| Slashing | 이중 서명 5%와 영구 퇴출, 장기 다운타임 0.01%, 판정 위반 2%(가정) | 판정 위반은 처벌하지 않음 | 판정 위반은 현장 감사에서 뒤집힌 판정에 서명한 경우를 말한다. 대가는 정직한 오판도 처벌된다는 점이다. 그래서 판정이 보수적으로 흐른다. |
| Finality | CometBFT의 즉시 finality, unbonding 21일 | 확률적 finality | Finality는 블록이 되돌릴 수 없게 확정되는 것이다. 타임스탬프를 증거로 쓰기 좋다. 대가는 voting power 1/3 초과가 멈추면 체인도 멈춘다는 점이다. |
| 데이터 검증 | ① 보안칩 기기 키와 인증 제조사 목록 ② 설치 때 서명한 GPS와 사진, 첫 30일간 이웃 센서와의 상관 검사 ③ 7명 위원회의 이상치 판정 ④ epoch마다 센서 1%를 무작위 현장 점검. 결과는 reputation 점수로 쌓는다. | 운영사가 체인 밖 알고리즘으로 혼자 판정(WeatherXM 방식) | 판정한 주체가 slashing 대상이 된다. 위원회 판정에는 누구나 48시간 동안 이의를 제기해 전체 투표로 올릴 수 있다. 대가는 점검 비용과 판정 지연이다. |
| DA | 원시 데이터는 체인 밖 2곳 이상에 복제하고, 체인에는 Merkle root만 둔다 | 외부 DA layer | DA는 데이터를 누구나 받을 수 있다는 보장이다. 구매자에게 필요한 건 "원본이 바뀌지 않았다"는 증명이다. 대가는 저장소가 사라지면 원본도 사라진다는 점이다. |
| Interop·bridge | IBC v2로 Cosmos DEX에 연결한다. Ethereum은 IBC Solidity와 light client 감사가 끝난 뒤 연결한다. | multisig bridge를 바로 개통 | Light client는 상대 체인을 직접 검증하므로 소수 서명자를 믿을 필요가 없다. 대가는 Ethereum 유동성이 늦게 들어온다는 점이다. |
| 계정·UX | 운영자 앱 지갑과 기기 키를 분리한다. 센서 제출은 수수료를 면제한다. 구매자가 법정화폐로 내면 재단이 SUM을 사서 소각한다. | 구매자가 SUM을 직접 보유 | Hivemapper의 법정화폐 경로와 같은 방식이다. 대가는 재단이 병목이자 규제 대상이 된다는 점이다. Cosmos EVM(EIP-7702)은 v1에서 검토한다. |

**출처:** [Cosmos 2026 로드맵](https://cosmos.network/blog/the-cosmos-stack-roadmap-2026), [Ledger 2026.1](https://cosmos.network/blog/cosmos-ledger-20261), [SDK v0.54 문서](https://docs.cosmos.network/sdk/latest/upgrade/v0.54), [vote extension 문서](https://docs.cosmos.network/sdk/latest/guides/abci/vote-extensions), [Avalanche L1 수수료](https://docs.avax.network/blog/l1-validator-fee), [Nansen](https://nansen.ai/post/avalanche-q2-2026-report).

**자체 비판:** 문서는 vote extension이 크면 합의가 느려진다고 경고한다. 그래서 무거운 분석은 체인 밖에서 하고, 블록에는 점수만 싣는다. 결국 "consensus에서 검증한다"는 말은 "판정 책임을 consensus에 묶는다"는 뜻으로 축소된다.

**Oracle 문제:** 체인 밖의 현실을 체인은 직접 확인할 수 없다. 체인이 증명하는 것은 "이 키가 이 시각에 이 값에 서명했다"는 사실뿐이다. 센서를 식당 배기구 앞에 두는 식의 조작은 암호학으로 막지 못한다. 통계 검사와 현장 점검으로 확률을 낮출 수 있을 뿐이다.

## 4. Tokenomics 초안

| 토큰 | 성격 | 용도 | 전송 |
| --- | --- | --- | --- |
| SUM | 네이티브 토큰 | staking, gas, 거버넌스, DC 발급용 소각, 운영자 bond | 가능 |
| DC (Data Credit) | 1 DC = $0.001 고정(가정) | 데이터·API·검증 증명서 구매 | 불가, 환불 불가 |
| 운영자 bond | 잠긴 SUM | 센서 1대당 예치. 조작이 드러나면 slash | 해제에 21일 |

**BME 쉬운 설명:** 교통카드 충전과 비슷하다. 구매자는 SUM을 태워 달러 고정 이용권(DC)을 받는다. 네트워크는 정해진 일정에 따라 새 SUM을 찍어 운영자에게 준다.

태운 양이 찍은 양보다 많으면 총 공급이 줄고, 적으면 늘어난다. 두 양이 같아지는 지점이 equilibrium(균형)이다. 구매자는 토큰 가격과 상관없이 같은 달러로 같은 데이터를 산다.

| 대상 | 비율 | Unlock |
| --- | --- | --- |
| 센서 운영자 보상(BME 발행 예산) | 35% | 미리 발행하지 않는다. 10년에 걸쳐 해마다 줄여 가며 발행한다. |
| 팀 | 15% | 1년 cliff 뒤 3년 선형 |
| 투자자 | 13% | 1년 cliff 뒤 2년 선형 |
| 생태계·구매 보조금 | 12% | TGE에 10M, 이후 4년 선형 |
| 재단 treasury | 10% | 4년 선형 |
| 초기 설치자·커뮤니티 | 5% | TGE에 50%, 나머지는 6개월 선형 |
| 유동성(DEX·IBC) | 5% | TGE에 100% |
| Validator 부트스트랩 위임 | 5% | 2년 위임 고정 뒤 treasury로 귀속 |
| 합계 | 100% (기준 1,000M SUM) |  |

용어: TGE는 토큰이 처음 생성·유통되는 시점이다. cliff는 처음 한동안 아무것도 풀리지 않는 기간이다.

**유통량 (단위: 백만 SUM, 모두 설명용 가정)**

| 구분 | TGE | 1년 | 2년 | 3년 | 4년 | 5년 |
| --- | --- | --- | --- | --- | --- | --- |
| 센서 보상 발행 | 0 | 60 | 110 | 152 | 187 | 217 |
| 생태계·구매 보조금 | 10 | 37.5 | 65 | 92.5 | 120 | 120 |
| 팀 | 0 | 0 | 50 | 100 | 150 | 150 |
| 투자자 | 0 | 0 | 65 | 130 | 130 | 130 |
| 재단 treasury | 0 | 25 | 50 | 75 | 100 | 100 |
| 초기 설치자·커뮤니티 | 25 | 50 | 50 | 50 | 50 | 50 |
| 유동성 | 50 | 50 | 50 | 50 | 50 | 50 |
| Validator 부트스트랩 | 0 | 0 | 50 | 50 | 50 | 50 |
| Staking 인플레이션(누적) | 0 | 30 | 58 | 83 | 105 | 125 |
| DC 소각(누적) | 0 | -5 | -17 | -42 | -82 | -137 |
| 합계 | 85 | 247.5 | 531 | 740.5 | 860 | 855 |

표의 가정은 다음과 같다.

- 센서 보상: 연 60M에서 30M으로 줄인다.
- Staking 인플레이션: 연 30M에서 20M으로 줄인다. 총 공급 대비 약 4%에서 2%대다.
- 소각: 연 5M, 12M, 25M, 40M, 55M으로 늘어난다고 가정한다.
- 스테이킹된 SUM도 유통량에 넣는다.
- 5년차에 처음으로 소각(55M)이 발행(50M)을 넘는다.

| 흐름 | 방향 | 메커니즘 |
| --- | --- | --- |
| 센서 보상 발행 | 유입 | epoch별 고정 일정, reputation으로 가중 |
| Staking 인플레이션 | 유입 | validator와 위임자에게 분배 |
| Vesting unlock | 유통 증가 | 팀·투자자·treasury 일정 |
| DC 발급 소각 | 유출 | 구매자가 SUM 소각. 가격은 여러 feed의 TWAP 중앙값으로 정한다 |
| 운영자 bond | 일시 잠금 | 센서당 예치. 조작이 드러나면 소각 |
| Validator stake | 일시 잠금 | unbonding 21일 |
| Slashing | 유출 | 몰수분의 절반 소각, 절반은 신고자 보상(가정) |
| 거래 수수료 | 일부 유출 | 50% 소각, 50%는 validator(가정) |
| IBC 전송 | 이동 | 총 공급은 그대로 |

TWAP는 일정 시간 동안의 평균 가격이다.

**보안 예산 순환 문제:** 5년차 유통량 855M 중 40%를 staking한다고 하자. 그러면 약 342M SUM이 체인을 지킨다. 체인을 멈추려면 약 114M(1/3)이 필요하고, 거짓 블록을 확정하려면 약 228M(2/3)이 필요하다.

이 공격 비용의 달러 가치는 SUM 가격에 비례한다. 가격은 수요, 즉 소각이 받쳐야 한다. 그런데 수요는 체인이 안전하다는 신뢰에서 나온다. 결국 순환이 생긴다.

1. 수요가 줄면 소각이 준다.
2. 인플레이션 비중이 커지고 가격이 약해진다.
3. 공격 비용이 내려간다.
4. 구매자 신뢰가 줄고, 수요가 다시 준다.

**자체 비판:**

- 5년차 소각 55M은 가장 낙관적인 가정이다. Helium조차 2026년 Q3 DC 정산액이 한 분기 $718K였다.
- 운영자 보상과 staking 보상이 모두 인플레이션이다. 그래서 초기에는 매도 압력이 겹친다.
- 보험사가 이 데이터로 지급을 결정하는 순간이 문제다. 지급액이 공격 비용보다 크면 공격이 합리적인 선택이 된다.
- 법정화폐 소각 대행을 재단이 맡으면 중앙화 지점이 생긴다.
- Akash는 BME를 도입한 뒤에도 체인을 접었다. BME는 보안 예산 문제를 풀어 주지 않는다.

## 5. Governance

| 단계 | 누가 결정하나 | Upgrade key | 다음 단계 전환 조건 |
| --- | --- | --- | --- |
| 0. Testnet | 재단과 초청 validator(대학·연구소) | 재단 3/5 multisig가 genesis와 파라미터를 정한다 | 외부 감사 2회, 센서 1,000대로 90일 무사고(가정) |
| 1. Mainnet 초기 | SUM 투표. 재단은 보안 패치에 한해 거부권을 가진다 | on-chain 업그레이드 제안. validator 2/3가 새 바이너리를 실행해야 반영된다 | validator 40명 이상, 단일 voting power 10% 이하, 유료 구매자 10곳 이상 |
| 2. 검증 규칙 이양 | SUM 투표. 운영자·구매자 자문위원회가 검증 파라미터를 권고한다 | on-chain 제안만 허용. 재단 거부권은 폐지 | 재단 위임 비중 5% 이하. 4분기 연속으로 소각이 발행의 50% 이상 |
| 3. 성숙 | on-chain 거버넌스 | 사실상 validator 2/3 | 없음. 다른 체인으로 옮기는 것(Akash식)도 선택지로 열어 둔다 |

주권 체인에서 진짜 upgrade key는 따로 있다. 새 바이너리를 돌릴지 정하는 validator 2/3다.

## 6. Red-team: 극단 시나리오

가장 치명적인 시나리오는 해킹이 아니라 수요 공백이다. 아무도 데이터를 사지 않으면 BME는 이름만 남은 인플레이션이 된다. 2026년 Akash의 이탈이 그 결말을 보여 준다.

| 시나리오 | 무슨 일이 생기나 | 대응 | 남는 위험 |
| --- | --- | --- | --- |
| 수요 공백 | 소각이 거의 없다. 보상이 전부 인플레이션이 되어 매도 압력과 보안 약화가 겹친다. | 발행량을 소각 비율에 연동해 자동으로 줄인다. 출시 전에 구매 의향서를 받는다. | 체인 자체가 비용 덩어리가 된다. 체인 이전이 합리적인 선택이 될 수 있다. |
| 가짜 센서 spoofing | 한 사람이 에뮬레이터나 복제한 키로 센서 수백 대를 흉내 내 보상을 빨아간다. | 보안칩 키, 인증 제조사, 기기당 bond, hex당 밀도 상한, 이웃 센서와의 상관 검사 | 제조사 키가 유출되면 대량 위조가 가능하다. 탐지는 확률에 기댄다. |
| 1/3 validator 카르텔 | 1/3 초과가 담합하면 체인을 멈추거나 검열할 수 있다. 2/3면 거짓 판정을 확정할 수 있다. | voting power 10% 상한, VRF 위원회, 이의 제기 시 전체 투표, 판정 위반 slashing | 멈춘 체인은 구매자 신뢰를 잃는다. 최후 수단은 사회적 합의에 따른 fork다. |
| 위원회 매수 | 위원 7명 중 4명만 매수하면 특정 hex의 데이터를 통과시킬 수 있다. | 48시간 이의 제기. 고가 계약 데이터는 위원회 두 곳이 교차 판정한다. | 이의를 제기하는 사람이 없으면 그대로 통과된다. |
| 물리적 조작 | 센서를 배기구나 공기청정기 옆에 둔다. 서명은 완벽하다. | 공공 측정소와 이웃 센서 대비 이상치 검사, 현장 점검 | 완만하고 그럴듯한 조작은 잡지 못한다. |
| DC 가격 오라클 조작 | SUM 가격 feed를 흔들어 DC를 싸게 발급받는다. | 여러 feed의 중앙값을 쓰고, 괴리가 크면 DC 발급을 멈춘다(Akash 방식). | 유동성이 얕은 초기에는 조작 비용이 낮다. |
| 고가치 표적 공격 | 지수가 기준을 넘으면 보험금을 자동 지급하는 계약이 생긴다. 지급액이 공격 비용을 넘는다. | 고가 계약은 공공 측정소로 교차 확인하고, 계약 규모에 상한을 둔다. | 보안 예산이 데이터 가치보다 작은 한 구조적으로 남는다. |

## 7. 법·규제 메모

**한국 ① 디지털자산 제정안.** 금융위원회가 2026-11-24 제6차 가상자산위원회에서 「디지털자산업의 혁신과 이용자 보호에 관한 법률」 제정안을 발표했다. 일명 디지털자산기본법이다. 정보 공시를 전제로 국내 발행을 허용한다.

조건은 이렇다. 취득을 권유하기 전에 백서를 금융위에 신고해야 한다. 신고가 수리된 뒤에는 숙의기간(예: 7일)을 거친다. 이 내용은 [법률신문 보도](https://www.lawtimes.co.kr/news/articleView.html?idxno=230148) 기준이며, 정부 원문은 열람하지 못했다.

'발행인등'에는 네트워크 개발자·관리자와 프로젝트팀이 들어간다. 따라서 Sum 재단과 핵심 개발자 모두 백서 책임을 질 수 있다. 국회에는 의원안 12건이 계류 중이고 최종 문안은 확정되지 않았다.

**한국 ② DC의 법적 성격.** 제정안은 디지털지급토큰(스테이블코인) 발행에 인가, 자기자본 50억원, 준비자산 100%를 요구한다. DC는 전송과 환불이 불가능한 데이터 이용권으로 설계했다. 이것이 스테이블코인이나 선불전자지급수단에 해당하는지는 미확인이다.

**한국 ③ 가상자산이용자보호법.** [2024-07-19부터 시행](https://www.fsc.go.kr/no040101?cnId=2330) 중이다. 시세조종 같은 불공정거래를 처벌한다. 재단의 소각 대행 일정은 미공개 중요정보가 될 수 있다. 그래서 사전 공시 규칙이 필요하다(설계 판단).

**한국 ④ 위치·개인정보.** 개인위치정보사업은 [허가제에서 등록제로 바뀌었다](https://www.tech42.co.kr/?p=31640)(2021-10 국무회의 의결). 방미통위는 2026-03에 [위반 사례집](https://www.ddaily.co.kr/page/view/2026030310121237686)을 냈다. 감독이 활발하다는 뜻이다.

고정 센서의 좌표가 위치정보법상 '위치정보'에 해당하는지는 미확인이다. 법 원문을 열지 못했다. 그래서 보수적으로 설계한다. 좌표는 hex 단위로 흐리고, 운영자 신원과 분리한다. 소음 센서는 녹음하지 않고 dB 수치만 남긴다(통신비밀 관련 쟁점은 미확인).

**기타 관할.**

- EU Data Act가 [2025-09-12부터 적용](https://digital-strategy.ec.europa.eu/en/policies/data-act)된다. 연결 기기 사용자는 자기 데이터에 접근하고 제3자와 공유할 권리를 가진다. 따라서 운영자가 데이터를 Sum 밖으로 가져갈 수 있게 보장해야 한다.
- MiCA, GDPR, 미국의 증권성 판단은 이번에 원문을 열람하지 못했다. 모두 미확인이다.

이 메모는 법률 자문이 아니다.

## 8. 자체 피드백과 출처

- **가장 약한 가정:** 지자체와 보험사가 "체인으로 검증된" 저가 센서 데이터에 돈을 낸다는 가정이다. 아직 검증되지 않았다. Helium의 데이터 매출도 작고, 한 고객에 쏠려 있다.
- **체인 필요성에 대한 정직한 평가:** 처리량, 수수료, gas 기준으로는 자체 L1이 필요 없다. 유일한 근거는 "판정 책임을 consensus와 slashing에 묶는다"는 점이다. 이마저 Solana나 L2 위에서 별도 operator와 bond로 상당 부분 재현할 수 있다(추정). 현실적인 경로는 앱으로 시작하는 것이다. 수요가 증명되면 그때 L1로 옮긴다.
- **수치의 한계:** Tokenomics 수치는 모두 설명용 가정이다. 성능 수치는 Cosmos 측의 자체 발표다. Helium 수치는 후원받은 보고서를 2차로 요약한 기사에서 왔다. SkyMapper가 1,000대 목표를 달성했는지는 미확인이다. Avalanche 수수료는 2025-01 문서 기준이다. 조사 중 웹 열람 한도가 소진되어 위치정보법 원문, MiCA, Hivemapper의 체인은 확인하지 못했다.

### 출처

- [The Cosmos Stack Roadmap for 2026](https://cosmos.network/blog/the-cosmos-stack-roadmap-2026)
- [Cosmos Stack Ledger 2026.1](https://cosmos.network/blog/cosmos-ledger-20261)
- [Cosmos SDK v0.54 upgrade guide](https://docs.cosmos.network/sdk/latest/upgrade/v0.54)
- [Cosmos SDK Vote Extensions](https://docs.cosmos.network/sdk/latest/guides/abci/vote-extensions)
- [How Do L1 Validator Fees Work? (Avalanche)](https://docs.avax.network/blog/l1-validator-fee)
- [Nansen: Avalanche Q2 2026 Report](https://nansen.ai/post/avalanche-q2-2026-report)
- [Helium Q3 2026 Tokenholder Report 요약 (Solana Compass)](https://solanacompass.com/news/helium-q3-2026-tokenholder-report-data-credits-fall-to-718k-as-venue-wi-fi-lifts-access-points-33-and-hnt-issuance-hits-1358m)
- [Helium Docs: Tokens](https://docs.helium.com/tokens)
- [Helium upgrades to Solana](https://solana.com/news/helium-upgrades-to-solana)
- [Helium Founder Explains Why... Moving to Solana (Decrypt)](https://decrypt.co/110319/helium-founder-why-crypto-wireless-network-moving-solana?amp=1)
- [Akash Picks Solana, Prop 346 (Solana Compass)](https://solanacompass.com/news/akash-network-picks-solana-to-replace-its-cosmos-chain-as-akt-stakers-vote-on-prop-346)
- [Akash Prop 346 Passes (Solana Compass)](https://solanacompass.com/news/akash-network-votes-to-move-to-solana-as-prop-346-passes-with-97-support)
- [Akash to deprecate its Cosmos chain (The Block)](https://www.theblock.co/post/374318/akash-network-to-deprecate-its-cosmos-chain-begin-search-for-new-network)
- [AEP-76: Burn Mint Equilibrium on Akash](https://akash.network/roadmap/aep-76/)
- [WeatherXM Docs: Introduction](https://docs.weatherxm.com/introduction)
- [DIMO Is Migrating to Base](https://dimo.org/news/dimo-is-migrating-to-base)
- [DIMO Swaps Polygon to Base (Decrypt)](https://decrypt.co/295607/drive-earn-platform-dimo-ethereum-polygon-base)
- [Hivemapper: HONEY Burn and Mint](https://docs.hivemapper.com/honey-token/honey-burn-and-mint/)
- [Nodle Rewards Migration to ZKsync](https://paragraph.com/@nodle/LyLwaLt8LEbuWMcTLleu)
- [MapMetrics leaves Solana for peaq (Blockworks)](https://blockworks.com/news/mapmetrics-leaves-solana-for-peaq)
- [금융위, 디지털자산업법 제정안 발표 (법률신문)](https://www.lawtimes.co.kr/news/articleView.html?idxno=230148)
- [금융위원회: 가상자산이용자보호법 안내](https://www.fsc.go.kr/no040101?cnId=2330)
- [개인위치정보사업 허가제→등록제 (테크42)](https://www.tech42.co.kr/?p=31640)
- [방미통위 위치정보법 위반 사례집 (디지털데일리)](https://www.ddaily.co.kr/page/view/2026030310121237686)
- [EU Data Act](https://digital-strategy.ec.europa.eu/en/policies/data-act)
