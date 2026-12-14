# 2. Gil · L2 · AI agent 결제

**Gil(길, 가칭)은 AI 에이전트가 API·데이터·연산을 부를 때마다 달러 스테이블코인으로 값을 치르는 Ethereum ZK rollup이다. 모든 지불 계정에는 체인 규칙으로 지출 한도가 걸린다.** 전제는 두 가지다. 에이전트 결제는 이미 수억 건 규모이고, 맡긴 돈을 통제하는 방식은 아직 표준이 없다. 가장 큰 위험은 Base가 x402 배치 정산과 Coinbase 유통망으로 같은 일을 충분히 싸게 해내는 것이다. 그러면 별도 체인이 있을 이유가 사라진다.

## 1. 문제와 thesis

**Thesis:** 에이전트 결제에 모자란 것은 싼 blockspace가 아니다. "이 네트워크의 모든 지불 계정에는 상한이 있다"는 보증이 모자라고, Gil은 이 보증을 체인 전체의 규칙으로 만든다.

비용 문제는 상당 부분 풀렸다. Base 문서 예시로는 20만 gas 실행비가 약 0.002달러다(ETH 2,000달러 가정, L1 데이터비 제외). 반면 Fireblocks는 x402·AP2·MPP·ACP 어디에도 '서명 전 한도 강제'와 '세션 중 차단'이 없다고 지적한다.

| 시기 | 사례 | 결과 | 교훈 |
| --- | --- | --- | --- |
| 2026-09 | [Circle Arc 메인넷](https://www.theblock.co/news/ecosystems/2026-09-16-circle-launches-arc-mainnet-with-blackrock-and-visa-among-validators-mints-10-billion-arc-tokens-415250) | USDC로 gas를 내는 L1. PoA(허가된 검증자) 방식이고 BlackRock·Visa 등이 참여. ARC 100억 개를 발행했으나 공개 출시는 미정 | 스테이블코인 gas는 더 이상 차별점이 아니다 |
| 2026-07 | [x402 Foundation 출범](https://www.linuxfoundation.org/press/linux-foundation-announces-operational-launch-of-x402-foundation-to-standardize-internet-native-payments-for-ai-agents-and-applications) | Linux Foundation 산하. Google·Stripe·Visa·Kite AI 등 40개 회원 | 표준은 중립 재단이 쥐고 있다. Gil은 따르는 쪽이다 |
| 2026-06\~10 | [Base x402 1억 건](https://cointelegraph.com/news/agentic-payment-activity-surpasses-100m-transactions-on-base), [3분기 1.38억 건](https://aiweekly.co/alerts/chainalysis-base-x402-agentic-payments-hit-138m-in-q3-with-87-under-10-cents), [Glenbrook 분석](https://glenbrook.com/payments_news/the-x402-foundation-activated-a-27-year-old-internet-code-200-million-transactions-later-the-real-volume-is-still-tiny/) | 87%가 10센트 미만. 초기 급증은 PING 밈코인이 이끌었다. Artemis는 95% 이상을 실거래가 아닌 신호로 본다 | 건수는 수요의 증거가 아니다. 모두 2차 보도다 |
| 2026-05 | [x402 배치 정산](https://cointelegraph.com/news/coinbase-launches-x402-batch-settlement-ai-payments?rand=6792) | 에스크로와 누적 바우처로 정산을 묶는다. gas는 facilitator가 대신 낸다 | 범용 L2에서도 초소액 결제 비용 문제가 대부분 풀린다 |
| 2026-04 | [Kite 메인넷](https://www.avalanche.com/about/blog/1-9-billion-interactions-later-it-goes-live) | 독립 Avalanche L1. 테스트넷 상호작용 19억 회, 3,300만 달러 조달, PayPal 파일럿([Nansen 보고서](https://nansen.ai/post/avalanche-q2-2026-report)도 같은 수치) | 전용 체인 수요 신호는 있다. 다만 지표가 테스트넷 기준이고 자체 보고다 |
| 2026-03 | [Tempo 메인넷과 MPP](https://www.theblock.co/news/ecosystems/2026-03-18-tempo-mainnet-goes-live-with-machine-payments-protocol-for-agents-394131) | Stripe·Paradigm 계열 L1. 시리즈 A 5억 달러. 세션 방식으로 소액 결제를 모아 정산 | 경쟁자의 체급이 다르다 |
| 2026-01 | [ERC-8004](https://www.theblock.co/news/ecosystems/2026-01-28-ethereum-ai-agentic-economy-mainnet-387345) | 에이전트의 신원·평판·검증 레지스트리 표준. L2에도 배포할 수 있다 | 에이전트 신원은 새로 만들지 말고 재사용한다 |
| 2025-09 | [Mantle의 OP Succinct 전환](https://blog.succinct.xyz/mantle/) | 최종성 약 1시간, 출금 6시간(Succinct 자체 주장) | OP Stack에서 ZK로 옮긴 실전 사례가 있다 |

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 격리된 처리량이 필요한가 | 약하게 예 | 배치 정산을 쓰면 온체인 건수가 크게 준다. 다만 PING 같은 소음에서 수수료를 떼어 내고 USD 단가를 약속하려면 전용 blockspace가 낫다 |
| 수수료·MEV 수익을 직접 가져가야 하나 | 예, 그러나 작다 | 시퀀서 수익이 GIL 스테이킹의 유일한 실질 보상이다. 결제 흐름의 MEV는 작아야 정상이고, 뽑아내면 신뢰가 깨진다 |
| 자체 gas token이 필요한가 | 아니다 | gas는 USDC 기반 래핑 토큰이 맡는다. GIL은 gas가 아니라 시퀀서 담보다 |
| Validator·consensus를 직접 정해야 하나 | 아니다 | 정산·DA·최종성은 Ethereum이 맡는다. Gil이 정하는 것은 거래 순서(시퀀서)뿐이다 |

**자체 비판:** 네 질문 중 강하게 "예"인 답이 없다. Gil의 존재 이유는 '정책 의무화'라는 불변식 하나에 기댄다. 그마저도 Base 위 컨트랙트로 상당 부분 흉내 낼 수 있다(추정).

## 2. 사용자와 핵심 루프

| 참여자 | 원하는 것 | 주는 것 | 받는 것 |
| --- | --- | --- | --- |
| 에이전트 운영사 | 예산을 맡기되 사고 상한은 고정 | USDC 예치, 정책 설정 | 호출별 영수증, 한도 강제, 감사 로그 |
| AI 에이전트 | 사람 개입 없이 호출마다 결제 | 서명된 바우처 | API·데이터·연산 결과 |
| 판매자(API·데이터·GPU) | 떼이지 않는 돈, 빠른 정산 | 서비스 | USDC, 평판 기록 |
| 시퀀서 운영자 | 안정적인 수수료 수입 | 서버, GIL 담보, 가동률 | 순수익 몫(USDC), 초기 GIL 보상 |
| Facilitator·지갑 사업자 | 낮은 통합 비용 | x402·MPP 연동 | 서비스 수수료, 정책 모듈 재사용 |
| Ethereum | blob 수요 | 정산·DA·최종성 | blob 수수료 |

1. 운영사가 USDC를 Gil로 옮긴다. 그리고 에이전트의 스마트 계정에 정책을 건다. 건당·일 한도, 허용 판매자, 만료일이 들어간다.
2. 에이전트는 x402 요청을 받으면 session key로 누적 바우처에 서명한다. 판매자는 바로 검증하고 응답한다.
3. 판매자의 channel manager가 바우처를 모아 Gil에서 한 번에 정산한다. 이때 정책 모듈이 한도를 다시 확인한다.
4. 시퀀서는 수수료를 받아 일부를 GIL 스테이커와 나눈다. 배치는 blob으로 Ethereum에 올라가고 ZK proof로 확정된다. "Gil 계정은 상한이 보장된다"는 신뢰가 판매자를 더 끌어온다.

**용어:** rollup은 거래를 모아 Ethereum에 기록하며 보안을 빌리는 체인이다. ZK proof는 계산이 옳다는 수학적 증명이다. blob은 rollup 데이터를 싸게 싣는 Ethereum의 임시 데이터 칸이다. 시퀀서는 거래 순서를 정하는 운영자다. account abstraction(AA)은 계정을 스마트 컨트랙트로 만들어 규칙을 넣는 방식이다. session key는 권한과 기간이 제한된 임시 키다. x402는 HTTP 402 응답으로 결제를 요구하는 개방 표준이다. 바우처는 누적 지급액에 대한 서명된 약속이다.

## 3. 아키텍처

Gil v0는 OP Stack에 OP Succinct ZK validity proof를 붙인 단일 시퀀서 rollup이다. 데이터는 Ethereum blob에 올리고, gas는 USDC를 1:1로 담보한 18자리 래핑 토큰(gUSD, 가칭)으로 받는다. 그 전에 0단계로 정책 모듈을 Base에 먼저 배포해 수요를 확인한다.

| 결정 | v0 선택 | 대안 | 이유와 대가 |
| --- | --- | --- | --- |
| 정산·레이어 | Ethereum L2 | Base 위 L3(Base Appchain), 독립 L1(Kite·Tempo·Arc 방식) | 유동성과 표준이 모인 Ethereum의 보안을 빌린다. 대가: blob 비용과 Ethereum 업그레이드 일정에 묶인다. Glamsterdam은 2026-12-15에 Hoodi 테스트넷에 올라가지만 메인넷 날짜는 아직 없다 |
| 스택 | OP Stack + Custom Gas Token v2 | ZK Stack, Arbitrum Orbit, Base Appchain | Base와 실행 환경이 같아 x402 SDK·지갑·인덱서를 그대로 쓴다. ZK Stack도 ERC-20을 gas로 지원하지만 이 도구 호환성에서 밀린다. Orbit은 Encore와 겹친다. 대가: CGT v2는 18자리 토큰만 받는다. 그래서 6자리인 USDC를 래핑해야 한다 |
| Proof | OP Succinct validity proof(SP1) | OP Succinct Lite(Celo의 ZK fault proof), Cannon·Kona 낙관적 증명, ZKsync Airbender | 출금이 빨라야 판매자가 빨리 현금화한다. 대가: prover 비용과 Succinct 의존. Mantle은 tx당 0.002달러 이하라고 주장한다. Optimism은 OP Mainnet부터 적용한다고만 밝혔다 |
| DA | Ethereum blob | EigenDA(Mantle·Celo), validium | 2026-01-07 BPO2 이후 블록당 blob target은 14개, max는 21개다. 결제 기록은 감사 대상이라 가장 강한 DA를 고른다. 대가: blob 수수료가 출렁인다. 배치 정산으로 데이터량을 줄여 상쇄한다 |
| 시퀀서 | v0는 단일 시퀀서 + L1 강제 포함 경로. v1은 GIL 스테이킹 기반 회전 시퀀서 5\~15곳 | shared sequencer, based sequencing | 결제는 낮은 지연이 먼저다. based 방식은 L1 블록 시간에 묶인다. Taiko의 선확인(preconf)도 1단계에서는 화이트리스트였다. 대가: 초기 중앙화와 검열 위험 |
| 계정·UX | 지불 계정은 스마트 계정만 허용(ERC-4337, EIP-7702). 정책 모듈은 의무. ERC-8004 신원을 연결하고 x402·MPP를 모두 지원 | 선택형 AA(Base 방식), 자체 신원 표준 | "모든 지불자에게 상한이 있다"는 불변식이 핵심 차별점이다. 대가: EOA(일반 개인키 지갑)로 직접 결제할 수 없어 기존 도구 일부가 불편해진다 |
| 브리지 | 표준 브리지 + gUSD 래퍼(USDC 1:1, 발행 속도 제한) | 제3자 브리지, Circle의 직접 지원(가능성 미확인) | OP CGT v2는 프로토콜에 브리지를 넣지 않는다. 대가: 래퍼가 디페그되거나 해킹되면 gas와 결제가 함께 멈춘다 |

출처: [OP CGT 문서](https://docs.optimism.io/op-stack/features/custom-gas-token), [Upgrade 18](https://gov.optimism.io/t/upgrade-18-custom-gas-token-v2-and-kona-proofs/10576), [Optimism×Succinct](https://optimism.io/blog/optimism-partners-with-succinct-as-preferred-provider-to-accelerate-zk-proving-on-the-superchain), [Mantle](https://blog.succinct.xyz/mantle/), [Celo Jello](https://forum.celo.org/t/jello-hardfork-successfully-activates-on-mainnet-introducing-op-succinct-lite/12754), [ZK Stack base token](https://docs.zksync.io/zk-stack/running/custom-base-tokens), [ZKsync 2026 로드맵](https://www.theblock.co/amp/post/385311/zksync-real-world-2026-roadmap), [BPO2](https://www.theblock.co/news/business/2026-01-07-ethereum-rolls-out-final-planned-blob-parameters-only-fork-as-final-step-in-fusaka-upgrade-384709), [Glamsterdam](https://theblock.co/news/ecosystems/2026-11-27-ethereum-devs-schedule-glamsterdam-upgrade-hoodi-447051), [Base 수수료](https://docs.base.org/chain/fees), [Base Appchain](https://docs.cdp.coinbase.com/base-appchains/introduction/custom-gas-token), [Taiko](https://www.theblock.co/post/366499/based-rollup-taiko-activates-preconfirmations-to-speed-up-its-layer-2-transactions), [Pectra](https://www.theblock.co/news/ecosystems/2025-05-07-ethereum-pectra-upgrade-353407).

**자체 비판:** 차별점 대부분은 컨트랙트로도 만들 수 있다. 체인만 할 수 있는 일은 EOA 결제 금지와 USD gas 두 가지다. Base는 수수료를 ETH로만 걷지만, paymaster를 쓰면 ERC-20으로 대신 낼 수 있다. 그래서 USD gas의 이점도 작다. Base에는 이미 200ms Flashblocks가 있다. Mantle은 EigenDA를 쓰므로 OP Succinct와 Ethereum blob을 함께 쓸 때의 실제 비용은 아직 모른다.

## 4. Tokenomics 초안

모든 수치는 설명용 가정이다.

| 항목 | 내용 |
| --- | --- |
| 이름 | GIL |
| 역할 | 시퀀서 담보(slashing 대상), 시퀀서 순수익 몫을 받을 권리, 파라미터 투표 |
| gas 여부 | 아님. gas는 gUSD |
| 총공급 | 10억 개 고정 |
| 인플레이션 | 없음. 초기 보상은 미리 떼어 둔 풀에서 지급 |
| 사용자 노출 | 에이전트와 판매자는 GIL을 몰라도 된다 |

| 대상 | 비율 | Unlock |
| --- | --- | --- |
| 생태계·판매자 통합 보조금 | 20% | TGE 10%, 나머지 4년 선형 |
| 시퀀서 부트스트랩 보상 | 15% | TGE 0%, 5년 선형(조건부 지급) |
| 재단 운영 | 15% | TGE 20%, 나머지 4년 선형 |
| 핵심 기여자 | 18% | 1년 cliff 후 3년 선형 |
| 초기 투자자 | 17% | 1년 cliff 후 2년 선형 |
| 테스트넷 운영자·개발자 회고 배분 | 10% | TGE 50%, 나머지 1년 선형 |
| 유동성 | 5% | TGE 100% |
| 합계 | 100% |  |

유통량(단위: 백만 개, 스테이킹 잠금은 반영하지 않음):

| 대상 | TGE | 1년 | 2년 | 3년 | 4년 | 5년 |
| --- | --- | --- | --- | --- | --- | --- |
| 생태계 보조금 | 20 | 65 | 110 | 155 | 200 | 200 |
| 시퀀서 부트스트랩 | 0 | 30 | 60 | 90 | 120 | 150 |
| 재단 | 30 | 60 | 90 | 120 | 150 | 150 |
| 핵심 기여자 | 0 | 0 | 60 | 120 | 180 | 180 |
| 초기 투자자 | 0 | 0 | 85 | 170 | 170 | 170 |
| 회고 배분 | 50 | 100 | 100 | 100 | 100 | 100 |
| 유동성 | 50 | 50 | 50 | 50 | 50 | 50 |
| 합계 | 150 | 305 | 555 | 805 | 970 | 1,000 |

| 흐름 | 방향 | 메커니즘 |
| --- | --- | --- |
| 시퀀서 순수익 몫 | 스테이커에게 USDC 유입 | L2 수수료에서 blob·proof 비용을 뺀 금액의 50%를 활동 중인 시퀀서와 위임자에게 분배 |
| 부트스트랩 보상 | GIL 공급 증가 | 가동률과 검열 없음 조건을 채울 때만 지급 |
| 생태계 보조금 | GIL 공급 증가 | 판매자·facilitator 통합 마일스톤을 달성하면 지급 |
| 스테이킹 잠금 | 유통 감소 | 시퀀서 슬롯마다 최소 담보, 언스테이킹 21일 대기 |
| Slashing | GIL 소각 | 장시간 다운, 검열 증명, 선확인 위반 |
| 보험기금 | USDC 적립 | 순수익의 10%를 정책 모듈 버그 피해 보상용으로 적립 |

**자체 비판:**

- 수익이 작다. 하루 100만 건 정산에 건당 0.001달러면 연 약 36.5만 달러다. 이 돈으로는 시퀀서 탈중앙화 예산을 대기 어렵다.
- GIL은 자금을 지키지 않는다. 자금은 ZK proof가 지킨다. GIL이 담보하는 것은 가동률과 순서 공정성뿐이라, 토큰이 꼭 필요한 이유가 약하다.
- USDC 수익 분배는 배당처럼 보인다. 일하는 시퀀서와 위임자에게만 주도록 설계했지만 증권성 논란을 다 피했다고 보장할 수 없다.
- 기여자와 투자자 몫 35%가 2\~4년차에 풀린다. 수수료 수익이 늦게 자라면 매도 압력이 수익보다 앞선다.

## 5. Governance

| 단계 | 누가 결정하나 | Upgrade key | 다음 단계 전환 조건 |
| --- | --- | --- | --- |
| 0. 검증(Base 위 정책 모듈 + 테스트넷) | 개발사 | 개발사 멀티시그 | 유료 판매자 50곳, 월 실거래 정산 100만 달러(설명용 가정) |
| 1. 메인넷 v0 | 재단 + Security Council(보안 위원회) | Council 멀티시그, 즉시 업그레이드 가능 | ZK proof 90일 무중단, 외부 감사 2회, L1 강제 포함 시험 통과 |
| 2. 시퀀서 분산 | GIL 스테이커(수수료·정책 파라미터), Council(긴급 대응) | 일반 업그레이드는 7일 이상 timelock. Council은 버그 대응만 | 독립 시퀀서 5곳 이상, 단일 주체 지분 33% 미만, 사용자 탈출 기간 7일 이상 |
| 3. 최소 신뢰 | 온체인 거버넌스 + 사용자 탈출권 | timelock 30일 이상. Council은 proof 불일치 때만 개입 | 종착 단계. 다중 prover를 도입한 뒤 Council 권한을 더 줄인다 |

## 6. Red-team: 극단 시나리오

가장 치명적인 시나리오는 Base가 배치 정산에 정책 모듈까지 기본으로 넣는 경우다. 그러면 판매자가 Gil에 올 이유가 사라진다.

| 시나리오 | 무슨 일이 생기나 | 대응 | 남는 위험 |
| --- | --- | --- | --- |
| Base가 정책 모듈까지 기본 제공 | 판매자·에이전트가 옮겨 올 이유가 없다 | 0단계에서 Base용 모듈을 먼저 공개한다. 수요가 증명될 때만 L2를 띄운다 | 끝내 수요가 없을 수 있다. 그때는 체인 없이 모듈 사업으로 남는 것이 정답이다 |
| 에이전트 키 탈취, prompt injection | 공격자가 에이전트 권한으로 결제를 남발한다 | 건당·일 한도, 허용 판매자 목록, 세션 만료, 운영사 긴급 정지 | 한도까지의 손실은 막지 못한다. 허용 판매자가 공모하면 한도가 바닥난다 |
| USDC 동결·디페그, gUSD 래퍼 해킹 | gas와 결제 화폐가 동시에 멈춘다 | 래퍼 발행 속도 제한, 두 번째 스테이블코인 gas 준비, 보험기금 | 발행사의 동결은 우회할 수 없다 |
| 시퀀서 장애·검열 | 결제가 늦어지고 에이전트가 타임아웃된다 | L1 강제 포함, 대기 시퀀서, v1 회전 집합 | 강제 포함은 L1 속도라서 소액 결제 UX가 사실상 멈춘다 |
| prover 장애, 증명 버그 | 출금 확정이 늦어지거나 잘못된 상태가 확정된다 | 두 번째 prover 병행, Council 긴급 정지 | Council 권한이 신뢰 가정으로 남는다 |
| 에이전트 무한 루프로 트래픽 100배 | blob 비용이 튀고 정상 사용자 수수료도 오른다 | 계정별 rate limit, 바우처 집계 의무화, 혼잡 할증 | 할증이 정상 사용자에게도 넘어간다 |
| GIL 수익 분배가 증권으로 판정 | 상장과 유통이 막히고 스테이커가 떠난다 | 분배 대상을 일하는 시퀀서로 한정, 관할별 법률 검토 | 판단이 관할마다 달라 설계만으로는 피할 수 없다 |

## 7. 법·규제 메모

**한국**

- 가상자산이용자보호법은 2024-07-19부터 시행 중이다. GIL이 국내 거래소에서 거래되면 불공정거래 규제와 예치금 보호가 적용된다.
- 디지털자산기본법 정부안의 정식 명칭은 「디지털자산업의 혁신과 이용자 보호에 관한 법률」 제정안이다. 금융위원회가 2026-11-24에 발표했다. 국내 ICO를 허용하되, 취득을 권유하기 전에 백서를 신고해야 한다. 신고가 수리·공시된 뒤 숙의기간(예: 7일)을 거친다. 허위 기재에는 손해배상·과징금·형사처벌이 따른다.
- 이 법안은 시행일이 정해지지 않았고 국회에 의원안 12건이 계류 중이다. 최종 내용은 바뀔 수 있다.
- 스테이블코인(디지털지급토큰)은 인가제다. 자기자본 50억 원 이상, 준비자산 100% 이상이 필요하고 이자 지급은 금지된다. 초기에는 은행이 과반 지분을 가진 컨소시엄만 발행할 수 있다. 외국 발행사는 국내 지점을 두고 등록해야 한다.
- 미확인 사항이 있다. gUSD 래퍼가 '발행'으로 해석될 수 있다. 전자금융거래법상 결제대행이나 특금법상 사업자 신고 대상인지도 이번에 확인하지 않았다.

**기타 관할**

- 미국: OCC의 GENIUS Act 최종 규칙은 2027-01-18 시행 예정이다. 발행사의 이자 지급은 금지된다. GIL 수익 분배의 증권성 여부는 확인하지 않았다.
- EU: MiCA 제8조에 따라 백서는 공개 20영업일 전에 감독기관에 통지해야 한다. 사전 승인은 필요 없다. gUSD가 전자화폐토큰(EMT)으로 분류될 위험은 확인하지 않았다.

법률 자문이 아니다.

## 8. 자체 피드백과 출처

- **가장 약한 가정:** 판매자가 "Gil의 모든 지불자에게는 상한이 있다"는 보증에 돈을 낼 만큼 가치를 둔다는 가정이다. 판매자는 선불 에스크로만으로도 떼일 위험을 막을 수 있다. 상한 보증의 주된 수혜자는 판매자가 아니라 운영사다.
- **체인 필요성에 대한 정직한 평가:** 5점 만점에 2점이다(필자 판단). Fireblocks조차 한도 강제를 지갑·정책 레이어의 문제로 본다. 즉 체인이 아니어도 된다는 뜻이다. L2는 0단계에서 수요가 증명된 뒤에 고를 선택지로 둔다.
- **수치의 한계:** x402 건수는 Coinbase·Chainalysis 수치를 옮긴 2차 보도다. AI Weekly는 Fortune 기사를 다시 요약한 것이다. Kite 지표는 테스트넷 수치이자 자체 보고다. Mantle 비용은 Succinct의 주장이다. Tokenomics 수치는 모두 설명용 가정이다.

### 출처

- [1.9 Billion Interactions Later, It Goes Live (Avalanche)](https://www.avalanche.com/about/blog/1-9-billion-interactions-later-it-goes-live)
- [Avalanche Q2 2026 Report (Nansen)](https://nansen.ai/post/avalanche-q2-2026-report)
- [Tempo Mainnet goes live with Machine Payments Protocol (The Block)](https://www.theblock.co/news/ecosystems/2026-03-18-tempo-mainnet-goes-live-with-machine-payments-protocol-for-agents-394131)
- [Circle launches Arc mainnet (The Block)](https://www.theblock.co/news/ecosystems/2026-09-16-circle-launches-arc-mainnet-with-blackrock-and-visa-among-validators-mints-10-billion-arc-tokens-415250)
- [Operational launch of x402 Foundation (Linux Foundation)](https://www.linuxfoundation.org/press/linux-foundation-announces-operational-launch-of-x402-foundation-to-standardize-internet-native-payments-for-ai-agents-and-applications)
- [Agentic payment activity surpasses 100M on Base (Cointelegraph)](https://cointelegraph.com/news/agentic-payment-activity-surpasses-100m-transactions-on-base)
- [Coinbase launches x402 batch settlement (Cointelegraph)](https://cointelegraph.com/news/coinbase-launches-x402-batch-settlement-ai-payments?rand=6792)
- [Chainalysis: Base x402 hit 138M in Q3 (AI Weekly)](https://aiweekly.co/alerts/chainalysis-base-x402-agentic-payments-hit-138m-in-q3-with-87-under-10-cents)
- [x402: 200 million transactions later, real volume still tiny (Glenbrook)](https://glenbrook.com/payments_news/the-x402-foundation-activated-a-27-year-old-internet-code-200-million-transactions-later-the-real-volume-is-still-tiny/)
- [Agentic payment protocols compared (Fireblocks)](https://www.fireblocks.com/blog/agentic-payment-protocols-compared)
- [Ethereum to launch ERC-8004 on mainnet (The Block)](https://www.theblock.co/news/ecosystems/2026-01-28-ethereum-ai-agentic-economy-mainnet-387345)
- [BPO2 final step in Fusaka (The Block)](https://www.theblock.co/news/business/2026-01-07-ethereum-rolls-out-final-planned-blob-parameters-only-fork-as-final-step-in-fusaka-upgrade-384709)
- [Glamsterdam scheduled for Hoodi (The Block)](https://theblock.co/news/ecosystems/2026-11-27-ethereum-devs-schedule-glamsterdam-upgrade-hoodi-447051)
- [Optimism partners with Succinct (Optimism)](https://optimism.io/blog/optimism-partners-with-succinct-as-preferred-provider-to-accelerate-zk-proving-on-the-superchain)
- [Mantle upgrades to OP Succinct (Succinct)](https://blog.succinct.xyz/mantle/)
- [Jello hardfork, OP Succinct Lite (Celo Forum)](https://forum.celo.org/t/jello-hardfork-successfully-activates-on-mainnet-introducing-op-succinct-lite/12754)
- [Custom Gas Token (Optimism Docs)](https://docs.optimism.io/op-stack/features/custom-gas-token)
- [Upgrade 18: Custom Gas Token v2 and Kona Proofs (Optimism Gov)](https://gov.optimism.io/t/upgrade-18-custom-gas-token-v2-and-kona-proofs/10576)
- [Custom base tokens (ZKsync Docs)](https://docs.zksync.io/zk-stack/running/custom-base-tokens)
- [ZKsync 2026 roadmap (The Block)](https://www.theblock.co/amp/post/385311/zksync-real-world-2026-roadmap)
- [Fees (Base Docs)](https://docs.base.org/chain/fees)
- [Base activates Flashblocks (The Block)](https://www.theblock.co/post/363109/coinbase-base-flashblocks)
- [Appchain custom gas token (Coinbase CDP Docs)](https://docs.cdp.coinbase.com/base-appchains/introduction/custom-gas-token)
- [Taiko activates preconfirmations (The Block)](https://www.theblock.co/post/366499/based-rollup-taiko-activates-preconfirmations-to-speed-up-its-layer-2-transactions)
- [Pectra activated (The Block)](https://www.theblock.co/news/ecosystems/2025-05-07-ethereum-pectra-upgrade-353407)
- [디지털자산업법 제정안 발표 (법률신문)](https://www.lawtimes.co.kr/news/articleView.html?idxno=230148)
- [디지털자산기본법 정부안 (지디넷코리아)](https://zdnet.co.kr/view?no=20261124131610)
- [가상자산이용자보호법 시행 (금융위원회)](https://www.fsc.go.kr/no040101?cnId=2330)
- [OCC final rule implementing GENIUS Act (The Block)](https://www.theblock.co/news/regulation/2026-10-21-aba-occ-genius-rewards-rule-421470)
- [MiCA Article 8 (ESMA)](https://www.esma.europa.eu/publications-and-data/interactive-single-rulebook/mica/article-8-notification-crypto-asset-white)
