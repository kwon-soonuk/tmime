# Fandom Appchain (L3) Litepaper v0

작성일: 2026-12-14

**Encore(가칭)는 팬 활동을 양도 불가 기록(CHEER)으로 남기고, 그 기록으로 티켓 우선권과 투표권을 배분하는 L3다.** Arbitrum One에 정산하고, 거래 가능한 FAN 토큰은 gas와 governance 연료로만 쓴다.

목적이 아직 정해지지 않아 기획·학습용 초안으로 썼고, 모든 수치는 구조를 보여주기 위한 가정이다. 가장 큰 미해결 리스크는 기술이 아니라 IP 파트너이고, 두 번째는 "FAN이 꼭 필요한가"다.

## 1. 문제와 thesis

**Thesis:** 팬의 기여를 거래 가능한 투기 자산이 아니라 **양도 불가능한 기록**으로 남기고, 그 기록으로 티켓 우선권과 투표권을 배분하는 L3. 가칭은 **Encore**다.

기존 팬 토큰의 핵심 실패는 가격이 팬 경험을 지배했다는 점이다. 그래서 이 설계는 "팬심은 사고팔 수 없다"를 원칙으로 둔다.

### 선례에서 배운 것

| 시기 | 사례 | 결과 | 교훈 |
| --- | --- | --- | --- |
| 2026년 9월 | [Soneium × DayOneDream](https://coindesk.cc/story/2026/09/sony-backed-soneium-partners-with-dayonedream-to-tokenize-k-pop-revenue) | Sony·Startale의 L2가 K-pop 공연·스트리밍·음원 수익 토큰화를 발표. 참여 자격은 규제에 따름 | 수익 공유형은 증권 규제 영역이고, 대형 IP를 가진 체인이 이미 진입했다 |
| 2026년 6월 | [FIFA L1 (Avalanche)](https://nansen.ai/post/avalanche-q2-2026-report) | 월드컵 onchain 티켓 옵션 2,500만 달러 이상 거래, 6월 활성 주소 1.4만 | 티켓팅은 실제 수요가 확인된 use case다 |
| 2026년 6월 | [Chiliz · Socios 팬 토큰](https://www.disruptionbanking.com/2026/06/08/how-chiliz-rewired-football-fan-engagement-before-the-2026-world-cup/) | CHZ는 2021년 고점 대비 96% 이상 하락. 서포터 단체는 "보유자 대부분이 투기자"라고 비판. 2026년 3월 SEC·CFTC가 팬 토큰을 digital collectible로 분류했다는 보도 | 거래 가능한 팬 토큰은 가격이 팬 경험을 삼킨다 |
| 2025년 3월 | [HYBE 블록체인 자회사 정리](https://cryptonews.com/news/k-pop-giant-and-btc-label-hybe-abandons-blockchain-project/) | Binary Korea의 2023년 매출 약 47만 원, 순손실 42.8억 원. 팬덤 플랫폼 THEUS 성과 부진 | 국내 최대 IP도 팬이 원하지 않는 블록체인으로는 실패했다 |

### Chain necessity test 답변

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 격리된 처리량이 필요한가 | 예 (가장 강한 근거) | 티켓 오픈 순간의 폭증을 공용 L2와 분리하고, 자체 sequencer로 공정한 순서 정책(anti-bot)을 건다 |
| 수수료·MEV 수익을 직접 가져가야 하나 | 예 | Sequencer 수익을 팬덤 treasury로 모아 아티스트와 팬에게 환원한다 |
| 자체 gas token이 필요한가 | 약한 예 | 팬덤 token으로 수수료를 받되, 사용자에겐 paymaster로 숨긴다 |
| Validator를 직접 정해야 하나 | 아니오 | Consensus는 아래 레이어에서 상속받는다. L1은 필요 없다 |

결론은 결정 트리상 **L3**다. Q1은 통과하고, Q2는 아니오, Q3는 기존 L2 생태계 쪽이다.

**자체 비판:** 가장 강한 근거가 티켓팅 순서 정책이라는 것은, 이 체인의 킬러 앱이 사실상 티켓팅 하나라는 뜻이다. 투표와 보상만이라면 기존 L2 위 token으로 충분하다.

## 2. 사용자와 핵심 루프

루프의 중심은 "참여 → 기록 → 우선권·발언권 → 더 깊은 참여"다. 돈(FAN token)은 루프를 돌리는 연료일 뿐, 루프의 보상이 아니다.

| 참여자 | 원하는 것 | 주는 것 | Encore에서 받는 것 |
| --- | --- | --- | --- |
| 팬 | 공정한 티켓, 인정, 아티스트와의 연결 | 시간, 참여, 구매 | CHEER 기록, 티켓 우선권, 투표권 |
| IP holder (소속사) | 암표 감소, 팬 데이터, 새 수익 | IP 라이선스, 공식 이벤트 | Sequencer 수익 일부, 팬 인사이트 |
| 파트너 (공연장·굿즈·예매처) | 진짜 팬 타깃팅 | 혜택, 재고 | 검증된 팬 등급 조회 |
| 개발자 | 팬 앱을 만들 기반 | 미니앱, 도구 | Ecosystem grant (FAN) |

> 그림 생략 (Markdown 판): 팬심은 사고팔 수 없고, 쌓을 수만 있다 (Encore 핵심 루프 · 4단계, 강화 고리 1개)
**용어:** CHEER는 SBT(Soulbound Token, 양도 불가 토큰) 형태의 활동 기록이다. 사고팔 수 없으므로 가격이 없고, 시즌이 지나면 가중치가 줄어 요즘의 팬이 옛날 대량 보유자보다 밀리지 않는다.

**연료층:** FAN은 gas와 governance에 쓰지만 팬은 보지 못한다. IP holder나 treasury가 paymaster로 수수료를 대납한다. Sequencer 수익은 treasury로 들어가 보상 풀과 운영비가 된다.

**자체 비판:** ③의 혜택이 실재해야 루프가 돈다. 티켓 우선권은 IP holder와 예매처가 동의해야만 존재하므로, 이 루프는 파트너 없이는 시작조차 하지 못한다.

## 3. 아키텍처

v0 기본안은 **Arbitrum One에 정산하는 AnyTrust 모드 Arbitrum chain**이다. Custom gas token 요건이 문서로 명확하고, Xai·ApeChain 같은 consumer L3 선례가 같은 구성이다.

> 그림 생략 (Markdown 판): Encore는 Arbitrum One에 정산하고, Ethereum 보안을 두 단계 건너 빌린다 (Encore v0 아키텍처 · L3 → L2 → L1)
팬의 트랜잭션은 L3에서 처리되고, 그 결과가 Arbitrum One을 거쳐 Ethereum까지 올라간다. 데이터 자체는 Ethereum이 아니라 위원회(DAC)가 보관한다는 점이 가장 큰 신뢰 가정이다.

### 설계 결정

| 결정 | v0 선택 | 대안 | 이유와 대가 |
| --- | --- | --- | --- |
| 정산 L2 | Arbitrum One | Base 위 OP Stack L3 | Arbitrum One에 정산하면 수익 10% 공유(AEP) 대상이 아니다. 대신 Base는 L2 활성 주소의 약 70%를 가져 distribution이 우세하다 |
| 스택 | Arbitrum chains | OP Stack (Custom Gas Token v2) | Arbitrum은 표준 ERC-20, rebasing·전송 수수료 금지, fee token pricer 필요 등 요건이 명확하다. OP Stack CGT v2는 18 decimals만 지원하고 legacy와 호환되지 않는다 |
| DA | AnyTrust DAC | Rollup 모드, Celestia | 팬 활동은 소액·대량이라 비용이 우선이다. 티켓 같은 고가 자산이 커지면 rollup 모드 전환을 검토한다 |
| Proof | Optimistic (BoLD) | ZK (ZK Stack) | 도구 성숙도 우선. 출금 지연(Arbitrum One 약 6일 8시간 + L3 기간)은 fast bridge로 완화한다 |
| Sequencer | 팀 단일 운영 (v0) | Shared 또는 탈중앙 sequencer | 단순함이 우선이다. 장애 시 체인이 멈추므로 force inclusion 경로를 문서화한다 |
| 계정 | Passkey smart account + paymaster | 일반 지갑 | 팬이 seed phrase를 몰라도 된다. Pectra에 들어간 EIP-7702로 기존 EOA도 수수료 대납·일괄 처리를 쓸 수 있다 |
| 신원 | 오프체인 본인인증 → onchain attestation | 무인증 | 1인 1계정으로 sybil과 암표를 막는다. 개인정보는 체인에 올리지 않는다 |
| 티켓 드롭 | CHEER 가중 추첨 (commit-reveal) | 선착순 | 순서 경쟁 자체를 없애 봇의 우위를 없앤다 |

출처: [Arbitrum custom gas token](https://docs.arbitrum.io/launch-orbit-chain/configure-your-chain/common-configurations/use-a-custom-gas-token-rollup), [OP Stack Custom Gas Token](https://docs.optimism.io/operators/chain-operators/features/custom-gas-token), [Protofire stack 비교](https://protofire.io/guides/rollup-stacks/), [EIP-7702 (Alchemy)](https://www.alchemy.com/blog/account-kit-now-supports-eip-7702), [0xapriori L2 리포트](https://github.com/0xapriori/ethereum-reports/blob/main/ethereum/state-of-ethereum-l2-ecosystem-march-2026.md).

**자체 비판:** 추첨형 드롭이 순서 경쟁을 없애면, 섹션 1의 "자체 sequencer로 공정한 순서"라는 근거는 약해진다. 남는 근거는 트래픽 격리와 수익 귀속이다. 정직하게 말해 v0의 체인 필요성은 "있으면 좋은" 수준이고, 파트너 규모가 커져야 필수가 된다.

## 4. Tokenomics 초안

Encore는 **돈과 팬심을 분리한 2-token 구조**다. FAN은 거래 가능한 연료이고, CHEER는 거래 불가능한 팬심 기록이다. 아래 수치는 모두 구조를 보여주기 위한 가정이다.

| 항목 | FAN | CHEER |
| --- | --- | --- |
| 형태 | ERC-20 (Arbitrum One 원본, L3 gas) | SBT 포인트 (L3 전용) |
| 거래 | 가능 | 불가. FAN으로 교환도 불가 |
| 공급 | 고정 10억 개 | 상한 없음. 활동할 때마다 발행, 시즌 종료 시 50% 감쇠 |
| 용도 | Gas, protocol governance, 운영자 staking, grant | 티켓 추첨 가중치, 팬덤 투표, 굿즈 선예약 |
| 얻는 법 | 시즌 보상, grant, 시장 구매 | 인증된 활동만 (체크인, 공식 이벤트, 투표, 구매) |

### CHEER 규칙

- 구매로 쌓이는 CHEER는 시즌 전체의 30% 이하로 제한한다. 돈으로 팬심을 사는 우회로를 막기 위해서다.
- 추첨 가중치는 CHEER의 제곱근(√CHEER)으로 계산한다. Sublinear weighting이라고 하며, 활동량이 100배인 팬도 당첨 가중치는 10배만 받는다.
- 시즌 감쇠로 새 팬이 여러 해 뒤처지지 않게 한다.

### FAN 배분 (총 10억 개)

| 대상 | 비율 | Unlock |
| --- | --- | --- |
| 커뮤니티 보상 | 35% | TGE에 테스트넷 시즌 참여자 airdrop 5%, 나머지는 5년간 매년 30→25→20→15→10%씩 배출 |
| Ecosystem·파트너 | 20% | 4년 선형 |
| Treasury | 15% | 거버넌스 승인 시에만 사용 (paymaster 예산 등) |
| 팀·기여자 | 15% | 4년 vesting, 1년 cliff |
| IP holder | 10% | 4년 vesting, 1년 cliff |
| 초기 유동성 | 5% | TGE에 전량 |

외부 투자자 몫은 두지 않았다(학습용 가정). TGE(Token Generation Event)는 토큰이 처음 발행되고 유통되기 시작하는 시점이다. Vesting은 약속된 물량을 시간에 걸쳐 푸는 것이고, cliff는 그 전에 아무것도 풀리지 않는 대기 기간이다.

> 차트 생략 (Markdown 판): 유통량은 TGE 1억 개에서 4년 차 8.2억 개로 8배 넘게 늘어난다 (설명용 가정 수치 · 이 문서에서 설계, TGE\~5년)
### 흐름: sources와 sinks

| 흐름 | 방향 | 메커니즘 |
| --- | --- | --- |
| 시즌 보상·grant | FAN 유입 | 커뮤니티·ecosystem 풀에서 배출 |
| Gas | 순환 | Paymaster가 낸 수수료가 sequencer 수익을 거쳐 treasury로 돌아옴 |
| 운영자 staking | 잠김 | DAC 멤버와 향후 sequencer 운영자가 FAN을 담보로 잠근다 |
| 거버넌스 제안 보증금 | 잠김 | 스팸 제안 시 몰수 |
| 굿즈·이벤트 결제 수수료 | 소각 | 결제액의 일부를 소각 |

가격을 지지하는 장치(buyback 약속 등)는 넣지 않는다. FAN이 투자 상품처럼 보이지 않게 하기 위해서다.

**자체 비판:**

- FAN의 실수요가 약하다. 팬은 gas를 보지 않고 governance 참여는 소수다. 남는 수요는 운영자 staking과 파트너 결제뿐이다.
- 이것은 투기 억제라는 의도와 맞지만, 동시에 팀·IP holder에게 준 FAN의 보상 가치도 낮춘다. 인센티브와 투기 억제가 서로 충돌한다.
- TGE 유통량 10%는 여전히 낮다. 낮은 유통량과 높은 완전 희석 가치(low float, high FDV)의 문제가 일부 남는다.
- √CHEER 가중치는 1인 1계정 인증이 뚫리면 무너진다. 계정을 쪼개면 가중치 합이 커지기 때문이다.

## 5. Governance

Encore는 **이원 거버넌스**를 목표로 한다. 돈의 문제(수수료, treasury, 업그레이드)는 FAN 보유자가, 팬덤의 문제(이벤트, 투표 의제)는 CHEER 보유자가 정한다. 처음부터 탈중앙화하지 않고 단계적으로 옮겨간다(progressive decentralization).

| 단계 | 누가 결정하나 | Upgrade key | 다음 단계 전환 조건 |
| --- | --- | --- | --- |
| Stage 0 (출시\~1년) | 운영 재단 multisig, IP holder 1석 포함 | 재단 multisig, 즉시 업그레이드 | 보안 감사 완료, 월 활성 팬 목표 달성 |
| Stage 1 (1\~3년) | FAN 하원(프로토콜·treasury) + CHEER 상원(팬덤 의제). Security Council이 긴급권 보유 | Security Council, 업그레이드에 timelock 적용 | DAC 멤버 외부 다변화, sequencer 장애 대응 검증 |
| Stage 2 (3년\~) | 대부분 onchain 투표. Security Council은 명백한 버그에만 개입 | DAO + 긴 timelock | — |

**용어:** Multisig는 여러 명 중 일정 수가 서명해야 실행되는 지갑이다. Timelock은 결정과 실행 사이에 일부러 두는 대기 시간으로, 반대하는 사용자가 빠져나갈 시간을 준다. Security Council은 긴급 상황에서만 개입하는 소수 서명자 위원회다.

**IP holder 권한:** 아티스트 브랜드와 IP 사용에 관한 의제에만 거부권을 갖는다. 프로토콜과 treasury에는 표가 없다.

**자체 비판:** IP holder 거부권은 탈중앙화와 충돌한다. 하지만 IP 없이는 체인의 의미가 없으므로 현실적인 타협이다. 또 DAO 투표율은 대체로 낮아서, 상원은 √CHEER 가중과 낮은 정족수로 설계해야 한다. 전환 조건의 구체 수치는 아직 정하지 않았다.

## 6. Red-team: 극단 시나리오

가장 치명적인 시나리오는 기술이 아니라 **IP 철수**다. 나머지는 설계로 완화할 수 있지만, IP가 떠나면 체인의 존재 이유가 사라진다.

| 시나리오 | 무슨 일이 생기나 | 대응 | 남는 위험 |
| --- | --- | --- | --- |
| 아티스트 계약 종료, IP 철수 | 티켓·투표 혜택이 사라지고 루프가 멈춤 | 멀티 아티스트 구조(아티스트별 시즌), CHEER는 팬 개인 기록으로 유지 | 단일 IP에 기대는 초기에는 치명적 |
| 티켓 오픈 트래픽 100배 | Sequencer 지연, 몰린 요청 일부 실패 | 추첨 방식이라 마감 전 제출만 하면 됨(순서 무관), 사전 부하 테스트 | 지연에 따른 불만 |
| Sybil·봇 farming | 계정을 쪼개 CHEER와 당첨 확률을 부풀림 | 본인인증 1인 1계정, √CHEER 가중 | 인증 계정 대여·매매 |
| FAN 가격 폭락 | 팬 반발, 팀 인센티브 붕괴 | 팬 경험은 CHEER 기반이라 가격과 분리, gas는 treasury가 대납 | 팀·IP 보상 가치 하락 |
| 공연 당일 sequencer 장애 | 입장 체크인 기록 불가 | 오프라인 서명 후 사후 제출, force inclusion 경로 | 실시간 혜택 지연 |
| DAC 담합·데이터 보류 | 상태를 재구성할 수 없음 | DAC 멤버 다변화(재단, IP holder, 예매처, 독립 운영자) | AnyTrust 신뢰 가정 자체 |
| 규제 당국이 FAN을 증권으로 판단 | 발행·유통 제한 | 수익 배분·가격 지지 장치 없음, 백서 공시 준비 | 법 미확정 |
| 본인인증 연계 개인정보 유출 | 법적 책임, 신뢰 붕괴 | 체인에는 증명만, 원본은 인증 사업자가 보관 | 계정과 신원을 잇는 키 관리 |

**자체 비판:** 이 표는 "대응"이 모두 작동한다고 가정한다. 실제로는 부하 테스트와 추첨 공정성 시뮬레이션으로 하나씩 검증해야 한다.

## 7. 법·규제 메모 (한국)

한국에서는 **증권인가를 먼저, 그다음 가상자산인가**를 판단한다. CHEER와 Ticket NFT는 가상자산 범위 밖에 두도록 설계했고, 규제 부담은 거래 가능한 FAN에 집중된다. 이 메모는 법률 자문이 아니다.

| 자산 | 성격 | 예상 분류 | 설계로 낮추는 법 |
| --- | --- | --- | --- |
| CHEER | 양도 불가, 활동·자격 증명 | 가상자산 아닐 가능성 높음 | 거래·교환·결제 기능을 어떤 경로로도 열지 않는다 |
| Ticket NFT | 한정 수량, 관람 목적 | 회색지대 | 정가 재판매도 2차 거래로 볼 수 있으므로, 재판매 범위를 검토한다 |
| FAN | 거래 가능, gas 결제 | 가상자산 가능성 높음. 수익 배분이 있으면 증권 가능성 | 수익 배분·가격 지지 없음, 이익 기대를 주는 마케팅 금지 |

- **증권성:** 금융위의 토큰 증권 가이드라인(2023년 2월 6일)은 형식·명칭·기술이 아니라 실질로 판단한다. 백서뿐 아니라 묵시적 계약, 스마트 컨트랙트, 수익 분배, 광고·권유까지 본다([BKL 뉴스레터](https://www.bkl.co.kr/law/insight/newsletter/5362)).
- **가상자산:** 가상자산이용자보호법은 2024년 7월 19일 시행됐다. 금융위 NFT 가이드라인(2024년 6월 10일)은 공연 티켓처럼 한정 수량·관람 목적이거나 2차 거래가 불가능하면 가상자산이 아닐 가능성이 높다고 본다. 대량 발행, 분할 가능, 결제 수단, 다른 가상자산과 교환 가능이면 반대다([금융위 보도자료](https://www.fsc.go.kr/no010101/82418)).
- **발행(ICO):** 「디지털자산업의 혁신과 이용자 보호에 관한 법률」 금융위 제정안(2026년 11월 24일 공개)은 백서를 금융위에 신고·공개하고 숙의기간을 거친 뒤 판매를 권유하는 방식으로 국내 ICO를 허용하는 방향이다. 최종 조문과 시행일은 미확정이다([정리 글](https://www.mettafriend.com/2026/11/korea-digital-asset-basic-act-won-stablecoin.html)).
- **참고(해외):** 2026년 3월 SEC·CFTC가 팬 토큰을 digital collectible로 분류했다는 보도가 있다. 2차 보도만 확인했고 원문은 보지 못했다.

실제 발행 전에는 가상자산·자본시장법 전문 변호사의 검토가 필요하다. 개인정보보호법(본인인증 연계)도 별도 검토 대상이다.

## 8. 다음 단계와 자체 피드백

v1에서 가장 먼저 답할 질문은 **"FAN 없이도 되는가"**다. ETH를 gas로 쓰고 CHEER만 두는 더 단순한 설계와 비교해야 한다.

### 열린 질문

- [ ] 목적: 학습, 포트폴리오, 실제 출시 중 무엇인가
- [ ] 첫 IP 파트너는 어떤 규모인가 (대형 기획사, 중소 기획사, 인디 아티스트)
- [ ] 정산 L2: 비용과 요건이 명확한 Arbitrum One인가, 사용자가 많은 Base인가
- [ ] FAN을 유지할 것인가, CHEER-only로 단순화할 것인가

### 다음 산출물 (로드맵 3단계)

1. Tokenomics 시뮬레이션: FAN 유통량, CHEER 분포, √CHEER 추첨의 공정성을 스프레드시트로 검증한다.
2. 컨트랙트 명세: CHEER SBT와 commit-reveal 추첨의 규칙을 코드 없이 명세로 쓴다.
3. Testnet 실습: Arbitrum Sepolia 위에 L3 devnet을 띄워 custom gas token을 실험한다.
4. 사용자 인터뷰: 팬 10명에게 "양도 불가 기록으로 티켓 우선권을 준다면 쓰겠는가"를 묻는다.

### 자체 피드백

- **가장 약한 가정:** IP 파트너 확보. 기술 설계 전체가 이를 전제로 한다.
- **체인 필요성:** 추첨형 드롭을 도입하면서 자체 sequencer의 논거가 약해졌다. v0 기준으로 L3는 필수가 아니라 선택이다.
- **수치:** 배분, unlock, 30% 상한, 50% 감쇠는 모두 근거 없는 설명용 가정이다.
- **자료:** 규제 해석은 법률 원문이 아니라 보도자료·로펌 뉴스레터·블로그에 기대고, 선례 수치는 2차 보도다.
- **용도:** 기획·학습용이며 투자 조언이 아니다.

### 출처

- [Soneium × DayOneDream (coindesk.cc, 2026-09)](https://coindesk.cc/story/2026/09/sony-backed-soneium-partners-with-dayonedream-to-tokenize-k-pop-revenue)
- [Avalanche Q2 2026 Report (Nansen)](https://nansen.ai/post/avalanche-q2-2026-report)
- [How Chiliz Rewired Football Fan Engagement (Disruption Banking, 2026-06)](https://www.disruptionbanking.com/2026/06/08/how-chiliz-rewired-football-fan-engagement-before-the-2026-world-cup/)
- [HYBE Abandons Blockchain Project (Cryptonews, 2025-04)](https://cryptonews.com/news/k-pop-giant-and-btc-label-hybe-abandons-blockchain-project/)
- [하이브 바이너리 코리아 정리 (뉴스1, 2025-03)](https://www.news1.kr/amp/finance/blockchain-fintech/5734211)
- [Arbitrum: custom gas token](https://docs.arbitrum.io/launch-orbit-chain/configure-your-chain/common-configurations/use-a-custom-gas-token-rollup)
- [OP Stack: Custom Gas Token](https://docs.optimism.io/operators/chain-operators/features/custom-gas-token)
- [Rollup Framework Comparison 2026 (Protofire)](https://protofire.io/guides/rollup-stacks/)
- [EIP-7702 (Alchemy)](https://www.alchemy.com/blog/account-kit-now-supports-eip-7702)
- [State of the Ethereum L2 Ecosystem, March 2026 (0xapriori)](https://github.com/0xapriori/ethereum-reports/blob/main/ethereum/state-of-ethereum-l2-ecosystem-march-2026.md)
- [토큰 증권 가이드라인 해설 (BKL)](https://www.bkl.co.kr/law/insight/newsletter/5362)
- [NFT의 가상자산 해당 여부 가이드라인 (금융위)](https://www.fsc.go.kr/no010101/82418)
- [디지털자산기본법 정리 (Mettafriend, 2026-11)](https://www.mettafriend.com/2026/11/korea-digital-asset-basic-act-won-stablecoin.html)
