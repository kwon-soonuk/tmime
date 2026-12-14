# 4. Dari · Bitcoin 보안 · 해외 송금

**Dari(가칭, 다리)는 한국의 이주노동자가 고향에 보내는 돈을 Bitcoin Lightning으로 몇 초 만에 정산하는 송금 프로토콜이며, 자체 체인과 자체 토큰이 모두 없다.** 보안은 Bitcoin에서 빌리고 수익은 환전과 현지 지급에서 낸다는 전제다. 가장 큰 위험은 해킹이 아니다. 한국과 수취국에서 가상자산 구간이 법적으로 막히는 것이다.

## 1. 문제와 thesis

**Thesis:** 송금 비용은 체인이 아니라 환전과 현지 지급에서 생긴다. 그래서 Dari는 새 체인을 만들지 않는다. Lightning을 눈에 보이지 않는 정산 배관으로 쓰고, 라이선스와 지급망으로 경쟁한다.

세계은행 자료에서 한국발 $200 송금의 평균 비용은 5.60%다(2025년 1분기). 같은 분기 디지털 전업 송금업자 평균은 3.55%였다. 국내 업체 한패스는 월 60만 건, 4,000억 원 규모이고 점유율이 약 22%라고 밝혔다(2026-08, 회사 발표).

| 시기 | 사례 | 결과 | 교훈 |
| --- | --- | --- | --- |
| 2026-09 | [Arc 메인넷 외 결제 전용 체인](https://chainstack.com/stablecoin-l1-comparison/) | Arc는 USDC를 gas로 쓴다. Tempo(2026-03), Stable(2025-12), Plasma(2025-09 베타)도 가동 중이다. Plasma One은 USDT 해외송금을 제공한다 | 결제 전용 체인 시장은 대형 발행사와 결제사가 이미 선점했다 |
| 2026-07 | [BPI·Meridian 파일럿](https://crypto.news/philippines-bpi-tests-stablecoin-rail-for-overseas-remittances/) | 필리핀 은행이 해외 유입 송금을 스테이블코인으로 정산한다. 수취인은 페소로 받는다 | 수취국 은행이 직접 정산하면 새 체인이 필요 없다 |
| 2026-07 | [FXC·Allium 보고서](https://www.fxcintel.com/research/press-releases/stablecoins-close-to-cracking-1-of-global-c2c-cross-border-payments-market-fxc-intelligence-and-allium-partnership-data) | 2025년 개인 간 국경 송금에서 스테이블코인 비중은 0.95%였다(2024년 0.70%) | 성장은 빠르지만 아직 틈새다 |
| 2026-06 | [Botanix 종료](https://www.theblock.co/amp/post/404216/bitcoin-layer-2-botanix-to-wind-down-network-urges-users-to-withdraw-assets) | Bitcoin L2가 수요 부족으로 문을 닫았다. 출금 마감은 7월 9일이었고, 남은 자금은 연합이 회수한다 | 수수료 수입이 인프라 비용을 넘지 못하면 체인은 멈춘다 |
| 2026-03 | [USDT on Lightning](https://www.livebitcoinnews.com/tether-usdt-lands-on-bitcoins-lightning-network/) | Taproot Assets로 출시됐다는 보도가 있다(2차 보도). [Spark](https://www.spark.money/research/tokens-taproot-assets-mainnet-stablecoin-issuance)는 2026-11 시점에 실사용량을 확인하지 못했다 | 발행됐다고 유동성이 있는 것은 아니다 |
| 2026-01 | [Citrea 메인넷](https://www.blog.citrea.xyz/citrea-mainnet-is-live) | BitVM 기반 Clementine 브리지와 ctUSD 스테이블코인이 출시됐다 | Bitcoin 보안 rollup이 실제로 돌지만, 운영 기간은 1년이 안 된다 |
| 2025-10\~2026 | [Babylon 볼트 우선 로드맵](https://babylonlabs.io/blog/a-vault-first-roadmap-catalysing-bitcoin-defi) | 스테이킹된 BTC는 약 6만 개다. 외부 체인 보안(BSN)은 볼트 뒤로 밀렸다. [볼트 메인넷은 2026-10에도 가동 전이다](https://cryptobriefing.com/babylon-native-bitcoin-collateral-aave-v4/) | BTC 스테이킹으로 새 PoS 체인을 지키는 경로는 아직 성숙하지 않았다 |
| 2023-01 | [Strike Send Globally 필리핀](https://strike.me/blog/strike-expands-send-globally-to-the-philippines) | 달러를 Lightning BTC로 보내면 Pouch.ph가 페소로 지급한다. 양 끝 사용자는 BTC를 만지지 않는다 | Dari v0의 직접적인 원형이다 |

| 질문 | 답 | 근거 |
| --- | --- | --- |
| 격리된 처리량이 필요한가 | 아니다 | 한패스 수치로 역산하면 국내 소액송금 시장 전체가 월 약 270만 건이다. 초당 1건 남짓이다(추정). 기존 레일로 충분하다 |
| 수수료·MEV 수익을 직접 가져가야 하나 | 아니다 | 수익원은 환전 스프레드와 송금 수수료다. 송금에서 MEV는 수익원이 아니라 사용자가 떠안는 비용이다 |
| 자체 gas token이 필요한가 | 아니다 | 이주노동자에게 변동성 있는 토큰을 사게 하면 비용, 위험, 규제가 모두 늘어난다. 결제 전용 체인들도 스테이블코인 gas로 가고 있다 |
| Validator·consensus를 직접 정해야 하나 | 부분적으로만 | 정해야 할 것은 누가 라이선스 운영사인가다. 이것은 합의 알고리즘이 아니라 규칙서와 계약으로 정하면 된다 |

**자체 비판:** Bitcoin을 고른 것은 사용자가 원해서가 아니라 설계 제약 때문이다. USDT 공급의 85\~92%가 Tron과 Ethereum에 있다는 [2차 보도](https://www.mitrade.com/insights/news/live-news/article-3-1879021-20260707)가 있다(같은 기사 안에서도 수치가 다르다). Bitcoin 위의 스테이블코인 유동성은 얇다.

## 2. 사용자와 핵심 루프

| 참여자 | 원하는 것 | 주는 것 | 받는 것 |
| --- | --- | --- | --- |
| 송금인(국내 이주노동자) | 싸고 빠른 송금, 모국어 앱 | KRW, 본인확인 정보 | 낮은 수수료, 완료 알림 |
| 수취인(고향 가족) | 은행, 전자지갑, 현금으로 바로 받기 | 수취 정보 | 현지 통화 |
| Dari 한국 운영사 | 라이선스 안에서 얻는 마진 | 앱, KYC, 환율 고정, 규제 보고 | 수수료와 스프레드 |
| 전환 파트너(국내 신고 VASP 또는 해외 허브) | 거래량 | KRW와 BTC 사이의 전환, 국외 이전 | 전환 수수료 |
| Lightning 노드 운영자 | 라우팅 수익 | 채널 유동성 | 라우팅 수수료(sats) |
| 현지 지급 파트너(필리핀 등록 VASP 등) | 유입 거래량 | BTC를 현지 통화로 바꿔 지급 | 지급 수수료 |
| 규제기관 | 자금세탁 방지, 외환 통계 | 등록과 감독 | 보고 데이터 |

1. **KRW 입금:** 송금인이 앱에서 금액을 정하면 그 순간의 환율이 고정된다. 송금인은 가상계좌로 KRW를 보낸다.
2. **전송:** 전환 파트너가 KRW를 BTC로 바꿔 Lightning으로 현지 파트너 노드에 보낸다. 몇 초면 끝나며, 운영사는 그 짧은 시간의 가격 위험을 헤지한다. 송·수신인 정보는 운영사끼리 별도로 주고받는다.
3. **현지 통화 지급:** 현지 파트너가 BTC를 팔아 페소로 바꾸고 은행, 전자지갑, 현금 수령점으로 지급한다. 송금인에게 완료 알림이 간다.
4. **반복:** 월급날마다 같은 경로가 돈다. 운영사는 하루 단위로 양 끝의 재고를 맞추고 채널 유동성을 다시 채운다.

**용어:** Lightning은 Bitcoin 위에서 두 당사자가 채널을 열고 즉시 주고받는 결제망(L2)이다. On/off-ramp는 법정화폐와 가상자산을 바꾸는 창구다. Travel rule(여행 규칙)은 가상자산을 옮길 때 송·수신인 정보를 함께 넘기는 규칙이다. Edge node는 스테이블코인과 BTC Lightning 경로를 바꿔주는 가장자리 노드다. MTO는 송금 전문업자다.

## 3. 아키텍처

v0는 자체 체인 없이 Bitcoin L1을 최종 정산층으로, Lightning을 전송층으로 쓴다. 첫 출시는 한국→필리핀 corridor(송금 경로) 하나이고, 라이선스를 가진 파트너와만 연다.

| 결정 | v0 선택 | 대안 | 이유와 대가 |
| --- | --- | --- | --- |
| 보안 모델 | Bitcoin PoW와 Lightning. 자체 합의는 없다 | (a) Babylon BTC 스테이킹 PoS 체인. (b) BitVM 브리지 rollup(Citrea) 또는 sBTC | Lightning과 Strike식 모델은 실제로 운영 중이다. Babylon은 BSN을 뒤로 미뤘고 Botanix는 종료했다. 대가로 프로그래밍 기능이 거의 없다 |
| 정산 | 운영사 간 Lightning 채널. L1에는 채널을 열고 닫을 때만 기록한다 | Citrea 위 앱 컨트랙트, Tron·Ethereum·결제 전용 체인의 스테이블코인 | 건마다 L1에 기록할 필요가 없다. 대가로 유동성 관리 부담이 크고, 큰 금액일수록 실패율이 오른다 |
| 브리지와 신뢰 가정 | v0에는 BTC 브리지가 없다. 신뢰할 대상은 채널 상대방이다. 내가 채널을 감시하면 상대가 훔칠 수 없고, 감시는 watchtower가 보완한다 | Babylon: BTC를 자기 지갑의 스크립트에 잠그고, 규칙을 어기면 몰수된다(일반 설명, 원문 미확인). Citrea: 정직한 서명자 1명만 있으면 안전하다(1-of-N). sBTC: 11개 기관 중 70% 이상이 정직해야 한다. Botanix: 연합을 신뢰해야 했다 | 가장 약한 신뢰 가정을 골랐다. 대가로 노드 해킹이나 운영 실수가 곧바로 손실이 된다 |
| 자산 | BTC는 몇 초짜리 중간 매개로만 쓴다. 사용자는 BTC를 보유하지 않는다 | v0.5에서 Taproot Assets USDT. 대안은 Tron이나 Ethereum의 USDT·USDC | 변동성 노출을 최소로 줄인다. 대가로 양 끝에서 BTC를 사고팔 때 스프레드가 붙는다 |
| On/off-ramp | 한국: 소액해외송금업 운영사와 KRW→BTC 전환 파트너. 필리핀: 기존 등록 VASP | 해외 허브가 은행 송금으로 KRW를 받고, 그 뒤 구간만 Lightning으로 보낸다 | 실제 비용과 규제가 몰린 곳이 여기다. 대가로 파트너 한 곳이 멈추면 corridor 전체가 멈춘다 |
| 계정·UX | 수탁형 앱 계정. 화면에는 KRW 금액과 현지 통화 금액만 보인다. 시드 문구가 없다 | 수취인이 직접 보관하는 지갑 | 사용자 실수와 개인지갑 이전 규제를 피한다. 대가로 운영사가 고객 자산을 맡는 책임을 진다 |
| 컴플라이언스 훅 | 운영사 간 travel rule 메시지, 양 끝 KYC, 제재 명단 검사, 외환전산망 보고 | 온체인 신원 증명 | 금액 기준이 없어지는 travel rule 확대에 맞춘다. 대가로 건당 고정비가 오른다 |

체인은 세 조건이 모두 맞을 때만 다시 검토한다. 첫째, 운영사 3곳 이상이 Lightning으로 표현할 수 없는 공동 에스크로를 원할 때다. 둘째와 셋째는 BitVM 브리지의 2년 무사고와 외부 체인용 BTC 스테이킹의 실제 가동이다. 그때도 첫 선택지는 새 체인이 아니라 Citrea 위의 앱이다.

출처: [Citrea](https://www.blog.citrea.xyz/citrea-mainnet-is-live), [sBTC 문서](https://docs.stacks.co/learn/sbtc/sbtc-signers), [Babylon 2026-01 요약](https://babylonlabs.io/blog/babylon-quarterly-founders-call-q4-2025-recap), [Crypto Briefing](https://cryptobriefing.com/babylon-native-bitcoin-collateral-aave-v4/), [Botanix](https://www.theblock.co/amp/post/404216/bitcoin-layer-2-botanix-to-wind-down-network-urges-users-to-withdraw-assets), [Spark](https://www.spark.money/research/tokens-taproot-assets-mainnet-stablecoin-issuance).

**자체 비판:** Lightning은 큰 금액과 순간적인 대량 송금에 약하다. Spark는 Taproot Assets 결제 성공률이 일반 Lightning보다 낮다고 지적한다. "BTC를 몇 초만 쓴다"는 말은 양 끝 매매 비용을 가린다. 한국 법인이 KRW로 BTC를 살 수 있는지도 확정되지 않았다.

## 4. Tokenomics 초안

| 기준 | A. 네이티브 토큰 없음 | B. 최소 스테이킹 토큰 |
| --- | --- | --- |
| 사용자 경험 | KRW만 보면 된다 | 사용자는 몰라도 되지만 운영사는 토큰을 사야 한다 |
| 운영사 보증 | BTC나 KRW 보증금, 또는 보증보험 | 토큰을 스테이킹하고 위반 시 몰수한다 |
| 보안 가치 | Bitcoin과 라이선스 자본이 담당한다 | 토큰 가격이 떨어지면 보증 가치도 같이 떨어진다 |
| 규제 부담 | 토큰 발행 규제가 없다 | 발행·상장 규제와 증권성 검토가 더해진다 |
| 투기 위험 | 없다 | 송금 서비스가 토큰 가격에 끌려다닌다 |

**결정: A, 네이티브 토큰 없음.** 일반적인 토큰 출시와는 정반대다. 운영사 보증은 BTC나 KRW로 받는다. 자금은 핀테크처럼 지분 투자로 조달한다.

30만 원 송금 1건의 수수료 흐름이다. 숫자는 모두 설명용 가정이다.

| 흐름 | 방향 | 메커니즘 |
| --- | --- | --- |
| 정액 수수료 2,000원 | 송금인 → 한국 운영사 | 앱에서 결제한다 |
| 환율 스프레드 1.0% | 송금인 → 운영사 | 고정 환율에 포함된다. 송금인 총비용은 약 1.67%다 |
| 전환 수수료 0.25% | 운영사 → 전환 파트너 | KRW를 BTC로 바꾼다 |
| 채널 수수료 약 0.05% | 운영사 → Bitcoin 채굴자 | 채널 개설과 재조정을 묶어 처리한다 |
| 라우팅 수수료 약 0% | 운영사 → 노드 | 직접 채널이면 거의 들지 않는다 |
| 지급 수수료 0.5% | 운영사 → 현지 파트너 | BTC를 페소로 바꿔 지급한다 |
| 헤지와 규제 대응 약 0.2% | 운영사 → 거래 상대방, 업체 | 가격 헤지, KYC, travel rule 처리 |
| 손실준비금 | 운영사 마진의 10% → 준비금 | 해킹이나 실패 건 보상에 쓴다 |

| 보안 층 | 지키는 것 | 비용을 내는 쪽 | 방식 |
| --- | --- | --- | --- |
| Bitcoin L1 | 최종 정산 | Bitcoin 사용자 전체. Dari는 L1 수수료로 일부를 낸다 | 블록 보상과 수수료 |
| Lightning 채널 | 상대방의 부정 종료 방지 | 각 운영사 | 노드 상시 운영과 watchtower |
| 운영사 지급불능 | 고객 자금 | 운영사 주주 | 자기자본 10억 원 이상(법정)과 준비금 |
| 스테이블코인(v0.5) | 달러 가치 | 발행사. 동결 위험은 Dari가 진다 | 준비금 |

**자체 비판:**

- 토큰이 없으면 이 프로젝트는 코인이 아니라 송금 핀테크다. 다섯 코인 중 의도적으로 넣은 반례다.
- 초기 유동성을 토큰 보상으로 끌어올 수 없다. 운영사가 자기 돈으로 BTC 재고를 쌓아야 한다.
- 가정한 1.67%는 국내 업체들의 실제 corridor별 가격과 비교하지 않은 수치다. 이길 여지가 1\~2%p에 그칠 수 있다.

## 5. Governance

| 단계 | 누가 결정하나 | Upgrade key | 다음 단계 전환 조건 |
| --- | --- | --- | --- |
| 0. 파일럿(한국→필리핀) | Dari 운영 법인 이사회와 준법감시인 | 운영사가 자기 노드 소프트웨어를 직접 배포한다. 체인 키는 없다 | 12개월 무사고, 외부 감사, 독립 운영사 합류 |
| 1. 운영사 컨소시엄 | 운영사별 1표, 3분의 2 찬성. 변경은 규제기관에 사전 보고 | 공통 메시지 규격은 3분의 2 합의로 바꾼다. 노드는 각자 관리한다 | 라이선스 운영사 5곳 이상, 공개 규격 |
| 2. 개방 표준 | 비영리 표준 재단이 공개 제안 절차로 정한다 | 키가 없다. 운영사가 버전 채택을 각자 선택한다 | 체인 재검토 조건 3개 충족 시 별도 결정 |

## 6. Red-team: 극단 시나리오

가장 치명적인 시나리오는 해킹이 아니다. 한국 쪽 가상자산 구간이 규제로 막히는 것이다.

| 시나리오 | 무슨 일이 생기나 | 대응 | 남는 위험 |
| --- | --- | --- | --- |
| 규제 차단 | 가상자산이전업 등록이 거부되거나, 구조 자체가 무등록 외국환업무로 해석된다 | 출시 전에 재정경제부와 금융위에 사전 질의하고 해외 허브 B안을 준비한다 | B안은 차별점이 거의 없다 |
| 노드·브리지 해킹 | Lightning 핫월렛을 탈취당한다. v1에서는 브리지가 공격받을 수 있다 | 채널당 잔액 상한, 콜드 재고, watchtower를 둔다. v1은 1-of-N 브리지만 쓴다 | 자본 손실과 고객 보상 |
| 스테이블코인 디페그·동결 | v0.5의 USDT가 동결되거나 가치가 흔들린다 | USDT 보유는 분 단위로 짧게 하고, 즉시 BTC 경로로 전환한다 | 동결은 발행사가 결정한다 |
| 현지 지급 파트너 중단 | 라이선스가 취소되거나 계좌가 동결되어 corridor가 즉시 멈춘다 | corridor마다 파트너를 2곳 이상 두고, 미지급 건은 자동 환불한다 | 필리핀은 신규 VASP 등록이 멈춰 있어 대체 파트너가 드물다 |
| BTC 급락, 김치 프리미엄 급변 | 재고에서 손실이 나고, 고정 환율로 손해를 본다 | 견적 유효시간을 짧게 하고, 재고 상한과 즉시 헤지를 둔다 | 국내 법인의 헤지 수단 접근성 |
| 월급날 유동성 부족 | 결제가 실패하거나 지연된다 | 채널을 미리 늘리고, 대기열과 은행 대체 레일을 둔다 | 비용 증가 |
| 수요 부족(Botanix형) | 기존 업체가 가격을 내려 Dari로 옮겨 올 이유가 사라진다 | 한 corridor에서 단위 경제성을 증명한 뒤에 확장한다 | 사업 종료 |

## 7. 법·규제 메모

**한국**

- **외국환거래법(소액해외송금업):** 2026-12-03부터 소액해외송금업이 해외지급결제업 6개 유형 중 하나로 통합된다. 자기자본은 10억 원 이상, 전문인력은 2명 이상이다. 건당 $5,000 상한은 2026-04-28에 삭제됐다는 블로그 글이 있다(2차 정보, 원문 미확인). 연간 한도는 확인하지 못했다.
- **외국환거래법(가상자산이전업 신설):** 한국과 외국 사이에서 가상자산을 옮기는 일을 업으로 하면 재정경제부장관에게 등록해야 한다. 이전 내역은 한국은행 외환전산망에 통보된다. 로펌 기고는 제3자에게 대금을 지급하는 구조가 무등록 외국환업무가 될 수 있다고 경고한다. Dari의 핵심 구조가 바로 여기에 걸린다.
- **전자금융거래법:** 앱에 잔액을 쌓아두면 선불업 등록을, 결제를 대행하면 전자지급결제대행업 등록을 검토해야 한다.
- **특정금융정보법:** 가상자산을 업으로 다루면 VASP 신고가 필요하다. 2026-08-11 의결된 시행령은 travel rule을 100만 원 기준 없이 모든 거래로 넓힌다. 해외거래소와 개인지갑으로는 송·수신인이 같을 때만 보낼 수 있다(저위험 해외거래소 예외). 시행은 공포 후 6개월 뒤다. 노동자가 가족 지갑으로 코인을 직접 보내는 길은 사실상 닫힌다.
- **디지털자산기본법(정부 제정안):** 금융위가 2026-11-24에 논의했다. 원화 스테이블코인은 은행이 과반인 컨소시엄부터 발행할 수 있고, 자기자본 50억 원이 필요하다. 해외 스테이블코인은 신고된 것만 국내에서 발행·상환할 수 있다. 국회를 통과하지 않았고 최종 문구도 정해지지 않았다.
- **가상자산이용자보호법:** 2024-07-19부터 시행 중이다. 이용자 자산 보호 의무가 적용될 수 있다.
- **법인 계좌:** 2025-02 금융위 로드맵은 일반 법인의 가상자산 매매를 중장기 과제로 두었다. 지금 송금업자에게 허용되는지는 확인하지 못했다.

**수취국과 FATF**

- **필리핀:** BSP는 2022-09-01부터 VASP 신규 등록을 받지 않고, 2025-08에 이를 무기한 연장했다. 기존 VASP와 제휴하는 수밖에 없다.
- **베트남:** 시범 제도 아래 라이선스는 5개뿐이고, 모든 거래와 정산은 VND로 해야 한다. 그래서 가상자산 구간은 베트남 밖에서 끝나야 할 것으로 보인다(해석, 미확인).
- **네팔:** 가상자산 거래가 금지돼 있다. IMF는 FATF 회색 목록에서 벗어나기 위한 이행을 권고했다. 가상자산 구간은 불가능하다.
- **인도네시아:** 이번 조사에서 확인하지 못했다.
- **FATF:** 2026-07 기준 조사 대상 관할의 83%가 travel rule을 입법했다. 불법 온체인 활동의 대부분은 스테이블코인이 차지한다.

법률 자문이 아니다.

## 8. 자체 피드백과 출처

- **가장 약한 가정:** 한국 운영사가 KRW를 BTC로 바꾸고 국외로 옮기는 일을 합법적으로, 그리고 싸게 할 수 있다는 가정이다.
- **체인 필요성에 대한 정직한 평가:** 새 체인은 필요 없다. 사실 Bitcoin도 필수는 아니다. Dari가 지킬 수 있는 가치는 발행사 동결이 없는 중립적인 정산 경로다. 다만 이 가치는 필리핀처럼 수취국 파트너가 BTC를 합법적으로 받을 수 있는 곳에서만 성립한다.
- **수치의 한계:** 세계은행 한국 평균은 2025년 1분기 기준이다. 시장 규모는 한패스의 자체 발표를 역산한 추정치다. Lightning 처리량 수치는 2차 보도뿐이다. 수수료 표는 전부 가정이다.

### 출처

- [Bitcoin Layer 2 Botanix to wind down network (The Block)](https://www.theblock.co/amp/post/404216/bitcoin-layer-2-botanix-to-wind-down-network-urges-users-to-withdraw-assets)
- [Citrea Mainnet Is Live (Citrea blog)](https://www.blog.citrea.xyz/citrea-mainnet-is-live)
- [sBTC Signers (Stacks docs)](https://docs.stacks.co/learn/sbtc/sbtc-signers)
- [A Vault First Roadmap (Babylon)](https://babylonlabs.io/blog/a-vault-first-roadmap-catalysing-bitcoin-defi)
- [Babylon Quarterly Founders Call Q4 2025 Recap](https://babylonlabs.io/blog/babylon-quarterly-founders-call-q4-2025-recap)
- [Babylon advances native Bitcoin collateral plan for Aave V4 (Crypto Briefing)](https://cryptobriefing.com/babylon-native-bitcoin-collateral-aave-v4/)
- [Stablecoins close to cracking 1% of C2C cross-border payments (FXC Intelligence)](https://www.fxcintel.com/research/press-releases/stablecoins-close-to-cracking-1-of-global-c2c-cross-border-payments-market-fxc-intelligence-and-allium-partnership-data)
- [Remittance Prices Worldwide (World Bank)](https://remittanceprices.worldbank.org)
- [RPW Issue 53, Q1 2025 (World Bank)](https://remittanceprices.worldbank.org/sites/default/files/rpw_main_report_and_annex_q125_1_0.pdf)
- [Tether's USDT returns to Bitcoin with Lightning Labs (The Block)](https://www.theblock.co/amp/post/338109/tethers-usdt-stablecoin-returns-to-bitcoin-with-lightning-labs-partnership)
- [Taproot Assets on Mainnet (Spark)](https://www.spark.money/research/tokens-taproot-assets-mainnet-stablecoin-issuance)
- [USDT returns to Bitcoin via RGB (Mitrade)](https://www.mitrade.com/insights/news/live-news/article-3-1879021-20260707)
- [Tether USDT lands on Bitcoin's Lightning Network (LiveBitcoinNews)](https://www.livebitcoinnews.com/tether-usdt-lands-on-bitcoins-lightning-network/)
- [Strike expands Send Globally to the Philippines](https://strike.me/blog/strike-expands-send-globally-to-the-philippines)
- [외국환거래법 시행령 개정안 입법예고: 가상자산이전업무 신설 (법률신문)](https://www.lawtimes.co.kr/news/articleViewAmp.html?idxno=229078)
- [외국환거래법 시행령 개정안의 주요 내용과 시사점 (법률신문)](https://www.lawtimes.co.kr/news/articleView.html?idxno=228190)
- [특정금융정보법 시행령 개정안 국무회의 의결 (법률신문)](https://www.lawtimes.co.kr/news/articleViewAmp.html?idxno=224785)
- [금융위, 디지털자산기본법 제정 추진 (바이라인네트워크)](https://byline.network/2026/11/1124-2/)
- [해외송금 건당 5,000달러 한도가 사라졌습니다 (브런치)](https://brunch.co.kr/@alphako/725)
- ['가상자산 법인계좌' 단계적 허용 (한국경제)](https://www.hankyung.com/article/2025021332466)
- [한패스, 월 송금 60만건·4000억 돌파 (머니투데이)](https://www.mt.co.kr/stock/2026/08/06/2026080616345255356)
- [FATF 2026 Targeted Update on VA/VASPs](https://www.fatf-gafi.org/en/news/targeted-updated-va-vasps-2026.html)
- [Vietnam's new crypto asset framework (Tilleke & Gibbins)](https://www.tilleke.com/insights/vietnams-new-crypto-asset-framework-practical-issues-for-cross-border-crypto-asset-service-providers)
- [Philippines stablecoin regulation (Law.asia)](https://law.asia/philippines-stablecoin-regulation/)
- [Philippines' BPI tests stablecoin rail for overseas remittances (crypto.news)](https://crypto.news/philippines-bpi-tests-stablecoin-rail-for-overseas-remittances/)
- [IMF flags rising crypto adoption in Nepal despite ban (Kathmandu Post)](https://kathmandupost.com/money/2026/06/09/imf-flags-rising-crypto-adoption-in-nepal-despite-ban-urges-close-monitoring)
- [Stablecoin L1 comparison (Chainstack)](https://chainstack.com/stablecoin-l1-comparison/)
