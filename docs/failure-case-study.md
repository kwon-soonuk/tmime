# 크립토 실패 사례 연구: 설계 교훈과 안전 체크리스트

작성일: 2026-12-14

**사고 38건이 가리키는 결론은 하나예요. 안전은 서명자가 몇 명인지가 아니라, 시스템을 무너뜨리는 데 서로 독립적인 실패가 몇 개 필요한지로 정해져요.** 이 문서는 2016\~2026년의 붕괴·해킹 사례에서 설계 교훈을 뽑아, 팬덤 앱체인 Encore(가칭)에 대입한 36개 항목 체크리스트로 정리했어요.

- **돈이 새는 곳이 코드에서 사람으로 옮겨 갔어요.** 2022년 대형 사고는 브릿지 코드와 경제 설계에서, 2025\~2026년 대형 사고는 키와 서명 절차에서 났어요. 2026년에 털린 약 90억 달러 중 63.6억 달러가 Binance 핫월렛 한 건이에요.
- **가장 큰 손실은 해킹이 아니라 설계에서 나왔어요.** Terra는 도난 없이 투자자 손실 400억 달러 이상을 냈어요. 자기 토큰을 스스로의 담보로 센 구조가 원인이었어요.
- **Encore 리트페이퍼 v0는 7곳에서 이 교훈과 충돌해요.** 가장 급한 3곳은 Stage 0의 "즉시 업그레이드", FAN을 담보로 한 운영자 staking, 상한 없는 CHEER 발행이에요.
- **v0에서 가장 약한 고리는 DAC가 아니라 upgrade key예요.** DAC는 뚫려도 단독으로는 체인을 멈출 뿐이지만, upgrade key는 브릿지 금고와 컨트랙트를 통째로 바꿀 수 있어요.
- **가장 싼 안전장치는 만들지 않는 거예요.** 체크리스트 36개 중 FAN을 빼면 3개, 자체 L3를 빼면 3개가 통째로 사라져요.
- **이 문서가 막지 못하는 실패도 있어요.** 토큰의 53.2%는 해킹 없이 거래가 끊겨 사라졌어요. 체크리스트는 치명적 사고를 막을 뿐 수요 부족은 막지 못해요.

지금 바로 쓸 것은 체크리스트의 "먼저 고칠 7곳" 표와 1단계 16개 항목이에요. 둘 다 코드 없이 기획 단계에서 결정할 수 있어요.

## 읽기 전에: 핵심 개념 13개

아래 사고들은 거의 모두 이 13개 개념 중 하나가 "설계자가 믿은 것보다 약했던" 지점에서 터졌어요. 사례를 읽다가 막히면 이 표로 돌아오면 돼요.

| 개념 (English) | 쉬운 설명 | 대표 사고 |
| --- | --- | --- |
| Bridge (브릿지) | 체인 A에 자산을 잠그고 체인 B에 "영수증 토큰"을 찍어주는 시스템. 잠긴 금고가 한곳에 쌓이므로 해커의 1순위 표적 | Ronin, Wormhole, Nomad |
| Multisig / Validator set (다중서명 / 검증자 집합) | "N명 중 M명이 서명해야 실행" 규칙. M이 작거나 키가 한 조직에 몰리면 이름만 분산이고 실제로는 1인 통제 | Ronin (9명 중 5명), Drift (5명 중 2명) |
| Private key, hot / cold wallet (개인키, 핫·콜드 월렛) | 개인키 = 자산 소유권 그 자체. 인터넷에 붙은 hot wallet은 빠르지만 털리기 쉽고, 오프라인 cold wallet은 느리지만 안전 | Upbit, Bybit |
| Blind signing (블라인드 서명) | 서명할 내용을 사람이 해석하지 못한 채 승인하는 것. 서명 화면(UI)이 조작되면 그대로 속음 | Bybit, WazirX |
| Oracle (오라클) | 체인 밖 가격을 체인 안으로 가져오는 데이터 공급자. 거래량이 얇은 시장의 가격을 쓰면 적은 돈으로 조작 가능 | Mango Markets |
| Algorithmic stablecoin (알고리즘 스테이블코인) | 현금·국채 담보 대신 "자매 토큰 발행·소각 차익거래"로 1달러를 유지하려는 코인 | Terra UST |
| Reflexivity / Death spiral (재귀성 / 죽음의 소용돌이) | 가격이 떨어지면 담보 가치가 줄고, 강제 매도가 나오고, 가격이 더 떨어지는 식으로 결과가 원인을 다시 키우는 고리 | Terra, FTX의 FTT |
| Flash loan (플래시 론) | 한 트랜잭션 안에서 빌리고 갚는 무담보 대출. 몇 초 동안 수억 달러를 쥐고 가격이나 투표를 조작할 수 있음 | Beanstalk |
| Upgradeable proxy (업그레이드 가능한 컨트랙트) | 주소는 그대로 두고 뒤의 로직만 갈아끼우는 패턴. 업그레이드 권한 = 금고 전체의 통제권 | Nomad, Bybit |
| Reentrancy (재진입) | 외부 호출 도중 상대가 내 함수로 다시 들어와, 잔액을 갱신하기 전에 돈을 또 빼가는 버그 | The DAO, Curve |
| Overflow / Rounding (오버플로 / 반올림 오류) | 숫자가 표현 범위를 넘거나 반올림 방향이 틀려 "공짜 돈"이 생기는 수학 버그 | Cetus, Balancer |
| Governance attack (거버넌스 공격) | 투표권 토큰을 사거나 빌려서 "금고를 나에게 보내라" 같은 안건을 통과시키는 공격 | Beanstalk, Mango |
| Proof of Reserves (준비금 증명) | 거래소·발행사가 장부상 부채만큼 실제 자산을 갖고 있음을 검증 가능하게 공개하는 것 | FTX (부재) |

Encore에 특히 중요한 것은 Bridge, Multisig, Upgradeable proxy, Oracle이에요. L3 앱체인은 구조상 브릿지와 업그레이드 키를 반드시 갖게 되고, FAN을 gas 토큰으로 쓰면 FAN 가격을 ETH로 환산해 줄 가격 정보(oracle)도 필요해지기 때문이에요.

## 실패 유형 지도: 6가지 계열

이 문서의 사고 38건은 6개 계열로 나뉘어요. 도난 금액은 키·서명·인프라 계열이 가장 크고, 투자자 손실 전체로 넓히면 경제·토큰 설계 계열(Terra 한 건이 400억 달러 이상)이 더 커요.

| 계열 | 무엇이 깨지나 | 대표 사고 | 핵심 방어 | 이 문서의 사고 수 |
| --- | --- | --- | --- | --- |
| 키·서명·인프라 | 개인키, 서명 화면, 서명 서버, 클라우드가 뚫려 "정상 서명"으로 돈이 나가요 | Ronin, Bybit, Binance, Upbit, Humanity | 실효 분산, clear signing, 서명 정책, 지갑 상한 | 14 |
| 브릿지·메시지 검증 | 다른 체인에서 온 메시지나 증명을 잘못 믿어 담보 없는 토큰이 발행돼요 | Wormhole, Nomad, Kelp DAO, Liquid | 검증된 canonical 브릿지, 독립 검증자 여럿, "발행량 ≤ 잠금량" 강제 | 7 |
| 코드·수학 버그 | 재진입, overflow, 반올림, 검증 누락 같은 구현 결함이에요 | The DAO, Euler, Cetus, Balancer, Truebit | 불변식 문서화, 상시 퍼징, 넓은 감사 범위, 레거시 정리 | 6 |
| 오라클·시장 조작 | 얇은 시장의 가격을 그대로 믿어 부풀린 담보로 돈이 나가요 | Mango, YieldBlox, 10·10 폭락 | 여러 소스의 시간가중평균, 유동성 하한, 가격 의존 최소화 | 3 |
| 경제·토큰 설계 | 자기 참조 담보, 보조금 수익률, 물량 집중처럼 설계 자체가 불안정해요 | Terra, FTX/FTT, Stream, LIBRA | 외부 담보, 출처가 분명한 보상, 분배 공개 | 4 |
| 거버넌스·운영 | 권한 변경 절차, 장부 통제, 한 사람 의존 같은 운영 절차의 결함이에요 | Beanstalk, Drift, Multichain, Bithumb | Timelock, 정지 전용 긴급권, 2인 승인, 자동 대사 | 4 |

한 사고가 여러 계열에 걸치는 경우가 많아서 분류는 "피해 규모를 결정한 설계 결함" 기준이에요. 예를 들어 Drift는 사회공학(키·서명)으로 시작했지만, 피해를 키운 건 timelock 없는 권한 구조여서 거버넌스·운영에 넣었어요.

### Encore에 대입하면

> 그림 생략 (Markdown 판): Encore v0에서 가장 약한 고리는 DAC가 아니라 upgrade key예요 (Encore 공격면 지도 · 리트페이퍼 v0 기준, 구성 요소 6개)
Upgrade key 하나가 브릿지 금고, DAC 구성, 컨트랙트를 모두 교체할 수 있고, v0에서는 대기 시간 없이 실행돼요. DAC와 sequencer는 뚫려도 단독으로는 체인을 멈추거나 거래를 늦출 뿐이어서, 보안 예산은 윗줄의 키 세 묶음에 먼저 써야 해요.

## 2022년 대형 사고 6건

2022년의 6건은 브릿지 검증 2건(Wormhole, Nomad), 키 1건(Ronin), 경제 설계 2건(Terra, FTX), 오라클 1건(Mango)으로 갈려요. 공통점은 하나예요: 설계자가 안전하다고 가정한 지점 하나가 무너지자 그 뒤에 쌓인 전부가 같이 무너졌어요.

### 1. Terra/Luna: 스스로를 담보로 삼은 스테이블코인 (2022년 5월, 투자자 손실 400억 달러 이상)

- **무엇이 깨졌나:** UST는 "1 UST를 언제든 1달러어치 LUNA로 교환"하는 규칙으로 1달러를 유지했어요. 2022년 5월 페그가 깨지자 UST를 LUNA로 바꾸는 매도가 폭주했고, LUNA가 끝없이 발행되며 두 토큰이 함께 0에 가까워졌어요. UST와 LUNA의 합산 시가총액은 2022년 봄 500억 달러를 넘었어요 ([DOJ](https://www.justice.gov/usao-sdny/pr/do-kwon-pleads-guilty-fraud)).
- **근본 원인:** 담보가 외부 자산이 아니라 같은 생태계의 LUNA에 대한 신뢰였어요. 수요의 큰 축은 Anchor Protocol의 약 20% 예치 이자였는데, 이는 사업 수익이 아니라 보조금이었어요. 미 법무부에 따르면 2021년 5월 첫 디페그는 알고리즘이 아니라 한 고빈도 트레이딩 회사의 비밀 매수가 되살렸고, 이를 숨긴 것이 사기 혐의의 핵심이 됐어요.
- **설계 교훈:** 담보와 담보 대상이 서로를 떠받치면 하락기에 함께 무너져요(reflexivity). "이 이자는 어디서 나오는 돈인가"를 한 문장으로 설명하지 못하면 그 보상 설계는 시한폭탄이에요. 도권은 2025년 12월 11일 미국 법원에서 징역 15년을 선고받았어요 ([Decrypt](https://decrypt.co/352066)).
- **Encore 적용:** FAN 가격을 받치는 자체 스테이블코인이나 고정 APY 스테이킹은 만들지 않아요. 결제는 외부 담보 스테이블코인으로 하고, CHEER는 가격이 없는 포인트로 둬요.

### 2. Ronin Bridge: 9개 중 5개 키 (2022년 3월, 173,600 ETH + 2,550만 USDC)

- **무엇이 깨졌나:** Axie Infinity의 Ronin 브릿지는 검증자 9명 중 5명의 서명으로 출금을 승인했어요. 공격자가 5개 키를 모두 손에 넣고 두 번의 출금으로 금고를 비웠어요 ([Ronin 사후 분석](https://roninchain.com/blog/posts/back-to-building-ronin-security-breach-6513cc78a5edc1001b03c364)).
- **근본 원인:** 9개 중 4개를 Sky Mavis 한 회사가 운영했어요. 2021년 11월 Axie DAO 검증자가 Sky Mavis 대신 서명해 주도록 열어둔 allowlist를 12월에 끝내고도 회수하지 않아서 다섯 번째 키도 같은 경로로 뚫렸어요. 직원 한 명이 spear-phishing에 당한 게 시작이었고, 대규모 유출을 감지하는 장치가 없어서 6일 뒤에야 발견했어요.
- **설계 교훈:** "9개 중 5개"는 숫자일 뿐이고, 실제 보안 수준은 서로 독립된 운영 주체의 수예요. 임시 권한은 만료일을 박아서만 줘요. 큰 출금에는 속도 제한(rate limit)과 실시간 알람이 있어야 해요.
- **Encore 적용:** L3 브릿지·업그레이드 키를 운영사와 IP 파트너처럼 이해관계가 겹치는 주체끼리만 나눠 갖지 않아요.

### 3. FTX/FTT: 자기가 찍은 토큰을 자산으로 센 거래소 (2022년 11월)

- **무엇이 깨졌나:** 2022년 11월 2일 CoinDesk가 SBF의 트레이딩사 Alameda의 자산 상당액이 FTX 발행 토큰 FTT라고 보도했어요("unlocked FTT" 36.6억 달러, "FTT collateral" 21.6억 달러). Binance가 보유 FTT 매도를 발표하자 72시간 동안 약 60억 달러가 인출됐고 FTX는 출금을 멈춘 뒤 파산했어요 ([Fortune](https://fortune.com/crypto/2022/11/18/how-ftx-own-token-ftt-was-the-final-nail-in-its-coffin)).
- **근본 원인:** 자기 발행 토큰을 담보로 돈을 빌렸기 때문에 가격이 떨어지는 순간 자산과 신용이 동시에 증발했어요. 그 구멍을 고객 예치금으로 메웠고, 이를 막을 자산 분리(segregation)·준비금 증명·독립 감사가 없었어요.
- **설계 교훈:** 자기 토큰은 담보로 인정하지 않거나 크게 할인(haircut)해요. 고객 자산과 운영 자산은 검증 가능한 방식으로 분리해요. 한 사람이 장부와 금고를 동시에 쥐는 구조가 가장 큰 단일 실패 지점(single point of failure)이에요.
- **Encore 적용:** 재단이 보유한 FAN을 대출 담보로 쓰거나 재무 "자산"으로 부풀려 보고하지 않아요. 티켓 결제처럼 팬이 맡긴 돈은 운영 자금과 분리된 에스크로 컨트랙트에 둬요.

### 4. Wormhole: 서명 검증 함수의 계정 확인 한 줄 (2022년 2월, 약 3.26억 달러)

- **무엇이 깨졌나:** Solana↔Ethereum 브릿지의 Solana 쪽에서 공격자가 가디언(guardian) 서명 검증을 우회해 담보 없는 wETH 120,000개를 발행했어요 ([Halborn](https://www.halborn.com/blog/post/explained-the-wormhole-hack-february-2022)).
- **근본 원인:** 서명 검증 전에 Secp256k1 호출 여부를 확인할 때 deprecated 함수 `load_instruction_at`을 썼고, 넘겨받은 계정이 진짜 Instructions sysvar인지 주소를 확인하지 않았어요. 공격자가 미리 만든 가짜 계정을 넣자 검증 통과로 처리됐어요.
- **설계 교훈:** 입력으로 받은 계정·주소는 전부 "진짜 그 주체인가"를 검증해요(account validation). deprecated API는 그 자체로 보안 부채예요. 사용자가 손실을 면한 건 설계 덕이 아니라 Jump Crypto가 120,000 ETH를 채워 넣었기 때문이었어요 ([The Block](https://www.theblock.co/post/132909/wormhole-replenishes-its-blockchain-bridge-after-325-million-exploit)). 이런 구제는 다음에 없을 수 있어요.
- **Encore 적용:** L3↔L2 메시지 검증은 직접 짜지 않고, Arbitrum chain의 기본(canonical) 브릿지를 수정 없이 써요.

### 5. Nomad: 업그레이드가 만든 "복사-붙여넣기" 해킹 (2022년 8월, 약 1.9억 달러)

- **무엇이 깨졌나:** 첫 공격 트랜잭션이 알려지자 수신 주소만 바꿔 복사하는 사람들이 몰렸어요. 1,000달러 이상 가져간 주소만 532개였고, 약 3,600만 달러만 반환됐어요 ([Mandiant/Google Cloud](https://cloud.google.com/blog/topics/threat-intelligence/dissecting-nomad-bridge-hack)).
- **근본 원인:** 2022년 6월 21일 업그레이드에서 Replica 컨트랙트가 초기화되며 `confirmAt[0x00] = 1`이 설정됐어요. 증명되지 않은 메시지의 root 기본값이 0x00이라서 모든 위조 메시지가 "확인된 메시지"로 통과했어요. 이 변경은 감사 진행 중에 들어갔고, 감시자(Watcher)는 서명 위조만 봤기 때문에 이 버그는 잡지 못했어요 ([Nomad 원인 분석](https://medium.com/nomad-xyz-blog/nomad-bridge-hack-root-cause-analysis-875ad2e5aacd)).
- **설계 교훈:** 업그레이드·초기화는 새 배포만큼 위험해요. "0이나 빈 값"이 유효한 값으로 해석되지 않게 해요. 모니터링은 알려진 공격 패턴이 아니라 결과의 이상(금고 잔고 급감)을 봐야 해요.
- **Encore 적용:** 업그레이드에는 timelock을 걸고, 업그레이드 직후 불변식(invariant) 테스트를 자동으로 다시 돌리고, 금고 잔고가 급감하면 자동으로 멈추는 circuit breaker를 둬요.

### 6. Mango Markets: 얇은 시장 가격을 믿은 오라클 (2022년 10월, 약 1.1억\~1.17억 달러)

- **무엇이 깨졌나:** 공격자는 약 500만 USDC로 MNGO 무기한 선물 포지션을 잡고 MNGO 가격을 0.03달러에서 0.91달러로 끌어올렸어요. 부풀린 평가액(약 4.23억 달러)을 담보로 BTC·SOL 등 약 1.16억 달러를 빌려 나가 플랫폼 유동성을 바닥냈어요. 이후 DAO 투표에서 "약 6,700만 달러 반환, 4,700만 달러는 bug bounty로 보유" 안이 통과됐어요 ([Cointelegraph](https://cointelegraph.com/news/how-low-liquidity-led-to-mango-markets-losing-over-116-million)).
- **근본 원인:** 거래량이 적은 자기 토큰을 담보로 인정했고, 오라클이 그 얇은 시장 가격을 그대로 믿었어요. 담보 가치 상한이나 포지션 한도도 없었어요.
- **설계 교훈:** 2025년 5월 판사는 공격자 Avraham Eisenberg의 사기 유죄를 뒤집었는데, 이유 중 하나가 "플랫폼에 차입을 막는 규칙이 없었다"는 점이었어요 ([The Block](https://www.theblock.co/post/355666/u-s-judge-overturns-fraud-convictions-of-mango-markets-exploiter-eisenberg-determining-improper-venue)). 즉 시스템이 허용하면 법이 막아준다는 보장이 없어요. 담보 가치는 시장 깊이(liquidity)로 상한을 두고, 오라클은 여러 거래소의 시간가중평균(TWAP)을 써요.
- **Encore 적용:** 최소한 초기에는 FAN을 어떤 대출 시장에도 담보로 올리지 않아요.

## 2025\~2026년 사고와 공격 트렌드

2026년은 기록상 최악의 해예요. TRM Labs 집계로 12월 7일까지 약 90억 달러가 털려 2025년보다 210% 늘었고, 그중 약 70%가 10월 29일 Binance 한 건이었어요 ([TRM 2026 연간 보고](https://www.trmlabs.com/resources/blog/a-record-year-for-crypto-hacks-with-nearly-usd-9-billion-stolen)).

- **돈은 키와 서명에서 빠져나가요.** 2026년 상반기 기준 인프라 침해(키·서명·클라우드)는 사고 건수의 약 15%였지만 손실의 약 76%를 차지했어요 ([DEXTools, TRM 인용](https://news.dextools.io/article/crypto-hacks-2026-tracker-biggest-exploits-onchain-data)). 1억 달러 이상 대형 사고가 연간 손실의 87%예요.
- **코드 버그는 작고 많아졌어요.** 검증 누락(improper validation) 공격은 540%, 로직 결함 공격은 486% 늘었고, 사고당 중간 손실은 64만 달러에서 12.5만 달러로 줄었어요. TRM은 공격자가 AI 도구로 취약점 탐색을 자동화하고 있다고 봐요.
- **최대 공격자는 국가예요.** 북한 연계 그룹이 차지한 비중이 2025년 63%에서 2026년 83%로 올랐어요. Bybit, Kelp, Drift, Binance가 모두 북한 소행으로 지목됐어요.

| 날짜 | 사고 | 피해 | 무엇이 깨졌나 | 실패 계열 |
| --- | --- | --- | --- | --- |
| 2026-11-21 | [Chainflip](https://santala.io/research/crypto-hacks-november-2026.html) | $12.6M | 외부 메시징 라이브러리(libzmq)의 메모리 버그로 검증자 키 조각(key share)이 새어 나가 금고 출금에 서명됨 | 키·서명·인프라 |
| 2026-10-29 | [Binance](https://www.trmlabs.com/resources/blog/north-korea-steals-usd-6-36-billion-from-binance-in-the-largest-hack-in-history) | $6.36B | Ethereum 핫월렛이 공격자 컨트랙트로의 EIP-7702 위임 승인 50개에 서명했고, 다른 9개 체인의 핫월렛에서도 서명된 출금이 나감. Binance는 근본 원인을 공개하지 않았고, 서명 시스템 장악은 TRM의 추정 | 키·서명·인프라 |
| 2026-09-24 | [Bitget](https://shattered.io/september-2026-crypto-hacks-766-million-worst-month/) | $387.5M | 서드파티 보안 인프라가 뚫려 출금 명령이 위조됨 (콜드월렛은 무사) | 키·서명·인프라 |
| 2026-09-06 | [Liquid Network](https://www.trmlabs.com/resources/blog/2026s-biggest-hack-to-date-attackers-drained-usd-319-million-in-bitcoin-from-liquid-network-then-returned-85-of-funds) | $319M (약 85% 반환) | 검증 소프트웨어 Elements의 range proof 캐시 버그로 담보 없는 L-BTC 4,000개가 발행됐고, 연합(federation)이 이를 진짜 BTC로 지급 | 브릿지·메시지 검증 |
| 2026-06-09 | [Humanity Protocol](https://www.halborn.com/blog/post/explained-the-humanity-protocol-hack-june-2026) | $32M\~36M | 멀티시그 키 7개가 개발자 노트북 한 대에 백업돼 있었고, 악성코드 한 번에 두 체인의 브릿지가 넘어감 | 키·서명·인프라 |
| 2026-05-18 | [Verus-Ethereum Bridge](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | $11.6M | 상태 증명은 검증했지만 "전송 금액 = 지급 금액" 확인을 빠뜨림 | 브릿지·메시지 검증 |
| 2026-05-15 | [THORChain](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | 약 $10.8M | 새로 들어온 검증자가 GG20 임계 서명(threshold signature)의 약점으로 키 재료를 모음. 자동 지급능력 검사가 몇 분 만에 서명을 멈춤 | 키·서명·인프라 |
| 2026-04-18 | [Kelp DAO (rsETH)](https://layerzero.network/blog/kelpdao-incident-statement) | $292M | 검증자 1명(1-of-1 DVN) 구성에서 그 검증자가 읽는 RPC 노드 2개를 오염시키고 나머지를 DDoS로 끊어 위조 메시지를 승인시킴 | 브릿지·메시지 검증 |
| 2026-04-01 | [Drift Protocol](https://blocksec.com/blog/drift-protocol-incident-multisig-governance-compromise-via-durable-nonce-exploitation) | $285M | 2-of-5 멀티시그에 timelock이 0이었고, 만료 없는 durable nonce 서명을 미리 받아내 관리자 권한을 넘김 | 거버넌스·운영 |
| 2026-03-22 | [Resolv (USR)](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | 약 $25M | 클라우드 KMS의 발행 키가 털렸는데 최대 발행량 제한이 없어 10만\~20만 달러로 약 8,000만 USR이 발행됨 | 키·서명·인프라 |
| 2026-02-22 | [YieldBlox](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | $10.2M | 거래가 끊긴 시장에서 매도 주문 하나로 가격이 약 100배가 됐고 오라클이 그대로 반영 | 오라클·시장 조작 |
| 2026-02-06 | [Bithumb](https://www.tomshardware.com/tech-industry/cryptocurrency/south-korean-exchanges-usd40b-bitcoin-mistake-casts-pall-over-countrys-fledgling-crypto-legislation-staffer-fat-fingered-620-000-btc-instead-of-korean-won) | 장부상 약 62만 BTC, 실제 유출 약 $9M | 원화로 줄 소액 이벤트 보상을 BTC 단위로 잘못 입력. 내부 장부가 보유량의 약 15배를 지급했고 BTC/KRW가 17% 급락 | 거버넌스·운영 |
| 2026-01-31 | [Step Finance](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | 약 $27M\~40M | 경영진 기기 침해로 재무 지갑 키가 털림. 프로젝트는 한 달 뒤 문을 닫음 | 키·서명·인프라 |
| 2026-01-08 | [Truebit](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/) | $26.6M | 5년 된 구버전 Solidity 컨트랙트에 overflow 보호가 없어 토큰 구매가가 0 근처로 계산됨 | 코드·수학 버그 |
| 2025-11-27 | [Upbit](https://www.theblock.co/post/380764/upbit-says-emergency-audit-of-30m-hack-uncovered-flaw-that-could-expose-private-keys) | 445억 원 (약 $30M) | Solana 핫월렛 유출. 긴급 점검에서 공개된 트랜잭션만으로 개인키를 추론할 수 있는 지갑 결함이 발견됨 | 키·서명·인프라 |
| 2025-11-03 | [Balancer v2](https://blog.trailofbits.com/2025/11/07/balancer-hack-analysis-and-guidance-for-the-defi-ecosystem/) | $100M 이상 | 수년간 남아 있던 반올림 방향 오류. 2021년 감사에서 지적됐지만 이후 감사 범위에서 해당 수학 라이브러리가 빠짐 | 코드·수학 버그 |
| 2025-11-03 | [Stream Finance (xUSD)](https://decrypt.co/347285/stream-finance-stablecoin-plunges-77-protocol-fund-manager-loses-93-million) | $93M | 외부 펀드매니저 손실과 불투명한 루핑 전략. xUSD가 77% 하락했고 다른 대출 시장의 노출이 약 $285M | 경제·토큰 설계 |
| 2025-10-10 | [10·10 폭락](https://www.galaxy.com/insights/research/cryptos-flash-crash-liquidation-binance-adl-auto-deleveraging) | 청산 $19B 이상 | 레버리지와 얇은 오더북. Binance에서 USDe가 $0.65, wBETH가 80\~90% 할인돼 거래됨 | 오라클·시장 조작 |
| 2025-05-22 | [Cetus](https://castlelabs.io/research/crypto-hacks) | $223M | 공유 수학 라이브러리의 overflow 검사가 잘못됨 | 코드·수학 버그 |
| 2025-02-21 | [Bybit](https://www.nccgroup.com/research/in-depth-technical-analysis-of-the-bybit-hack/) | $1.46B | Safe{Wallet} 개발자 PC 침해로 웹 UI가 변조됐고, 서명자들은 하드웨어 지갑에서 내용을 읽지 못한 채(blind signing) delegatecall에 서명 | 키·서명·인프라 |
| 2025-02-14 | [LIBRA](https://www.theblock.co/post/341206/argentinian-president-javier-milei-retracts-libra-endorsement-after-insiders-cash-out-107-million) | 내부자 $107M 현금화 | 대통령 홍보로 시총 45억 달러까지 올랐지만 공급량 83%가 소수 지갑에 몰려 있었고, 몇 시간 만에 95% 폭락 | 경제·토큰 설계 |

### 가장 배울 게 많은 4건

**Binance: 새 기능은 새 공격면이에요.** EIP-7702는 2025년 이더리움 Pectra 업그레이드로 들어온 기능으로, 일반 지갑(EOA)이 스마트 컨트랙트 코드를 위임받아 실행하게 해줘요. 공격자는 Binance 핫월렛이 연속된 nonce 50개에 대한 위임 승인에 서명하게 만들어 그중 하나는 반드시 유효하게 했고, 약 3분 뒤 167,464 ETH와 16.15억 USDT가 빠져나갔어요. Tether·Circle 등이 약 27억 달러를 동결했지만 ETH·BTC 약 24억 달러는 막지 못했어요. 교훈은 지갑 정책 엔진이 예상하지 않은 종류의 서명 요청을 기본 거부하고, 서명 인프라를 체인·지갑 등급별로 쪼개는 거예요.

**Drift: 서명은 만료되고, 권한 변경은 기다려야 해요.** 관리자 권한은 Security Council 5명 중 2명 서명으로 움직였고 timelock은 0이었어요. 공격자는 만료되지 않는 Solana 서명(durable nonce)으로 서명자 2명에게서 평범해 보이는 거래 서명을 미리 받아뒀다가 관리자 권한을 넘겼어요. 이어 미리 만들어둔 가짜 토큰 CVT를 담보로 등록하고 자기 오라클로 가격을 부풀려 12분 동안 31번 출금했어요. 관리자 변경, 담보 추가, 오라클 교체에는 timelock을 걸고 서명에는 만료 시간을 둬야 해요.

**Kelp DAO: 기본값 "검증자 1명"은 검증이 아니에요.** rsETH 브릿지는 LayerZero Labs 한 곳만 메시지를 확인하는 구성이었어요. 공격자는 그 검증자가 읽는 RPC 노드 2개를 오염시키고 나머지를 DDoS로 끊어 장애 대응(failover)이 오염된 노드로 넘어가게 했어요. LayerZero는 이후 1-of-1 구성 앱의 메시지에는 서명하지 않기로 했어요. 검증자는 운영자·코드·데이터 소스가 모두 달라야 하고, 검증자가 읽는 데이터와 failover 로직도 공격면이에요.

**Bithumb: 장부는 준비금을 넘을 수 없어야 해요.** 2026년 2월 6일 이벤트 보상을 원이 아닌 BTC 단위로 입력하자 내부 장부가 보유량의 약 15배를 695명에게 지급했고, 35분 만에 거래가 막히기 전까지 Bithumb의 BTC/KRW가 17% 급락했어요 ([RTHK](https://news.rthk.hk/rthk/en/component/k2/1843036-20260207.htm)). 99.7%를 회수했지만 금융감독원장은 제도 보완이 필요하다고 했어요. "총 지급액 ≤ 실제 보유량" 같은 불변식은 사람이 아니라 시스템이 실시간으로 강제해야 하고, 이건 Encore의 CHEER 지급 콘솔에도 그대로 해당돼요.

## 보조 사례: 같은 패턴이 반복된다는 증거 11건

아래 11건은 새로운 유형이라기보다 앞의 패턴이 계속 반복된다는 증거예요. Upbit은 2019년과 2025년에 같은 유형(핫월렛)으로 두 번 털렸고, Euler·Poly Network처럼 자금이 돌아온 사례도 설계 덕분이 아니라 공격자의 선택이었어요.

| 날짜 | 사고 | 피해 | 핵심 원인 | 남긴 교훈 | 실패 계열 |
| --- | --- | --- | --- | --- | --- |
| 2024-07-18 | [WazirX](https://defi-intel.com/biggest-crypto-hacks/) | 약 $235M | 수탁사 Liminal이 관리하던 멀티시그에서 조작된 calldata에 서명 | 서명 화면은 공격자가 바꿀 수 있어요. 독립된 경로로 내용을 다시 확인해야 해요 | 키·서명·인프라 |
| 2024-05-31 | [DMM Bitcoin](https://castlelabs.io/research/crypto-hacks) | $305M | 지갑 벤더 직원이 가짜 채용 담당자에게 당한 뒤 정상 출금 요청이 변조됨 | 벤더와 협력사도 내 보안 경계 안에 있어요 | 키·서명·인프라 |
| 2024-01-01 | [Orbit Chain (한국)](https://medium.com/neptune-mutual/analysis-of-the-orbit-chain-exploit-0f2313ab4039) | 약 $81M | 서명자 키가 털렸고, 서명이 트랜잭션 내용과 묶여 검증되지 않아 그대로 출금에 쓰임 | 서명은 "무엇을 승인하는지"까지 묶여야 해요 | 키·서명·인프라 |
| 2023-07-30 | [Curve / Vyper](https://defi-intel.com/biggest-crypto-hacks/) | $73M | Vyper 컴파일러 0.2.15\~0.3.0의 재진입 방지(`@nonreentrant`) 버그 | 내 코드가 맞아도 컴파일러가 틀릴 수 있어요. 개발 도구도 공급망이에요 | 코드·수학 버그 |
| 2023-07-07 | [Multichain](https://www.theblock.co/post/239589/multichain-ceases-operations-as-ceos-sister-is-detained-in-china-while-holding-220-million-of-funds) | 잔여 사용자 자산 약 $220M 이탈 | MPC를 쓴다고 했지만 서버가 CEO 개인 클라우드 계정으로 통제됐고, CEO가 구금되자 운영이 멈춤 | 분산 여부는 키 개수가 아니라 통제 경로 전체로 판단해요 | 거버넌스·운영 |
| 2023-03-13 | [Euler Finance](https://defi-intel.com/biggest-crypto-hacks/) | $197M (전액 반환) | 새로 추가한 `donateToReserves`에 건전성 검사가 없어 플래시 론 자기 청산과 결합됨 | 함수 하나 추가가 시스템 전체 불변식을 깰 수 있어요 | 코드·수학 버그 |
| 2022-10-07 | [BNB Chain Token Hub](https://defi-intel.com/biggest-crypto-hacks/) | $568M | 위조된 IAVL 머클 증명으로 BNB 200만 개 발행 | 증명 검증 라이브러리가 브릿지의 심장이에요 | 브릿지·메시지 검증 |
| 2022-04-17 | [Beanstalk](https://immunefi.com/blog/bug-fix-reviews/hack-analysis-beanstalk-governance-attack-april-2022/) | 약 $182M | 10억 달러 넘는 플래시 론으로 투표권 3분의 2를 사서 `emergencyCommit`으로 같은 트랜잭션에서 통과·실행 | 투표와 실행은 시간으로 분리해요 (투표권 스냅샷, 실행 대기) | 거버넌스·운영 |
| 2021-08-10 | [Poly Network](https://defi-intel.com/biggest-crypto-hacks/) | $611M (대부분 반환) | 크로스체인 메시지 검증 결함으로 브릿지 keeper 키를 덮어씀 | 외부 메시지가 권한 변경 함수를 부를 수 있으면 안 돼요 | 브릿지·메시지 검증 |
| 2019-11-27 | [Upbit (한국)](https://defi-intel.com/biggest-crypto-hacks/) | 342,000 ETH (당시 약 $50M) | 핫월렛 탈취, 이후 북한 Lazarus·Andariel 소행으로 지목 | 같은 거래소가 6년 뒤 같은 유형으로 또 털렸어요. 교훈은 기록이 아니라 구조로 남겨야 해요 | 키·서명·인프라 |
| 2016-06-17 | [The DAO](https://defi-intel.com/biggest-crypto-hacks/) | 약 $60M | 재진입 버그로 잔액이 갱신되기 전에 반복 출금, 결국 이더리움 하드포크로 되돌림 | "코드가 곧 법"에도 한계가 있고, 최후 수단은 사회적 합의라는 선례 | 코드·수학 버그 |

## 패턴 종합: 사고 38건이 수렴하는 7가지 원칙

38건을 겹쳐 보면 원인은 7가지 원칙으로 모여요. 하나만 기억한다면 이거예요: 보안 수준은 서명자 수가 아니라 "시스템을 무너뜨리는 데 필요한 독립적 실패의 최소 개수"로 정해져요.

| # | 원칙 | 근거 사례 |
| --- | --- | --- |
| 1 | 명목 분산이 아니라 실효 분산을 센다 | Ronin (9명 중 5명이었지만 사실상 회사 1곳), Humanity (멀티시그 키 7개가 노트북 1대에), Kelp (검증자 1곳) |
| 2 | 서명 파이프라인 전체를 공격면으로 본다 | Bybit·WazirX (조작된 서명 화면), Drift (만료 없는 사전 서명), Binance (예상 밖 위임 승인) |
| 3 | "발행량 ≤ 담보량"을 사람이 아니라 코드가 강제한다 | Wormhole·Nomad·Liquid (담보 없는 발행), Resolv (발행 상한 없음), Bithumb (장부 > 보유량) |
| 4 | 변경의 순간을 가장 위험하게 다룬다 | Nomad (업그레이드), Euler (새 함수), Drift (timelock 제거), Balancer (감사 범위 축소), Truebit (방치된 레거시) |
| 5 | 자기 참조 담보와 얇은 시장의 가격을 믿지 않는다 | Terra, FTX/FTT, Mango, Stream, 10·10 폭락, YieldBlox |
| 6 | 탐지·차단 속도로 손실의 상한을 정한다 | Ronin (6일 뒤 발견) 대 THORChain (몇 분 만에 자동 정지), Kelp (46분 만에 정지, 추가 시도 2건 차단) |
| 7 | 공격자는 끈기 있는 국가 조직이라고 가정한다 | Drift (수개월간 신뢰 쌓기), 2026년 손실의 83%가 북한 연계 |

### 실효 임계값: 숫자 대신 독립적 실패를 세요

신뢰성 공학의 공통 원인 고장(common-mode failure) 개념이 그대로 들어맞아요. 이중화한 부품 두 개가 같은 전원을 쓰면 이중화가 아니듯, 서명자 여러 명이 같은 회사·노트북·웹 화면에 의존하면 그 멀티시그는 사실상 1인 서명이에요.

| 사고 | 명목 구조 | 실효 임계값 (실제로 무너뜨리는 데 필요했던 것) |
| --- | --- | --- |
| Ronin | 검증자 9명 중 5명 | 회사 1곳 (직접 운영 4개 + 회수 안 한 위임 1개) |
| Humanity Protocol | 체인별 Safe 멀티시그 (키 3개씩) | 노트북 1대 |
| Multichain | MPC (다자간 연산 서명) | CEO 개인 클라우드 계정 1개 |
| Bybit | Safe 멀티시그 콜드월렛 | 모든 서명자가 쓰던 웹 UI 1개 |
| Kelp DAO | LayerZero DVN 검증 | 검증자 1곳과 그 RPC 인프라 |
| Drift | Security Council 5명 중 2명 | 사람 2명의 서명 판단 (timelock 0) |

Encore에서는 권한마다 이 표를 미리 채워 두는 게 출발점이에요. 실효 임계값이 1인 권한이 하나라도 있으면, 그게 시스템 전체의 보안 수준이에요.

### 2022년에서 2026년으로: 약한 고리가 코드에서 사람으로 내려왔어요

2022년 대형 사고는 브릿지 검증 코드(Wormhole, Nomad)와 경제 설계(Terra, FTX)에서 났어요. 2025\~2026년 최대 사고는 거의 모두 사람과 서명 파이프라인(Bybit, Drift, Binance)에서 났어요. 코드는 감사·퍼징·형식 검증으로 단단해졌지만, 사람·기기·벤더는 그만큼 단단해지지 않았기 때문이에요.

앞으로 3\~5년의 전망이에요 (근거가 있는 추론이고, 확정된 사실은 아니에요).

- **AI가 공격과 방어를 함께 자동화해요.** TRM은 공격자의 AI 도구 사용을 확인했고, AI 에이전트가 스마트 컨트랙트를 수익성 있게 공격할 수 있음을 보인 2025년 12월 연구를 인용해요. 감사는 출시 전 1회가 아니라 상시 돌아가는 퍼징·모니터링이 돼야 해요.
- **편의 기능이 다음 공격면이에요.** EIP-7702, durable nonce, account abstraction처럼 사용성을 높이는 기능을 도입할 때는 서명 정책을 같은 날 함께 갱신해야 해요.
- **동결은 마지막 방어선이자 중앙화의 비용이에요.** Binance 사고에서 Tether·Circle·Arbitrum Security Council 등이 약 27억 달러를 동결했어요. Encore가 Arbitrum 위에 서는 한 이 동결 권한은 보험이면서 동시에 신뢰 가정이에요.
- **양자 내성은 장기 과제예요.** TRM은 양자 컴퓨팅을 휴면 비트코인에 대한 미래 위험으로 꼽았지만 실증된 공격은 아직 없어요. 지금 할 수 있는 현실적인 대비는 서명 방식을 나중에 교체할 수 있게 설계하는 crypto-agility예요.
- **규제가 장부 통제를 의무로 만들 가능성이 커요.** Bithumb 사고 직후 금감원장이 제도 보완을 언급했고, 한국 디지털자산기본법 논의에서 준비금·내부통제 요건이 강화될 수 있어요.

## 새 코인 안전 체크리스트 (Encore 적용)

체크리스트는 36개 항목이고, 그중 16개는 지금 기획 단계에서 결정해요. 통과 기준은 모두 예/아니오로 답할 수 있게 썼어요. 리트페이퍼 v0는 아래 7곳에서 사고 사례와 충돌하므로 v1에서 먼저 고쳐요.

### 리트페이퍼 v0에서 먼저 고칠 7곳

| v0 설계 | 충돌하는 사고 | v1 권장 수정 | 체크 항목 |
| --- | --- | --- | --- |
| Stage 0의 upgrade key가 "재단 multisig, 즉시 업그레이드" | Drift: 5명 중 2명 서명에 timelock 0, 12분 만에 2.85억 달러 유출 | Stage 0부터 timelock을 걸고, 긴급 키는 정지(pause)만 할 수 있게 해요 | 3, 4 |
| DAC·sequencer 운영자가 FAN을 담보로 staking | FTX/FTT, Terra: 자기 토큰 담보는 가격이 떨어질 때 보안도 함께 사라져요 | ETH·스테이블코인을 주담보로 하고 FAN은 보조로만 써요 | 8 |
| CHEER 공급이 "상한 없음, 활동할 때마다 발행" | Resolv: 발행 상한이 없어 키 하나로 약 8,000만 개 발행. Bithumb: 지급액이 보유량을 초과 | 계정·시즌·활동 유형별 상한, 발행 키의 기간당 한도, 매일 자동 대사 | 7, 28 |
| EIP-7702로 기존 지갑(EOA)도 수수료 대납·일괄 처리 | Binance: 7702 위임 승인으로 핫월렛이 통째로 비워짐 | 위임 대상 컨트랙트를 allowlist로 제한하고, 운영 지갑은 7702 서명을 금지하고, 위임이 생기면 알람을 울려요 | 26, 30 |
| DAC 멤버를 재단, IP holder, 예매처, 독립 운영자로 구성 | Ronin: 명목상 9명이었지만 실제로는 회사 1곳이 통제 | 사업상 묶인 주체(재단·IP holder·예매처)가 과반이 되지 않게 독립 운영자를 늘려요 | 2, 21 |
| 긴 출금 지연을 fast bridge로 완화 | Kelp DAO: 검증자 1곳짜리 서드파티 브릿지에서 2.92억 달러 유출 | 검증자 구성을 확인하고(1곳 구성 금지), canonical 출금 경로를 항상 열어 두고, 한도를 둬요 | 6, 20 |
| TGE 유통 10%, 초기 유동성 5% | LIBRA: 공급 83%가 소수 지갑에 몰려 몇 시간 만에 95% 폭락. Mango: 얇은 시장은 싸게 조작돼요 | 유동성을 잠그고, 상위 지갑 집중도와 내부자 매도 규칙을 공개하고, FAN을 대출 담보로 쓰지 않아요 | 10, 11 |

리트페이퍼는 DAC를 가장 큰 신뢰 가정으로 꼽았지만, v0에서 가장 약한 고리는 즉시 실행되는 upgrade key예요. Arbitrum 문서 기준으로 DAC는 단독으로 거래를 위조하거나 자금을 옮길 수 없고, 데이터를 숨겨 체인을 멈출 수 있을 뿐이에요. 기본 설정에서는 DAC 서명이 모이지 않으면 sequencer가 데이터를 상위 체인에 직접 올리는 rollup 방식으로 전환돼요 ([Arbitrum AnyTrust 문서](https://docs.arbitrum.io/inside-anytrust)). 반면 DAC 구성(keyset)과 컨트랙트는 chain owner, 즉 upgrade key가 바꿀 수 있어요.

### 1단계: 지금 기획 단계에서 결정 (16개)

나중에 바꾸기 가장 비싼 결정들이고, 코드가 없어도 지금 답할 수 있어요.

- [ ] **1. 만들지 않아도 되는 것은 만들지 않는다**

  통과 기준: 자체 체인, 자체 토큰, fast bridge 각각에 "없으면 무엇이 불가능한가"를 한 문장으로 답했고, 답이 약한 것은 뺐다. 근거: 브릿지, 발행 키, 업그레이드 키처럼 추가로 만든 것마다 사고 계열이 하나씩 따라붙어요.
- [ ] **2. 권한 목록표와 실효 임계값**

  통과 기준: 업그레이드, 발행, 정지, DAC keyset 변경, 본인인증 attestation 키까지 모든 관리자 권한과 보유자를 표로 만들었고, 어느 권한도 독립된 주체 3곳 미만의 동의로는 움직이지 않는다. 근거: Ronin, Multichain, Humanity Protocol.
- [ ] **3. 모든 관리자 변경에 timelock**

  통과 기준: 업그레이드, 관리자 이전, keyset 변경은 정해진 지연(예: 48시간 이상) 뒤에만 실행되고 온체인에 예고된다. Timelock을 줄이는 변경도 같은 지연을 거치며, Stage 0에도 예외가 없다. 근거: Drift, Nomad.
- [ ] **4. 긴급 권한은 정지만**

  통과 기준: 긴급 키로 할 수 있는 일은 정지(pause)뿐이고, 자금 이동과 업그레이드는 timelock 경로로만 가능하다. 근거: Beanstalk, Drift.
- [ ] **5. 자체 브릿지를 만들지 않는다**

  통과 기준: L3와 L2 사이 자산 이동은 스택의 canonical 브릿지를 수정 없이 쓴다. 근거: Wormhole, Nomad, Verus.
- [ ] **6. 서드파티 브릿지의 검증자 구성 확인**

  통과 기준: Fast bridge나 크로스체인 메시징을 붙일 때 검증자가 독립된 2곳 이상이고, 기본 설정을 그대로 쓰지 않았으며, canonical 출금 경로가 항상 열려 있다. 근거: Kelp DAO.
- [ ] **7. 발행 상한을 코드에 고정**

  통과 기준: FAN은 총량이 고정돼 있고, CHEER는 계정·시즌·활동 유형별 상한과 발행 키의 기간당 한도가 컨트랙트에 있다. 발행 키가 털려도 피해에 상한이 있다. 근거: Resolv, Humanity Protocol, Bithumb.
- [ ] **8. 자기 토큰을 담보·준비금으로 세지 않는다**

  통과 기준: 운영자 staking, treasury 건전성, 대출 담보 어디에서도 FAN만으로 안전을 계산하지 않는다. 근거: FTX/FTT, Terra.
- [ ] **9. 보상의 출처를 한 문장으로**

  통과 기준: 모든 보상과 환원에 "이 돈은 어디서 오나"를 답할 수 있고, 고정 수익률을 약속하지 않는다. 근거: Terra(Anchor), Stream Finance.
- [ ] **10. 분배와 내부자 규칙 공개**

  통과 기준: 팀·IP holder·파트너 물량은 온체인 vesting이고, 상위 지갑 집중도, 내부자 매도 규칙, 초기 유동성 잠금 기간을 출시 전에 공개한다. 근거: LIBRA.
- [ ] **11. FAN을 대출 담보로 올리지 않는다**

  통과 기준: 시장 깊이가 얕은 초기에는 FAN을 담보로 받는 대출 시장을 만들지도 권하지도 않는다. 근거: Mango Markets, Drift(가짜 담보 CVT).
- [ ] **12. 가격에 의존하는 기능 최소화**

  통과 기준: 가격이 필요한 기능 목록이 있고(custom gas token의 fee token pricer 포함), 각 기능은 여러 소스의 시간가중평균, 유동성 하한, 오래된 가격 거부를 쓴다. 근거: Mango Markets, YieldBlox, 10·10 폭락.
- [ ] **13. 추첨 난수를 누구도 고를 수 없게**

  통과 기준: 운영자, sequencer, 마지막 공개자 누구도 추첨 결과를 유리하게 고를 수 없다. Commit-reveal이면 공개하지 않는 참여자에 대한 벌칙이 있거나 VRF(검증 가능한 난수)를 쓴다. 근거: 일반 원칙이고 이 문서의 사례에는 없어요.
- [ ] **14. Sybil이 뚫렸을 때의 피해 계산**

  통과 기준: √CHEER는 계정을 쪼갤수록 유리하다(4점을 한 계정에 두면 가중치 2, 1점씩 네 계정이면 4). 1인 1계정 인증이 일정 비율 뚫렸을 때 당첨 확률이 얼마나 왜곡되는지 시뮬레이션했다. 근거: 리트페이퍼 v0의 자체 비판을 수치로 확인하는 항목이에요.
- [ ] **15. 투표권 스냅샷과 실행 지연**

  통과 기준: 투표권은 제안 이전 시점의 스냅샷으로 세고, 투표 종료와 실행 사이에 지연이 있다. 근거: Beanstalk.
- [ ] **16. 스트레스 시나리오**

  통과 기준: FAN 가격 90% 하락, 활성 팬 급감, IP 파트너 이탈, 발행 키 탈취 각각에서 시스템이 "멈추되 무너지지 않는지"를 글과 시뮬레이션으로 확인했다. 근거: Terra, 10·10 폭락.

### 2단계: 테스트넷·구현 (6개)

- [ ] **17. 검증된 라이브러리와 최신 컴파일러**

  통과 기준: 널리 검증된 표준 라이브러리와 최신 컴파일러를 쓰고, deprecated API가 없으며, 의존성 버전을 고정하고 보안 공지를 구독한다. 근거: Wormhole, Curve/Vyper, Chainflip, Truebit.
- [ ] **18. 불변식 문서화와 상시 퍼징**

  통과 기준: "총발행 ≤ 상한", "브릿지 발행량 ≤ 잠금량", "총 지급 ≤ 예산" 같은 불변식을 글로 쓰고, fuzz·invariant 테스트가 CI에서 계속 돈다. 반올림은 여러 단계를 거쳐도 프로토콜에 유리한 방향이다. 근거: Balancer, Cetus.
- [ ] **19. 입력 검증**

  통과 기준: 외부에서 온 계정·메시지·금액은 진위와 일치 여부를 확인하고, 0이나 빈 값이 유효한 값으로 통과하지 않으며, 서명은 승인하는 내용 전체와 묶인다. 근거: Wormhole, Nomad, Verus, Orbit Chain.
- [ ] **20. 유출 한도와 자동 정지**

  통과 기준: 브릿지와 treasury에 기간당 유출 한도가 있고, 불변식 위반이나 한도 초과 시 사람의 승인 없이 자동으로 멈춘다. 근거: THORChain(몇 분 만에 자동 정지), Liquid Network, Ronin.
- [ ] **21. DAC·sequencer 장애 리허설**

  통과 기준: 테스트넷에서 DAC 서명 거부(rollup 방식 전환), sequencer 정지(force inclusion), canonical 출금을 실제로 실행해 봤다. DAC 과반이 재단·IP holder·예매처처럼 이해관계가 묶인 주체가 아니다. 근거: Ronin, Multichain.
- [ ] **22. 업그레이드 리허설**

  통과 기준: 업그레이드는 변경분 감사, 초기화 값 검증, 포크 테스트, 직후 불변식 자동 검사를 거친다. 근거: Nomad, Euler Finance.

### 3단계: 메인넷 출시 전 게이트 (10개)

하나라도 통과하지 못하면 출시를 미뤄요.

- [ ] **23. 독립 감사와 버그 바운티**

  통과 기준: 독립 감사를 2곳 이상 받았고, 수학 라이브러리와 의존성이 범위에 들어 있으며, "심각도 미정" 지적까지 종결했다. 버그 바운티가 출시 전에 열려 있다. 근거: Balancer, Nomad.
- [ ] **24. 서명자 독립성**

  통과 기준: 서명자는 서로 다른 조직·기기·지역에 있고, 키 백업이 한 기기나 한 클라우드 계정에 모여 있지 않다. 근거: Humanity Protocol, Step Finance, Multichain.
- [ ] **25. Clear signing**

  통과 기준: 하드웨어 지갑 화면에서 내용을 읽을 수 없는 거래에는 서명하지 않는다. 서명 전 독립된 도구로 calldata를 디코딩·시뮬레이션해 교차 확인한다. 근거: Bybit, WazirX.
- [ ] **26. 서명 정책**

  통과 기준: 서명에는 만료 시간이 있다. EIP-7702 위임, delegatecall, 연속 nonce 다수 승인 같은 예상 밖 요청은 기본 거부한다. 사용자용 7702 위임은 허용된 컨트랙트로만 간다. 근거: Drift, Binance.
- [ ] **27. 운영 지갑 상한**

  통과 기준: Paymaster와 treasury 운영 지갑에 잔고와 일일 출금 상한이 있고 나머지는 콜드에 있다. 클라우드 KMS 키에도 금액·횟수 한도가 있다. 근거: Upbit, Bitget, Resolv.
- [ ] **28. 운영 콘솔 입력 통제**

  통과 기준: 보상·포인트 지급 도구는 단위가 고정돼 있고, 건당·일일 상한과 2인 승인(maker-checker)이 있으며, "총 지급 ≤ 예산"을 자동 검사한다. 근거: Bithumb.
- [ ] **29. 자산 분리와 매일 대사**

  통과 기준: 티켓 결제처럼 팬이 맡긴 돈은 운영 자금과 분리된 에스크로에 있고, 장부와 온체인 잔고를 매일 자동으로 맞춰 본다. 근거: FTX, Bithumb.
- [ ] **30. 실시간 알람**

  통과 기준: 금고 잔고 급감, 대량 발행, 권한·keyset 변경, 7702 위임 발생에 즉시 알람이 울리고 받을 당번이 정해져 있다. 근거: Ronin(6일 뒤 발견), Binance.
- [ ] **31. 사고 대응 런북과 모의훈련**

  통과 기준: 누가 정지하고 누구에게 연락하는지(스테이블코인 발행사의 동결 요청 창구, 보안 대응 네트워크, 거래소)와 공지 초안이 문서로 있고, 한 번 이상 훈련했다. 근거: Binance(약 27억 달러 동결), Kelp DAO(46분 만에 정지).
- [ ] **32. 서드파티 위협 모델**

  통과 기준: 지갑 UI, RPC, 클라우드, 본인인증 사업자, 보안 제품이 뚫린 경우의 피해와 대체 경로를 적어 뒀다. 근거: Bybit(지갑 UI), Kelp DAO(RPC), Bitget(보안 제품), DMM Bitcoin(지갑 벤더).

### 4단계: 운영 중 상시 (4개)

- [ ] **33. 임시 권한 만료**

  통과 기준: Allowlist, 위임, API 키에는 만료일이 있고 분기마다 회수 점검을 한다. 근거: Ronin.
- [ ] **34. 사람 방어**

  통과 기준: 권한 보유자는 업무 전용 기기를 쓰고, 채용·협업 제안으로 받은 파일을 실행하지 않는다. 한 사람이 빠져도 운영과 복구가 가능하다. 근거: Ronin, DMM Bitcoin, Drift, Multichain.
- [ ] **35. 레거시 정리**

  통과 기준: 더 이상 쓰지 않는 컨트랙트는 자금을 회수하고 권한을 폐기한다. 근거: Truebit.
- [ ] **36. 공개 발언의 정확성**

  통과 기준: 메커니즘, 준비금, 파트너십을 과장하지 않고 비공개로 가격을 방어하지 않는다. 근거: Terra(도권 징역 15년).

### 항목 수를 줄이는 가장 확실한 방법

설계에서 구성 요소를 빼면 체크 항목이 통째로 사라져요. FAN을 없애고 CHEER와 ETH gas만 쓰면 8, 10, 11번이 사라지고 12, 15, 16번의 범위가 줄어요. 자체 L3 대신 기존 L2 위에 컨트랙트만 올리면 5, 6, 21번이 사라져요.

36개 중 6개가 설계 선택만으로 없어지는 셈이에요. 리트페이퍼 v1의 첫 질문인 "FAN 없이도 되는가"에 안전 관점의 답은 "없는 쪽이 더 안전하다"예요. 다만 안전만으로 결정할 일은 아니고, 수익과 파트너 인센티브는 평가 기준표에서 함께 저울질해야 해요.

## 자체 피드백과 이 분석의 한계

이 문서의 가장 큰 약점은 표본이에요. 유명하고 큰 사고만 골랐기 때문에, 새 코인이 실제로 가장 자주 겪는 실패인 "조용한 소멸"은 다루지 못했어요.

- **유명세 편향.** CoinGecko에 따르면 2021년 7월부터 2025년 말까지 GeckoTerminal에 올라온 토큰의 53.2%(약 1,340만 개)가 거래가 끊겼고, 그중 86.3%가 2025년 한 해에 사라졌어요 ([CoinGecko](https://www.coingecko.com/research/publications/how-many-cryptocurrencies-failed)). 대부분 해킹이 아니라 수요가 없어서였어요. Encore의 1순위 위험도 리트페이퍼가 짚은 대로 IP 파트너와 수요이고, 이 체크리스트는 그 실패를 막지 못해요.
- **사후 확신 편향(hindsight bias).** 원인은 사고가 난 뒤에야 명백해 보여요. 2024년에는 EIP-7702를 공격면으로 적을 수 없었어요. Balancer는 여러 번 감사를 받았고 Drift에는 Security Council이 있었어요. 그래서 개별 방어보다 1번(만들지 않기), 7번(발행 상한), 20번(자동 정지)처럼 모르는 공격에도 피해를 제한하는 항목이 더 중요해요.
- **자료의 신뢰도가 고르지 않아요.** 2022년 사례는 당사자 사후 분석과 법원 기록이 있지만, 2026년 사례 다수는 보안 업체 블로그와 집계 사이트에 기댔어요. Binance는 사고 후 6주가 지났을 뿐이고 근본 원인을 공개하지 않았어요. 피해액은 집계사마다 달라요(Step Finance는 2,700만\~4,000만 달러, Humanity Protocol은 3,200만\~3,600만 달러). 북한 귀속은 분석 업체와 수사기관의 판단이고 일부는 예비 단계예요.
- **검증하지 못한 것.** 38건 모두의 1차 사후 분석을 읽지는 못했어요. "DAC는 단독으로 자금을 옮길 수 없다"는 Arbitrum 문서에 근거했고, DAC가 데이터를 숨긴 채 악의적 검증자와 담합하는 경우까지 안전한지는 따로 확인하지 않았어요. 13번과 14번은 사고 사례가 아니라 일반 원칙에 근거해요.
- **숫자는 출발점이에요.** "48시간 timelock", "독립 주체 3곳", "감사 2곳"은 예시이지 근거 있는 최적값이 아니에요. 감사·모니터링·바운티 비용은 조사하지 않았고, 소규모 팀이 36개를 모두 감당할 수 있는지도 따지지 않았어요.
- **분류는 판단이에요.** 한 사고를 한 계열에 넣은 것, 38건이라는 표본, "가장 약한 고리는 upgrade key"라는 결론은 모두 제 해석이에요. 다른 분석가는 Drift를 키·서명 계열로, Bithumb을 코드 계열로 볼 수 있어요.
- **Encore 대입은 v0에 묶여 있어요.** 스택이 Base 위 OP Stack으로 바뀌면 5, 6, 21번을 다시 써야 해요. 이 문서는 법률 자문이 아니에요.

## 다음 단계

가장 먼저 할 일은 리트페이퍼 v1에 7곳 수정을 반영하는 거예요. 모두 코드 없이 지금 할 수 있어요.

1. **리트페이퍼 v1 수정.** Stage 0 timelock, FAN 담보 staking 교체, CHEER 발행 상한부터 고쳐요.
2. **권한 목록표 작성(2번 항목).** Encore의 모든 관리자 권한, 보유자, 실효 임계값을 한 표로 적어요. 이 표가 이후 모든 보안 논의의 기준이 돼요.
3. **√CHEER sybil 시뮬레이션(14번 항목).** 리트페이퍼 로드맵의 tokenomics 시뮬레이션에 "인증이 5%, 20% 뚫렸을 때" 시나리오를 넣어요.
4. **평가 기준표와 연결.** "안전" 기준을 감이 아니라 1단계 16개 항목의 통과 개수로 채점하면 초안끼리 비교할 수 있어요.
5. **분기마다 갱신.** 공격 유형은 해마다 바뀌니, TRM·CertiK 같은 집계를 보고 새 항목을 더해요. 2026년에 새로 생긴 항목이 26번의 EIP-7702예요.
6. **Sum과 Gnomon에도 대입.** 체크리스트 36개는 Encore 전용이 아니에요. 자체 validator set을 갖는 L1인 Sum은 2번(실효 임계값)과 24번(서명자 독립성)부터 봐요. Gnomon은 긴급 패치 레인이 4번(긴급 권한은 정지만)과 부딪혀요. 빠른 패치라는 요구사항과 안전 사이의 trade-off이고, Gnomon 라이트페이퍼도 "빠른 패치는 곧 뒷문"이라고 적어 뒀으니 Drift 사례에 비춰 긴급 패치의 범위와 서명 기준을 다시 검토할 만해요.

## 출처

실제로 열어 본 페이지만 적었고, 신뢰도 순으로 나눴어요.

### 1차 자료 (당사자 사후 분석, 정부, 공식 문서)

- [미 법무부: Do Kwon 유죄 인정](https://www.justice.gov/usao-sdny/pr/do-kwon-pleads-guilty-fraud) (2025-08-12)
- [Ronin: Back to Building, Security Breach Postmortem](https://roninchain.com/blog/posts/back-to-building-ronin-security-breach-6513cc78a5edc1001b03c364)
- [Nomad Bridge Hack: Root Cause Analysis](https://medium.com/nomad-xyz-blog/nomad-bridge-hack-root-cause-analysis-875ad2e5aacd)
- [LayerZero: KelpDAO Incident Statement](https://layerzero.network/blog/kelpdao-incident-statement) (2026-04-19)
- [Arbitrum 문서: AnyTrust Protocol](https://docs.arbitrum.io/inside-anytrust)
- [CoinGecko Research: How Many Cryptocurrencies Have Failed](https://www.coingecko.com/research/publications/how-many-cryptocurrencies-failed) (2026-04-17 갱신)

### 보안·분석 업체

- [TRM Labs: Crypto Hacks Near USD 9 Billion in 2026](https://www.trmlabs.com/resources/blog/a-record-year-for-crypto-hacks-with-nearly-usd-9-billion-stolen) (2026-12-14)
- [TRM Labs: North Korea Steals USD 6.36 Billion From Binance](https://www.trmlabs.com/resources/blog/north-korea-steals-usd-6-36-billion-from-binance-in-the-largest-hack-in-history) (2026-10-30)
- [TRM Labs: Liquid Network Hack](https://www.trmlabs.com/resources/blog/2026s-biggest-hack-to-date-attackers-drained-usd-319-million-in-bitcoin-from-liquid-network-then-returned-85-of-funds) (2026-09-08)
- [BlockSec: Drift Protocol Incident](https://blocksec.com/blog/drift-protocol-incident-multisig-governance-compromise-via-durable-nonce-exploitation) (2026-04-03)
- [Halborn: Explained, The Humanity Protocol Hack](https://www.halborn.com/blog/post/explained-the-humanity-protocol-hack-june-2026)
- [Halborn: Explained, The Wormhole Hack](https://www.halborn.com/blog/post/explained-the-wormhole-hack-february-2022)
- [NCC Group: In-Depth Technical Analysis of the Bybit Hack](https://www.nccgroup.com/research/in-depth-technical-analysis-of-the-bybit-hack/) (2025-03-10)
- [Trail of Bits: Balancer Hack Analysis and Guidance](https://blog.trailofbits.com/2025/11/07/balancer-hack-analysis-and-guidance-for-the-defi-ecosystem/) (2025-11-07)
- [Mandiant (Google Cloud): Dissecting the Nomad Bridge Hack](https://cloud.google.com/blog/topics/threat-intelligence/dissecting-nomad-bridge-hack)
- [Immunefi: Beanstalk Governance Attack](https://immunefi.com/blog/bug-fix-reviews/hack-analysis-beanstalk-governance-attack-april-2022/)
- [Neptune Mutual: Analysis of the Orbit Chain Exploit](https://medium.com/neptune-mutual/analysis-of-the-orbit-chain-exploit-0f2313ab4039)
- [Galaxy Research: Crypto's Most Violent Flash Crash Yet](https://www.galaxy.com/insights/research/cryptos-flash-crash-liquidation-binance-adl-auto-deleveraging) (2025-10-15)

### 언론 보도

- [Decrypt: Do Kwon Sentenced to 15 Years](https://decrypt.co/352066) (2025-12-11)
- [Decrypt: Stream Finance Stablecoin Plunges 77%](https://decrypt.co/347285/stream-finance-stablecoin-plunges-77-protocol-fund-manager-loses-93-million) (2025-11-04)
- [Fortune: How FTX's Own Token FTT Was the Final Nail](https://fortune.com/crypto/2022/11/18/how-ftx-own-token-ftt-was-the-final-nail-in-its-coffin) (2022-11-18)
- [Cointelegraph: How Low Liquidity Led to Mango Markets Losing Over $116 Million](https://cointelegraph.com/news/how-low-liquidity-led-to-mango-markets-losing-over-116-million) (2022-11-03)
- [The Block: Judge Overturns Fraud Convictions of Mango Markets Exploiter](https://www.theblock.co/post/355666/u-s-judge-overturns-fraud-convictions-of-mango-markets-exploiter-eisenberg-determining-improper-venue) (2025-05-24)
- [The Block: Wormhole Replenishes Its Bridge](https://www.theblock.co/post/132909/wormhole-replenishes-its-blockchain-bridge-after-325-million-exploit) (2022-02-03)
- [The Block: Upbit Emergency Audit](https://www.theblock.co/post/380764/upbit-says-emergency-audit-of-30m-hack-uncovered-flaw-that-could-expose-private-keys) (2025-11-28)
- [The Block: Milei Retracts LIBRA Endorsement](https://www.theblock.co/post/341206/argentinian-president-javier-milei-retracts-libra-endorsement-after-insiders-cash-out-107-million) (2025-02-15)
- [The Block: Multichain Ceases Operations](https://www.theblock.co/post/239589/multichain-ceases-operations-as-ceos-sister-is-detained-in-china-while-holding-220-million-of-funds) (2023-07-14)
- [Tom's Hardware: Bithumb's $40B Bitcoin Mistake](https://www.tomshardware.com/tech-industry/cryptocurrency/south-korean-exchanges-usd40b-bitcoin-mistake-casts-pall-over-countrys-fledgling-crypto-legislation-staffer-fat-fingered-620-000-btc-instead-of-korean-won) (2026-02-11)
- [RTHK: Bithumb 오지급 보도](https://news.rthk.hk/rthk/en/component/k2/1843036-20260207.htm) (2026-02-07)

### 집계 사이트와 위키 (신뢰도 낮음, 교차 확인용)

- [DEXTools: The 2026 Crypto Hack Tracker](https://news.dextools.io/article/crypto-hacks-2026-tracker-biggest-exploits-onchain-data)
- [FinanceFeeds: Top 15 Biggest Crypto Exploits of H1 2026](https://financefeeds.com/15-biggest-crypto-blockchain-exploit-hacks-2026/)
- [Santala: Crypto Hacks November 2026](https://santala.io/research/crypto-hacks-november-2026.html)
- [Shattered: September 2026 Crypto Hacks](https://shattered.io/september-2026-crypto-hacks-766-million-worst-month/)
- [DeFi Intel: Biggest Crypto Hacks of All Time](https://defi-intel.com/biggest-crypto-hacks/)
- [Castle Labs: Biggest Crypto Hacks](https://castlelabs.io/research/crypto-hacks)
- [Wikipedia: 2026 Binance hack](https://en.wikipedia.org/wiki/2026_Binance_hack)
