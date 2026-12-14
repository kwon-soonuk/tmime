# 5. Madang · 토큰만 · 공공재 펀딩

**마당(Madang, 가칭)은 새 체인을 만들지 않고 Base 위에서, 이미 증명된 오픈소스·동네 프로젝트의 임팩트에 나중에 보상하는 회고적 공공재 펀딩 코인이다.** 전제는 단순하다. 기술 문제는 이미 풀려 있고, 어려운 일은 "무엇이 임팩트인가"를 판단하고 실제 돈을 모으는 것이다. 가장 큰 위험은 스폰서 자금이 마르는 것이다. 그러면 토큰과 규칙만 남는다.

## 1. 문제와 thesis

한국의 오픈소스 메인테이너와 동네 프로젝트는 일을 해도 보상받을 길이 거의 없다. 사전 지원금은 계획서를 잘 쓰는 팀에 유리하다. 유지보수처럼 눈에 띄지 않는 일은 빠지기 쉽다.

**Thesis:** 공공재 펀딩의 병목은 체인이 아니라 "누가, 무슨 근거로, 어떤 돈으로" 보상하느냐다. 그래서 기존 L2를 빌려 쓰고, 판단 규칙과 자금원 설계에 힘을 모은다.

L2는 이더리움(L1) 위에서 거래를 모아 처리하고 결과를 L1에 기록하는 확장 체인이다. 회고적 펀딩(retroactive funding)은 결과가 나온 뒤 임팩트를 보고 보상하는 방식이다. QF(quadratic funding, 이차 펀딩)는 기부자 수가 많은 프로젝트에 매칭 자금을 더 주는 방식이다.

| 시기 | 사례 | 결과 | 교훈 |
| --- | --- | --- | --- |
| 2026-11 | [Protocol Guild](https://protocol-guild.readthedocs.io/en/latest/01-membership.html) | 이더리움 핵심 개발자에게 √(기여 기간) 가중치로 분기마다 온체인 분배한다. 2026년 4분기 회원이 190명에서 172명으로 줄었고 자금 유치가 어렵다고 한다([2차 보도, AI 보조 기사](https://bitcoinworld.co.in/protocol-guild-membership-drop-funding-shortfall/)). | 규칙이 좋아도 들어오는 돈이 줄면 버티지 못한다 |
| 2026-10 | [FOSS for All 마이크로그랜트 2026](https://braindetox.kr/en/posts/foss_for_all_microgrants_2026_korea.html) | 국내 오픈소스 단체 13곳 중 5곳 선정. 곳당 한도 20만원, 모금은 약 105만원이다(제3자 블로그, 2차 자료). | 국내 오픈소스 기부 풀은 아직 매우 작다 |
| 2026-08 | [Optimism Year 4 예산 보고](https://gov.optimism.io/t/collective-year-4-budget-update-and-year-5-budget-outlook/10796) | Retro Funding 누적 81.4M OP로 배정량 859M의 9.5%다. Year 5 예측은 0 OP다. | 발행 재단의 전략이 바뀌면 토큰 기반 회고 펀딩은 멈춘다 |
| 2026-07 | [Sablier 유지보수 모드](https://thedefiant.io/news/defi/sablier-labs-enters-maintenance-mode-halts-development) | 2028년 6월까지 신규 개발을 멈췄다. UI는 기한 없는 스트림을 막지만 기존 컨트랙트는 계속 작동하고 GPL로 바뀌었다. | 지급 인프라 회사도 사라진다. 교체할 수 있게 설계해야 한다 |
| 2026-05 | [Drips Q1 2026](https://www.drips.network/blog/posts/q1-2026-roundup) | Stellar 재단과 Wave를 3회 마쳤고 UNICEF와 디지털 공공재 파일럿을 한다. | 의존성 펀딩은 여러 체인에 붙는 도구로 바뀌고 있다 |
| 2026-01 | [Optimism Season 9](https://www.optimism.io/blog/season-9-from-experiment-to-organization) | Retro Funding을 최소 12개월 멈췄다. 약 775M OP는 다른 곳에 다시 배정할지 검토 중이다. | 가장 큰 실험도 우선순위에서 밀린다 |
| 2026-01 | [Gitcoin DAO 2026 예산](https://gov.gitcoin.co/t/passed-gitcoin-dao-2026-budget-request/25075) | 약 $1.05M 예산이 통과됐고 GG25는 2분기 예정이었다(실제 진행 결과는 확인하지 못함). 외부 자금 비중 60\~70%가 목표이고, 1차 예산은 GTC 대신 스테이블코인으로 요청했다. | 자체 토큰보다 외부 자금과 스테이블코인으로 옮겨 간다 |
| 2025-12 | [Hypercerts 2025 회고](https://hypercerts.leaflet.pub/3mb6z2bku2c2z) | ATProto(Bluesky 프로토콜)로 옮겼다. 온체인은 기록 고정(앵커링)과 선택적 토큰화에만 쓴다. | 임팩트 기록은 토큰보다 데이터 문제다 |
| 2025-10\~11 | [Gitcoin GG24](https://gitcoin.co/case-studies/gg24-first-funding-round-of-gitcoin-3-0) | 6개 분야에 $1.8M 이상을 배분했다. 오픈소스 QF 라운드는 78개 프로젝트, 기부자 약 1,300명이었고 직접 기부 $36,657에 매칭이 $300,000이었다. | QF에서도 돈은 대부분 매칭풀이 낸다. 메커니즘을 섞어 써야 한다 |
| 2024-11 | [Optimism 회고 펀딩 2년의 교훈](https://gov.optimism.io/t/lessons-learned-from-two-years-of-retroactive-public-goods-funding/9239) | 큰 라운드는 인기투표가 됐고 RF5 결과는 평평했다. 작업을 쪼개 내는 게이밍도 나왔다. | 지표가 배분안을 내고 전문가가 조정하는 방식, 좁은 범위가 필요하다 |
| 2024-11 | [Retro Funding 2025 계획](https://www.optimism.io/blog/retro-funding-2025) | 2024년에 400여 빌더가 20M OP를 받았다. 보상을 예측할 수 없었고 라운드가 연 1회였다는 문제를 스스로 지적했다. | 정해진 일정과 고정된 범위가 신뢰를 만든다 |

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 격리된 처리량이 필요한가 | 아니오 | 라운드당 프로젝트 수백 개, 거래 수천 건 수준이다(가정). 큰 L2면 어디든 충분하다 |
| 수수료·MEV 수익을 직접 가져가야 하나 | 아니오 | MEV는 거래 순서를 조정해 얻는 추가 이익이다. 마당은 거래량이 작아 이 수익이 무의미하고, 돈은 스폰서에게서 온다 |
| 자체 gas token이 필요한가 | 아니오 | gas token은 거래 수수료를 내는 토큰이다. paymaster(가스를 대신 내주는 컨트랙트)를 쓰면 수령자는 가스를 몰라도 되고, 자체 gas token은 마찰만 늘린다 |
| Validator·consensus를 직접 정해야 하나 | 아니오 | 마당의 신뢰 문제는 블록 합의가 아니라 임팩트 판단이다. 이건 사회적 합의 문제다 |

네 질문이 모두 "아니오"인 건 실패가 아니라 설계의 결론이다. 자체 체인은 판단 문제와 자금 문제를 하나도 줄이지 못한다. 운영비와 보안 책임만 늘린다.

**자체 비판:** 이 thesis는 국내 기업과 개인이 돈을 낼 거라는 가정에 기댄다. 그런데 확인된 국내 사례는 규모가 매우 작고, 세계 최대 실험인 Optimism의 Retro Funding도 멈췄다. 또 "먼저 일하고 나중에 보상"하는 방식은 이미 생계가 해결된 사람에게 유리하다.

## 2. 사용자와 핵심 루프

| 참여자 | 원하는 것 | 주는 것 | 받는 것 |
| --- | --- | --- | --- |
| 오픈소스 메인테이너 | 유지보수 노동 인정, 예측 가능한 보상 | 코드, 임팩트 보고서, 저장소 소유 증명 | 스테이블코인 스트림, 공개 기록 |
| 동네 프로젝트 팀 | 이미 쓴 돈과 시간의 보전 | 활동 증거(사진, 참여자 수, 영수증) | 보상, 다음 활동을 위한 신용 |
| 기업 스폰서 | 자사가 쓰는 의존성의 건강, 공개 기여 기록 | 매칭풀 자금 | 투명한 배분 보고서, 임팩트 데이터 |
| 마당지기(심사단) | 공정한 절차, 작은 보수, 평판 | 시간과 판단 | 고정 보수, 비이전형 배지 |
| 검증 파트너(지역 단체, 개발자 커뮤니티) | 자기 공동체 지원 | 현장·저장소 확인 기록 | 소액 수수료 |
| 개인 기부자 | 돈이 어디로 갔는지 보는 것 | 소액 정기 기부 | 공개 기록, 법인 지정 후 영수증 |
| 운영 비영리 | 지속 가능한 운영 | 라운드 운영, 법무·세무 | 유입액의 5% 운영비(설명용 가정) |

1. **먼저 일한다.** 빌더가 일을 마치고 라운드 마감 전에 임팩트 주장을 올린다.
2. **측정한다.** 지표를 자동으로 모으고, 검증 파트너가 현장과 저장소를 확인해 어테스테이션을 남긴다.
3. **판단한다.** 지표가 기본 배분안을 만들고, 마당지기가 정해진 폭 안에서 조정한다.
4. **지급하고 돌아본다.** 6개월 스트림으로 지급한다. 스폰서에게 보고한 뒤 다음 라운드 범위를 고친다.

**메커니즘 결정:** 주 메커니즘은 QF가 아니라 회고 펀딩이다. GG24에서 보듯 QF의 신호는 군중이 주지만 돈은 매칭풀이 내고, 그 신호는 가짜 계정(sybil)에 약하다. QF는 v1에서 동네 트랙에만, 본인 확인된 주민 대상으로 작게 실험한다.

**용어:** 어테스테이션(attestation)은 누가 무엇을 확인했다는 온체인 서명 기록이다. 스트리밍 지급은 초 단위로 조금씩 흘려 보내는 지급이며, 중간에 멈출 수 있다. 마당지기는 Optimism의 badgeholder(심사 자격자)에 해당하는 심사단이다. 비이전형 배지는 남에게 넘길 수 없는 자격 증명이다. Sybil은 한 사람이 여러 계정으로 위장하는 공격이다.

## 3. 아키텍처

v0는 Base 위에서 토큰 없이 스테이블코인 회고 라운드를 돌리는 앱이다. 라운드별 불변 배분 컨트랙트, EAS 어테스테이션, Superfluid 스트림, Safe 멀티시그를 쓴다.

보안을 "상속"한다는 건 세 가지를 뜻한다. 거래 순서는 Base의 sequencer(거래 순서를 정하는 운영자)가 정하고, 최종 정산은 Ethereum L1이 보장한다. sequencer가 거래를 검열해도 L1을 거쳐 강제로 넣을 수 있지만 최대 12시간이 걸린다.

위험도 함께 상속한다. Base는 Security Council(8/11)과 Coinbase가 함께 서명하면 즉시 업그레이드할 수 있다. 사용자가 미리 빠져나갈 시간(exit window)은 없다.

| 결정 | v0 선택 | 대안 | 이유와 대가 |
| --- | --- | --- | --- |
| 호스트 체인 | Base | OP Mainnet, Arbitrum One | 수수료가 낮고 지갑·결제 도구에 접근하기 좋다고 판단했다(사용자 수치는 확인하지 못함, 가정). 같은 OP Stack이라 OP Mainnet으로 옮기기 쉽다. 대가: 세 체인 모두 ETHBEAT(2026년 L2BEAT에서 이름을 바꿈) 기준 Stage 1이지만, Arbitrum One만 일반 업그레이드에 약 10\~17일 exit window가 있다(페이지 안에서 수치가 서로 다름). L2에는 한 라운드분만 두므로 이 차이의 비용은 작다고 봤다 |
| 토큰 컨트랙트 | v0에는 없음. v1 조건 통과 시 고정 공급 ERC-20(이더리움 표준 토큰 규격)을 발행하고 mint 권한을 없앤다 | v0부터 발행 | 돈은 스테이블코인으로 충분하다. 대가: 커뮤니티의 소유감과 참여 유인이 약하다 |
| 투표·심사 컨트랙트 | 지표 점수에 제곱근 압축(Protocol Guild 방식 차용)을 하고, 마당지기가 ±30% 안에서 조정한다(가정). 투표는 마감까지 비공개였다가 이후 공개한다 | 순수 QF, 순수 지표 | Optimism의 교훈(인기투표, 평평한 결과)을 반영했다. 대가: 지표를 설계하는 사람이 사실상 권력을 갖는다 |
| 지급 컨트랙트 | 라운드별 업그레이드 불가 배분 컨트랙트와 Superfluid 6개월 스트림. 오픈소스 트랙은 수령액 10%를 상위 의존성에 나눈다(Drips 방식, 가정) | Sablier, 일시불 | 사기가 드러나면 남은 스트림을 멈출 수 있다. Sablier는 유지보수 모드다. 대가: Superfluid에 의존하게 되므로 Safe 월별 일괄 송금을 대체 경로로 둔다 |
| 임팩트 측정 | 오픈소스: 의존 프로젝트 수, 다운로드, 이슈 해결, 기여자 수. 동네: 참여 인원, 결과물, 영수증, 검증 파트너 확인. v1에 Hypercerts 연동 | 자기 보고만, 순수 심사 | 측정 가능한 데이터 위에서 사람이 판단한다. 대가: 지표는 조작될 수 있고, 측정하기 쉬운 일만 보상받는다 |
| 신원·sybil 저항 | 프로젝트는 GitHub 저장소 소유를 증명한다. 마당지기는 운영 비영리가 오프체인에서 본인 확인한 뒤 비이전형 배지(EAS 어테스테이션)를 준다. 개인정보는 온체인에 두지 않는다 | 토큰 보유량 기준, 완전 익명 | 대가: 운영 주체가 문지기가 된다 |
| 금고 보관 | 한 라운드분만 Base의 Safe 3/5 멀티시그(여러 명이 서명해야 움직이는 지갑)에 둔다. 나머지는 L1 Safe나 비영리 법인의 원화 계좌에 둔다 | 전액 L2 보관 | Base 업그레이드에는 exit window가 없다. 대가: 자금 이동 비용과 운영 부담 |
| 계정·UX | 스마트 계정(ERC-4337, 패스키 로그인)과 paymaster 가스 대납. 원화를 원하면 비영리가 원화로 대신 지급하고 온체인에는 기록만 남긴다 | 수령자가 지갑과 ETH를 직접 준비 | 대가: 원화 대리 지급은 다시 중앙화된 경로다. 국내 거래소가 Base USDC 입출금을 지원하는지는 확인하지 못했다 |

출처: [ETHBEAT Base](https://ethbeat.org/layer2s/projects/base), [ETHBEAT OP Mainnet](https://ethbeat.org/layer2s/projects/op-mainnet), [ETHBEAT Arbitrum One](https://ethbeat.org/layer2s/projects/arbitrum), [ETHBEAT Stages](https://ethbeat.org/stages), [L2BEAT→ETHBEAT 개명 보도](https://cryptobriefing.com/l2beat-rebrands-ethbeat-privacy-staking/), [Sablier(The Defiant)](https://thedefiant.io/news/defi/sablier-labs-enters-maintenance-mode-halts-development), [Superfluid SUP 공지](https://superfluid.org/post/sup-now-transferable)(누적 $1.4B, 100만 지갑은 자체 발표), [Protocol Guild 문서](https://protocol-guild.readthedocs.io/en/latest/01-membership.html). EAS와 Superfluid가 Base에 배포된 현재 상태는 원문으로 확인하지 못했다.

**자체 비판:** v0는 거의 전부 남의 인프라다. Base, Superfluid, EAS 중 하나가 정책을 바꾸면 따라갈 수밖에 없다. 원화 대리 지급을 넣는 순간 블록체인을 쓰는 이유는 "공개 기록" 하나로 줄어든다.

## 4. Tokenomics 초안

결론부터 말하면 v0는 토큰 없이 시작한다. 아래는 "발행한다면"의 초안이다. 모든 수치는 설명용 가정이다.

| 항목 | 내용 |
| --- | --- |
| 이름·티커 | 마당 / MDG (가칭) |
| 규격·위치 | ERC-20, Base |
| 총 공급 | 100,000,000개 고정, 추가 발행 없음 (설명용 가정) |
| 발행 시점(TGE, 토큰 최초 발행일) | v1 조건 통과 후. 첫 회고 라운드 지급과 동시에 발행 |
| 판매 | 없음. 프리세일, ICO, 투자자 배정 모두 0% |
| 하는 일 | 라운드 범위와 예산 비율에 대한 의견 신호, 기여 인정 기록 |
| 하지 않는 일 | 수익 배분, 스테이킹 이자, 가스 지불, 가격 방어 |
| 유동성 | 프로토콜이 거래 풀을 만들지 않는다 |

| 대상 | 비율 | Unlock |
| --- | --- | --- |
| 회고 라운드 보상 | 70% | 라운드마다 6개월 스트림. 연간 배분량은 해마다 줄어든다 |
| 운영 비영리 | 10% | TGE부터 4년 선형 |
| 커뮤니티 예비분 | 10% | 거버넌스 C단계 전에는 잠김. 이후 투표로만 연 최대 2% |
| 마당지기 심사 보상 | 5% | 라운드별 지급, 연 1M개 가정 |
| 창립 기여자(외부 심사로 소급 평가) | 5% | 1년 cliff(첫 해 해제 없음) 후 3년 선형 |
| 합계 | 100% |  |

유통량(백만 개, 설명용 가정, C단계는 3년차 도달 가정)

| 구분 | TGE | 1년 | 2년 | 3년 | 4년 | 5년 |
| --- | --- | --- | --- | --- | --- | --- |
| 회고 라운드 보상 | 5 | 15 | 24 | 32 | 39 | 45 |
| 운영 비영리 | 0 | 2.5 | 5 | 7.5 | 10 | 10 |
| 커뮤니티 예비분 | 0 | 0 | 0 | 2 | 4 | 6 |
| 마당지기 심사 보상 | 0 | 1 | 2 | 3 | 4 | 5 |
| 창립 기여자 | 0 | 0 | 1.7 | 3.3 | 5 | 5 |
| 합계 | 5 | 18.5 | 32.7 | 47.8 | 62 | 71 |

| 흐름 | 방향 | 메커니즘 |
| --- | --- | --- |
| 기업 스폰서 | 유입 | 라운드 시작 전 USDC나 원화로 매칭풀을 약정한다. 약정된 금액만큼만 라운드 규모를 정한다 |
| 생태계 기금(L2 재단, Gitcoin 분야 라운드 등) | 유입 | 공동 라운드를 신청한다. Optimism Retro Funding은 멈춰 있으므로 기대지 않는다 |
| 공공 지원(정부·지자체 오픈소스·마을 사업) | 유입(오프체인) | 원화로 집행되고 마당은 평가 데이터만 제공한다(개별 사업은 확인하지 못함) |
| 개인 기부 | 유입 | 소액 정기 기부. 1천만원 이상 모집하려면 기부금품법 등록이 필요하다 |
| 운영비 | 내부 | 유입액의 5% (설명용 가정) |
| 프로젝트 지급 | 유출 | 스테이블코인 6개월 스트림 또는 원화 대리 지급 |
| 의존성 재분배 | 유출 | 오픈소스 수령액의 10%를 상위 의존성에 나눈다 (가정) |
| 심사·검증 보수 | 유출 | 라운드당 고정 보수, 스테이블코인 |
| MDG 토큰 | 수입 아님 | 팔지 않으므로 발행해도 금고에 돈이 한 푼도 들어오지 않는다 |

| 기준 | 토큰 있음 (MDG) | 토큰 없음 (스테이블코인 그랜트만) |
| --- | --- | --- |
| 실제 자금 | 스폰서와 기부. 토큰 유무와 같다 | 스폰서와 기부. 토큰 유무와 같다 |
| 수령자가 받는 가치 | 스테이블코인과 가격이 변하는 MDG | 스테이블코인만 받아 예측할 수 있다 |
| 참여 유인 | 소유감, 미래 발언권 | 약하다. 평판과 보수로 대신한다 |
| 투기 위험 | 있다. 가격이 "임팩트 점수"처럼 읽힐 수 있다 | 없다 |
| 규제 부담 | 백서 신고 대상이 될 수 있고 세무가 복잡하다 | 기부금품법과 일반 세무 |
| 운영 복잡도 | 높다 | 낮다 |
| 실패했을 때 | 보유자 손실과 평판 훼손 | 라운드가 줄어드는 것으로 끝난다 |

**판정:** v0는 토큰 없이 간다. MDG는 세 조건을 모두 채울 때만 발행한다. (1) 외부 스폰서 자금으로 라운드를 2회 연속 마친다. (2) 디지털자산법 최종안에서 "판매 없는 보상 배포"가 어떤 지위인지 확인한다. (3) 스테이블코인으로 못 하는 기능이 실제로 필요하다는 걸 검증한다.

**자체 비판:**

- 공급의 70%를 회고 라운드에 줘도 토큰 가치가 0이면 보상도 0이다.
- 판매가 없어 "공정"하지만 유동성도 없다. 수령자는 팔 곳이 없거나, 남이 만든 풀에서 헐값에 판다.
- 창립 기여자 5%는 자기 배정으로 보일 수 있다. 외부 심사로 정해야 한다.
- 토큰을 옹호하는 가장 강한 논리는 임팩트 인증서를 사고팔아 선지급 자금을 만드는 것이다. 하지만 이건 단일 ERC-20으로는 안 되고, 증권성 위험이 더 크다.

## 5. Governance

| 단계 | 누가 결정하나 | Upgrade key | 다음 단계 전환 조건 |
| --- | --- | --- | --- |
| A. 파일럿 (0\~12개월) | 운영팀과 외부 인사 2명이 포함된 Safe 3/5. 라운드 규칙은 미리 공개한다 | 라운드 컨트랙트는 업그레이드 불가. 금고는 Safe 3/5 | 외부 자금 라운드 2회 완료, 공개 회고 2건, 분쟁 처리 기록 |
| B. 마당지기 협의회 (1\~2년) | 배지를 가진 심사단이 범위와 지표를 정한다. 스폰서는 자문만 하고 수령자를 고르지 못한다 | Safe 4/7, 과반이 외부인, 7일 timelock(실행 대기 시간) | 비영리 법인 설립, 기부금품 모집 등록, 심사단 50명 이상(가정) |
| C. 역할 분리 (2년 이후) | 심사단은 배분, 스폰서는 예산 규모, MDG 보유자(발행 시)는 범위 신호만, 수호 멀티시그는 거부권만 가진다 | 14일 timelock. 긴급 정지 권한만 수호 멀티시그에 | 해당 없음. 매년 다시 평가한다 |

## 6. Red-team: 극단 시나리오

가장 치명적인 시나리오는 해킹이 아니라 스폰서 자금이 조용히 마르는 것이다.

| 시나리오 | 무슨 일이 생기나 | 대응 | 남는 위험 |
| --- | --- | --- | --- |
| 스폰서 자금 고갈 | 라운드가 줄다가 멈춘다. Optimism 중단, Protocol Guild 자금난과 같은 길이다 | 약정된 돈만큼만 라운드를 연다. 12개월 운영비를 따로 두고, 공공 자금 파트너와 병행한다 | 조용히 잊히는 프로젝트가 된다 |
| 심사단 담합·표 매수 | 심사위원이 프로젝트와 뒷돈을 주고받거나 표를 판다 | 무작위 배정, 이해충돌 공개, 조정 폭 ±30% 제한, 사후 감사, 배지 박탈. 투표를 증명할 수 없게 하는 MACI 같은 비공개 투표를 검토한다 | 오프체인 담합은 잡기 어렵다 |
| 지표 조작·sybil | 가짜 다운로드, 가짜 스타, 가짜 동네 행사 | 의존 프로젝트의 실사용으로 가중하고, 이상치를 탐지하고, 검증 파트너가 현장을 확인한다 | 공격과 방어의 끝없는 경쟁 |
| Base 장애나 검열 | sequencer가 멈추거나 특정 주소를 막는다 | L1을 통한 강제 포함(최대 12시간). 같은 코드를 OP Mainnet이나 Arbitrum에 다시 배포한다 | exit window 없는 업그레이드에 대해서는 L2에 둔 한 라운드분이 노출된다 |
| 규제 충격 | 토큰 배포가 백서 신고 대상으로 판정되거나, 무등록 기부 모집으로 처벌받는다 | v0는 토큰 없이 가고, 모집 등록이나 등록 단체와 제휴한다. 법률 검토를 받는다 | 법안 최종 문안이 아직 정해지지 않았다 |
| 토큰 투기·덤핑(발행 시) | 수령자가 팔아 가격이 무너지고, 가격이 프로젝트 평가처럼 읽힌다 | 스테이블코인을 우선하고 토큰은 보조로만 쓴다. 6개월 스트림으로 지급한다 | 평판 훼손 |
| 인기 편향 | 유명 프로젝트가 계속 이기고, 온라인 존재감이 약한 동네 프로젝트는 밀린다 | 트랙별 예산을 따로 두고, 지표로 기본 배분을 깔아 둔다 | 측정 편향은 남는다 |

## 7. 법·규제 메모

**한국**

- **디지털자산법(흔히 디지털자산기본법) 정부안:** 금융위원회가 2026-11-24에 공개했다. 국내 ICO를 허용하되, 발행인은 취득을 권유하기 전에 백서를 금융위에 신고·공시해야 한다. 백서에는 자금 사용처, 발행량, 위험요인을 담는다.
- 공시 후 숙의기간(예: 7일)을 거쳐야 권유할 수 있다. 거래소 상장에는 거래지원보고서가 필요하고, 허위 공시에는 손해배상과 형사처벌이 따른다. 국회를 통과하지 않았고 최종 문안도 정해지지 않았다.
- 마당에 미치는 영향: 판매 없이 보상으로만 배포하는 게 "취득 권유"에 해당하는지는 확인하지 못했다.
- **스테이블코인:** 정부안은 이를 "디지털지급토큰"으로 부른다. 인가, 100% 준비자산, 이자 금지를 둔다. 해외 USDC를 국내 지급에 쓰는 것이 어떤 지위인지는 확인하지 못했다.
- **가상자산이용자보호법:** 2024-07-19부터 시행 중이다. 예치금의 은행 보관, 자산 분리, 불공정거래 처벌이 핵심이다. 마당이 남의 자산을 보관하거나 교환해 주면 사업자에 해당할 수 있다(특금법 신고 포함, 확인하지 못함).
- **세금:** 정부는 2026-11-05에 가상자산 소득과세를 2027-01-01에서 2029-01-01로 미루는 안을 냈다. 국회가 소득세법을 고쳐야 확정된다.
- 이 유예는 양도·대여 소득에 관한 것이다. 토큰이나 스테이블코인으로 받은 그랜트가 사업소득, 기타소득, 증여 중 무엇인지는 확인하지 못했다. 세무 자문이 필요하다.
- **기부금품법:** 1천만원 이상을 모집하려면 미리 등록해야 한다. 10억원 초과는 행정안전부, 나머지는 시·도에 등록한다. 무등록 모집은 3년 이하 징역 또는 3천만원 이하 벌금이다.
- 암호자산 기부가 "기부금품"에 포함되는지는 확인하지 못했지만, 포함된다고 보고 설계한다. 대가가 있는 기업 후원 계약은 기부와 구분해야 한다.

**다른 관할(간략, 원문은 확인하지 못함)**

- 미국: 판매 없이 일의 대가로 배포해도 증권인지는 사실관계에 따라 판단된다.
- EU: MiCA는 공개 판매에 백서 의무를 둔다. 무상 배포 예외의 범위는 확인이 필요하다.
- 수령자가 여러 나라에 있으면 나라마다 세금이 따로 적용된다.

이 메모는 법률 자문이 아니다.

## 8. 자체 피드백과 출처

- **가장 약한 가정:** 국내 기업이 오픈소스와 동네 공공재에 반복해서 돈을 낼 것이라는 가정이다. 아직 근거가 없다. 첫 라운드 전에 스폰서 약정서를 받아 검증해야 한다.
- **체인 필요성에 대한 정직한 평가:** 자체 체인은 필요 없다. 기존 L2조차 꼭 필요하진 않다. 공개 기록, 자동 지급, 스트림 중단이 장점이지만, v0의 상당 부분은 공개 스프레드시트와 은행 계좌로도 된다.
- **토큰 필요성에 대한 정직한 평가:** 거래 가능한 토큰은 공공재 펀딩을 개선하지 않는다. 팔면 ICO 규제가 붙고, 팔지 않으면 돈이 들어오지 않는다. 투기와 규제 위험만 더할 가능성이 크다.
- **수치의 한계:** 공급량, 배분 비율, ±30% 조정 폭, 5% 운영비, 10% 의존성 분배는 모두 설명용 가정이다. Protocol Guild 보도와 FOSS for All 블로그는 2차 자료다.
- **조사의 한계:** 조사 도중 웹 조회 한도에 걸렸다. 그래서 EAS·Superfluid의 Base 배포 상태, 국내 거래소의 Base USDC 지원, GG25 결과, 미국·EU 규정은 원문을 확인하지 못했다.

### 출처

- [Season 9: from experiment to organization (Optimism)](https://www.optimism.io/blog/season-9-from-experiment-to-organization)
- [Collective Year 4 Budget Update and Year 5 Budget Outlook (Optimism Forum)](https://gov.optimism.io/t/collective-year-4-budget-update-and-year-5-budget-outlook/10796)
- [Retro Funding 2025 (Optimism)](https://www.optimism.io/blog/retro-funding-2025)
- [Lessons learned from two years of Retroactive Public Goods Funding (Optimism Forum)](https://gov.optimism.io/t/lessons-learned-from-two-years-of-retroactive-public-goods-funding/9239)
- [\[PASSED\] Gitcoin DAO 2026 Budget Request](https://gov.gitcoin.co/t/passed-gitcoin-dao-2026-budget-request/25075)
- [GG24: First funding round of Gitcoin 3.0](https://gitcoin.co/case-studies/gg24-first-funding-round-of-gitcoin-3-0)
- [Protocol Guild Documentation: Membership](https://protocol-guild.readthedocs.io/en/latest/01-membership.html)
- [Protocol Guild membership drop and funding shortfall (BitcoinWorld, 2차 보도)](https://bitcoinworld.co.in/protocol-guild-membership-drop-funding-shortfall/)
- [December 2025, Hypercerts Foundation](https://hypercerts.leaflet.pub/3mb6z2bku2c2z)
- [Drips Q1 2026 Roundup](https://www.drips.network/blog/posts/q1-2026-roundup)
- [Sablier Labs enters maintenance mode (The Defiant)](https://thedefiant.io/news/defi/sablier-labs-enters-maintenance-mode-halts-development)
- [SUP is Now Transferable (Superfluid)](https://superfluid.org/post/sup-now-transferable)
- [ETHBEAT Stages](https://ethbeat.org/stages)
- [ETHBEAT: Base](https://ethbeat.org/layer2s/projects/base)
- [ETHBEAT: OP Mainnet](https://ethbeat.org/layer2s/projects/op-mainnet)
- [ETHBEAT: Arbitrum One](https://ethbeat.org/layer2s/projects/arbitrum)
- [L2BEAT rebrands as ETHBEAT (Crypto Briefing)](https://cryptobriefing.com/l2beat-rebrands-ethbeat-privacy-staking/)
- [FOSS for All (Open Collective)](https://opencollective.com/fossforall)
- [FOSS for All Microgrants 2026 (braindetox, 2차 자료)](https://braindetox.kr/en/posts/foss_for_all_microgrants_2026_korea.html)
- [디자법 해부①: 국내서도 코인 발행 길 열린다 (블록미디어)](https://www.blockmedia.co.kr/archives/1169826)
- [ICO 허용·스테이블코인 발행 문 열린다: 디지털자산법 정부안 공개 (ZDNet Korea)](https://zdnet.co.kr/view/?no=20261124131610)
- [내일(7.19일)부터 가상자산이용자보호법이 시행됩니다 (금융위원회)](https://www.fsc.go.kr/po010105/82682)
- [가상자산 과세 2029년으로 2년 추가 유예 (법률신문)](https://www.lawtimes.co.kr/news/articleViewAmp.html?idxno=229260)
- [기부금품 모집 등록 (찾기쉬운 생활법령정보)](https://www.easylaw.go.kr/CSA/template/hwp/csm/703/3-1-1-12/parsed/content.view.html)
