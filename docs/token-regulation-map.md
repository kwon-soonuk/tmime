# 내 토큰은 증권일까: 한국 · EU · 미국 규제 지형 맵

작성일: 2026-12-14

## 결론 먼저

세 관할 모두 토큰의 기술이 아니라 "어떤 권리를, 어떻게 팔고, 무엇을 약속했나"로 증권성을 판단한다. 초안 6종에 대입하면 순수익 몫 권리가 붙은 Gil의 GIL이 가장 위험하고, v1 주력인 Sum은 투자자 판매만 조심하면 중간 수준이며, 토큰이 없는 Dari와 Madang은 증권성 대신 인가·등록 규제가 지배한다.

- **한국:** 디지털자산기본법은 2026-12-14 현재 정무위 법안소위에 계류 중이다. 통과되면 ICO가 9년 만에 허용되지만 백서 신고, 숙의기간, 손해배상 책임이 붙는다. 시행은 공포 1년 뒤라 빨라야 2028년 초이고, 그전까지 국내 공개 판매 경로는 사실상 없다.
- **EU:** MiCA가 전면 시행 중이다. 증권이 아닌 토큰은 '기타 암호자산'으로 백서 통지 의무를 지고, 무상·소규모·이용권 면제가 있다.
- **미국:** CLARITY Act는 2026-09-15 상원에서 멈췄다. 대신 2026-03 SEC·CFTC 해석이 "토큰은 대부분 증권이 아니지만 약속을 붙인 판매는 증권 공모"라는 선을 그었고, $5M·$75M 면제안은 아직 제안 단계다.
- **권고:** 실제 출시는 범위 밖이므로 규제는 지금 막는 벽이 아니라 각 라이트페이퍼에 적어 둘 설계 제약이다. 수익 분배·바이백 약속 금지와 마케팅 규율을 기본값으로 두고, 토큰 판매가 들어가는 설계는 한국 기본법 통과와 미국 면제 규칙 채택을 재검토 관문으로 삼는다.

이 문서는 공개 자료를 정리한 학습용 지도이며 법률 자문이 아니다. 실제 발행 전에는 관할별 변호사 검토가 필요하다.

## 핵심 개념

토큰이 증권인지는 기술(L1/L2/L3)이 아니라 **어떤 권리를, 어떻게 팔고, 무엇을 약속했는지**로 정해진다. 아래 용어가 이 문서 전체의 어휘다.

| 개념 | 한 줄 정의 | 왜 중요한가 |
| --- | --- | --- |
| 증권 (security) | 발행인의 사업 성과에서 수익을 받을 권리. 공시·인가 등 가장 무거운 규제가 붙는다 | 세 관할 모두 증권이면 증권법이 우선 적용된다 |
| 투자계약 (investment contract) · 투자계약증권 | 돈을 공동사업에 넣고 주로 타인의 노력으로 수익을 기대하는 계약 | 주식처럼 생기지 않은 토큰이 증권이 되는 주된 통로 |
| Howey test | 미국 대법원 1946년 기준. ① 돈의 투자 ② 공동사업 ③ 수익 기대 ④ 타인의 노력 | 네 요소 중 하나만 구조적으로 끊어도 투자계약이 아니다. 한국 투자계약증권 정의도 같은 뼈대다 |
| Utility token | 상품·서비스 이용권으로 쓰는 토큰 | EU는 이미 작동하는 서비스의 이용권이면 백서 의무를 면제한다 |
| Digital commodity · digital tool | 미국 2026년 3월 해석의 분류. 가치가 네트워크 작동과 수급에서 나오면 commodity, 티켓·회원권 같은 기능이면 tool | 둘 다 토큰 자체는 증권이 아니다 |
| White paper · 디지털자산백서 | 판매 전에 공개하는 법정 공시 문서. 거짓이면 손해배상 책임 | EU는 이미 의무, 한국은 정부안에서 의무화 |
| Separation · safe harbor | 발행인이 약속한 핵심 노력을 끝내거나 포기해 투자계약이 종료되는 것 | 미국에서 토큰이 증권 규제를 벗어나는 출구 |
| VASP · CASP · 디지털자산사업자 | 거래소·보관·중개 같은 사업자 | 발행인이 아니어도 운영 방식에 따라 사업자 규제가 붙는다 |
| Stablecoin (EMT, ART, payment stablecoin) | 법정화폐 등에 가치를 연동한 토큰 | 별도의 가장 엄격한 체제. 여섯 초안 중 Gil의 gUSD가 여기에 걸릴 수 있다 |
| SBT (soulbound token) | 양도할 수 없는 토큰 | 한국 '가상자산'과 EU 'crypto-asset' 정의는 이전 가능성을 전제하므로 대체로 범위 밖이다 |

### 판정 흐름

> 그림 생략 (Markdown 판): 토큰 자체보다 약속을 붙인 판매가 증권 리스크를 만든다 (토큰 판정 흐름 · 질문 4개, 결과 5개)
유틸리티·거버넌스 토큰은 대부분 Q1과 Q2를 통과하므로, 실제 승부는 Q3에서 "무엇을 약속하고 어떻게 파느냐"로 갈린다.

## 한국: 기본법은 국회 계류 중, 발행은 '백서 신고제'로 바뀐다

2026-12-14 기준 디지털자산기본법은 정무위 법안소위에 묶여 있고, 통과 후 1년 뒤 시행되기 전까지 국내에서 토큰을 공개 판매할 합법적 경로는 사실상 없다. 시행되면 ICO가 9년 만에 허용되지만, 증권신고서와 비슷한 백서 신고와 손해배상 책임이 붙는다.

### 지금 적용되는 법 (2026-12)

- **증권이면 자본시장법.** 금융위 2023-02 [증권성 판단 원칙](https://www.fsc.go.kr/po010105/79386)은 명칭이 아니라 권리의 실질로 판단한다. 백서, 스마트계약 구조, 수익 배분 구조, 광고·권유 내용까지 본다.
- **해외 발행도 예외 없음.** 해외 재단이 발행해도 국내 투자자에게 권유하면 자본시장법이 적용되고, 의도적 우회는 적극 해석한다고 밝혔다.
- **증권이 아니면 가상자산.** 특금법(사업자 신고)과 가상자산이용자보호법(2024-07 시행)이 적용된다. 다만 발행인 공시 제도는 없다.
- **ICO는 2017년 이후 막혀 있다.** 그래서 국내 기업이 해외에서 발행한 뒤 국내 거래소에 우회 상장하는 관행이 굳었다 ([전자신문](https://www.etnews.com/20261124000374), [데일리안](https://www.dailian.co.kr/news/view/1718944/IPO-%ED%95%98%EB%93%AF-ICO-%EA%B0%80%EB%8A%A5%ED%95%B4%EC%A7%84%EB%8B%A4%EB%8B%A8-%EC%A1%B0%EA%B1%B4-2026)).
- **토큰증권(STO) 법은 통과됐다.** 전자증권법·자본시장법 개정안이 2026-01-15 본회의를 통과했고, 공포 후 1년 뒤인 2027년 초 시행 예정이다 ([법률신문](https://www.lawtimes.co.kr/news/articleViewAmp.html?idxno=215101)). 증권형 토큰이 갈 정식 통로가 생긴 것이다.
- **양도 불가 토큰은 가상자산 밖일 가능성이 높다.** 금융위 2024-06-10 [NFT 가이드라인](https://www.fsc.go.kr/po010107/82418)은 2차 거래가 불가능한 증표나 신원·자격 증명용 증표를 가상자산이 아닐 가능성이 높은 예로 든다.

금융위가 꼽은 **증권일 가능성이 높은 신호**는 세 가지다. 사업 지분권, 사업 성과에 따른 배당이나 잔여재산 청구권, 그리고 "형식은 활동의 대가지만 실질은 사업 수익을 나눠 주는 금전 지급"이다. 마지막 항목이 스테이킹 보상이나 리워드 설계에서 가장 걸리기 쉽다.

### 정부안 진행 경과

법안명은 「디지털자산업의 혁신과 이용자 보호에 관한 법률」(디지털자산기본법) 제정안이다.

| 날짜 | 사건 |
| --- | --- |
| 2026-12-14 | 소위 상정 시기 불투명. 388개 조문이 하위법령에 위임돼 정무위원장도 심사 부담을 우려 ([파이낸셜뉴스](https://www.fnnews.com/news/202612141056499320)) |
| 2026-12-08 | 정무위 법안심사제1소위가 40개 안건을 심사했지만 이 법은 상정되지 않음 ([블록미디어](https://www.blockmedia.co.kr/archives/1176812)) |
| 2026-12-03 | 정무위 공청회 |
| 2026-11-26 | 유동수 정무위원장 대표발의 |
| 2026-11-24 | 금융위, 제6차 가상자산위원회에서 정부안 공개 |

여당은 미국 GENIUS Act 시행일(2027-01-18) 전, 1월 중순 본회의 통과를 목표로 한다 ([녹색경제신문](https://www.greened.kr/news/articleView.html?idxno=354472)). 거래소 대주주 지분 20% 제한과 은행 과반 스테이블코인 컨소시엄이 최대 쟁점이라 지연 가능성이 크다.

### 법안의 발행인 의무

1. **백서 신고.** 불특정 다수에게 취득을 권유하기 전에 디지털자산백서를 금융위에 신고한다. 자금 사용처, 발행량, 프로젝트, 위험요인을 적고 요약본인 디지털자산설명서도 만든다 ([금융위 보도자료](https://fsc.go.kr/po010105/88199), [블록미디어](https://www.blockmedia.co.kr/archives/1169826)).
2. **발행인 범위가 넓다.** 토큰을 생성한 자뿐 아니라 발행·개발·운영에 적극 참여한 자도 '발행인등'에 들어간다. 해외 발행 자산이면 매매·중개업자가 공시를 대신할 수 있다 ([쿠키뉴스](https://www.kukinews.com/article/view/kuk202611240113)).
3. **형식 심사와 숙의기간.** 금융위는 사업성을 보증하지 않고 공시 서류만 심사한다. 신고 효력이 생긴 뒤 숙의기간(금융위 예시 7일)이 지나야 청약을 받을 수 있다.
4. **상장과 수시 공시.** 거래소는 상장 전에 거래지원보고서를 공시한다. 발행·유통량 변경, 무상분배, 소각, 해킹 같은 중대 사항은 즉시 공시한다.
5. **책임.** 중요사항을 거짓 기재하거나 빠뜨리면 신고인, 임원, 서명한 전문가, 주선한 매매·중개업자가 손해배상 책임을 진다. 상당한 주의를 다했음을 증명하면 면책될 수 있다. 과징금과 형사처벌 근거도 있다.
6. **기타.** 개인 투자 한도는 없다. 가상자산이용자보호법은 흡수·폐지되고, 사업자 신고제는 매매·중개·보관업 인가와 운용업 등록으로 바뀐다 ([디지털애셋](https://www.digitalasset.works/news/articleView.html?idxno=44587)).

### 증권과의 경계, 역외적용, 시행 시점

[법무법인 린의 발의안 해설](https://www.lawtimes.co.kr/news/articleView.html?idxno=230887)(의안번호 2223314) 기준이다.

- **정의:** 디지털자산은 분산원장으로 이전·저장할 수 있는 가치·권리의 전자적 증표다. 금융투자상품은 정의에서 제외된다.
- **증권과의 경계:** 공동사업의 결과를 나눠 받을 계약상 권리를 담은 토큰은 투자계약증권이 될 수 있고, 그러면 기본법이 아니라 자본시장법이 적용된다.
- **역외적용:** 국외에서 한 행위라도 효과가 국내에 미치면 적용된다. 해외 재단 구조로는 피할 수 없다.
- **면제 사유는 미정:** 백서 신고가 필요한 권유 방식과 예외는 시행령에 위임됐다. 소액·소수·무상 배포 면제가 생길지는 아직 알 수 없다.
- **시행 시점:** 공포 1년 뒤 시행이다. 2027년 초에 통과돼도 백서 신고제는 2028년 초에야 가동된다.

## EU: MiCA 전면 시행 중, 내 토큰은 대부분 '기타 암호자산' 칸

EU에서는 금융상품(증권)이 아니고 스테이블코인도 아니면 MiCA Title II가 적용된다. 공개 판매나 거래소 상장에는 백서를 작성해 감독당국에 통지하고 게시해야 하며, 2026-07-01 CASP 경과기간이 끝나 전면 시행 상태다.

### 분류 순서 (ESMA 가이드라인)

ESMA는 2024-12-17 [금융상품 해당성 가이드라인](https://www.esma.europa.eu/press-news/esma-news/esma-releases-last-policy-documents-get-ready-mica)을 확정했다. 원칙은 substance over form(실질 우선)과 technology neutrality(기술 중립)다 ([Deloitte 요약](https://www.deloitte.com/lu/en/Industries/investment-management/perspectives/ESMA-clarifies-which-crypto-assets-might-qualify-as-financial-instruments-in-the-EU.html)).

1. **금융상품인가?** 배당·의결권·잔여재산 청구 같은 주식형 권리가 있고, 결제수단이 아니며, 양도·대체 가능하면 양도성 증권이다. 이 경우 MiFID II와 투자설명서 규제가 적용된다.
2. **스테이블코인인가?** 단일 법정화폐 연동이면 EMT, 바스켓·자산 연동이면 ART로 별도 인가 체제다.
3. **나머지는 '기타 암호자산'(Title II).** 고유하고 대체 불가능한 NFT는 MiCA 밖이지만, 대량 시리즈 발행이면 들어올 수 있다. 이전할 수 없는 증표는 crypto-asset 정의 자체에서 빠진다.

### Title II 공개 판매 의무 ([MiCA Art. 4](https://www.esma.europa.eu/publications-and-data/interactive-single-rulebook/mica/article-4-offers-public-crypto-assets-other))

- **판매자 요건:** 법인이어야 하고, 백서를 작성(Art. 6)해 감독당국에 통지(Art. 8)하고 게시(Art. 9)해야 한다. 통지이지 승인이 아니다. 마케팅 자료 규칙(Art. 7)과 행위 규칙(Art. 14)도 지킨다.
- **백서 면제 (Art. 4(2)):** 회원국당 150명 미만, 12개월 합계 €1,000,000 이하, 적격투자자 전용 판매 중 하나면 백서가 필요 없다.
- **Title 전체 미적용 (Art. 4(3)):** 무상 제공, 원장 유지·검증 보상(채굴·스테이킹), 이미 존재하거나 작동 중인 상품·서비스의 이용권(utility token), 제한된 가맹점망 사용권.
- **함정:** 구매자가 개인정보를 제공해야 하거나 판매자가 수수료·대가를 받으면 '무상'이 아니다. KYC처럼 개인정보를 받는 에어드롭은 무상 면제를 쓰기 어렵다.
- **상장과 책임:** 거래 플랫폼 상장(admission to trading, Art. 5)에도 같은 백서 체계가 적용된다. 백서 내용에는 민사 책임(Art. 15)이 붙고, 상장 전에 판매자에게서 직접 산 개인 구매자는 14일 철회권(Art. 13)을 갖는다.

### 움직이는 부분

집행위원회의 MiCA 재검토가 진행 중이다. ESMA는 2026-09-30 [의견서](https://www.esma.europa.eu/sites/default/files/2026-09/ESMA75-113276571-1721_Response_to_the_EC_consultation_MiCA_regulation_review.pdf)에서 토큰 분류에 대한 구속력 있는 ESMA 의견 제도, 백서 통지 창구의 ESMA 일원화, 인플루언서를 포함한 마케팅 규제 강화, '완전한 탈중앙'의 좁은 법적 정의를 요청했다 ([The TRADE](https://www.thetradenews.com/esma-calls-for-mica-changes-in-response-to-european-commission-consultation/)). 개정 법안 발의 시점은 아직 정해지지 않았다.

## 미국: 법은 멈췄고, SEC 해석과 규칙이 선을 긋는 중

2026-12 기준 미국은 의회 입법 없이 SEC·CFTC 해석으로 움직인다. 핵심 구분은 "토큰 자체는 대부분 증권이 아니지만, 약속을 붙여 돈을 받고 파는 행위는 증권 공모"다.

| 날짜 | 사건 |
| --- | --- |
| 2026-12-10 | FDIC, GENIUS Act 스테이블코인 규칙 확정. 2027-01-18 시행 ([Crypto Briefing](https://cryptobriefing.com/sec-cftc-advance-crypto-rules-2027/)) |
| 2026-10-20 | Regulation Crypto Assets 의견수렴 종료. 아직 채택 전이며 빨라야 2027 중반 전망 ([Astraea](https://astraea.law/insights/sec-innovation-exemption-founders-guide)) |
| 2026-09-15 | 상원 CLARITY Act 토론종결(cloture) 표결 49–50으로 실패. 60표 필요 ([DeFi Rate](https://defirate.com/odds/clarity-act/)) |
| 2026-08-18 | SEC, [Regulation Crypto Assets](https://www.sec.gov/newsroom/press-releases/2026-76-sec-proposes-new-regulation-crypto-assets) 제안 |
| 2026-05-14 | 상원 은행위 15–9 통과 (농업위는 2026-01-29에 12–11) |
| 2026-03-17 | SEC·CFTC [공동 해석](https://www.sec.gov/newsroom/press-releases/2026-30-sec-clarifies-application-federal-securities-laws-crypto-assets): 토큰 5분류 |
| 2025-07-17 | 하원 CLARITY Act 294–134 통과 |

### 2026-03 해석: 자산과 거래를 분리해서 본다

[DLA Piper 요약](https://www.dlapiper.com/en/insights/publications/2026/03/sec-and-cftc-issue-interpretive-release-on-crypto) 기준 핵심은 다섯 가지다.

1. **5분류.** digital commodities, digital collectibles, digital tools, stablecoins, digital securities. 이 중 digital securities만 증권이다. Tool의 예는 회원권, 티켓, 자격증명, 도메인이다.
2. **투자계약은 '약속'에서 생긴다.** 발행인이 판매 전이나 판매 시점에 마일스톤·일정·자원 같은 구체적 경영 노력을 약속하면 성립한다. 막연한 기대감 표현은 덜 위험하다.
3. **ICO와 SAFT는 증권 공모다.** 토큰 자체가 증권이 아니어도 등록이나 면제가 필요하다.
4. **분리(separation).** 약속한 노력을 완수하거나 포기하고 이를 공개하면 투자계약이 끝난다. 그 뒤 2차 거래는 증권법 밖이지만, 과거 미등록 공모 책임은 남는다.
5. **에어드롭·스테이킹.** 대가 없는 에어드롭은 '돈의 투자'가 없어 등록이 필요 없다. 단, 사용을 유도하려고 미리 공지한 에어드롭은 이 안전지대 밖이다. 프로토콜 스테이킹과 채굴도 증권 공모가 아니다.

### Regulation Crypto Assets 제안 (미채택)

[DWT 요약](https://www.dwt.com/blogs/financial-services-law-advisor/2026/08/sec-regulation-crypto-assets-proposal) 기준 구조는 다음과 같다.

- **Startup 면제:** 4년간 최대 $5M, 자산당 1회. 약속한 노력을 이행하겠다는 인증과 전환 보고서(Form TR)가 필요하다.
- **Fundraising 면제:** 12개월 최대 $75M(Tier 1 $20M, Tier 2 $75M). 미국 설립 발행인만 쓸 수 있고 재무제표와 정기 보고가 붙는다.
- **Rule 400 safe harbor:** 약속한 노력을 완료하거나 영구 중단하고, 새 약속을 하지 않고, Form TR을 내면 투자계약이 끝난 것으로 본다.
- **주(州) 규제 선점:** 이 면제로 판 토큰과 일부 2차 거래는 주별 등록 의무에서 빠진다.
- **한국 팀이라면:** Fundraising 면제를 쓰려면 미국 법인이 필요하다. 미국인을 배제하는 역외 판매(Regulation S)가 별도 경로로 남아 있다 ([Astraea](https://astraea.law/insights/sec-innovation-exemption-founders-guide)).

### CLARITY Act가 멈춘 이유

쟁점은 스테이블코인 이자·리워드, 공직자 윤리 조항, DeFi 감독, 토큰화 주식, CFTC 지배구조였다. 상원 표결 일정은 없고, 예측시장은 2028년 전 입법 확률을 14%로 본다 ([DeFi Rate](https://defirate.com/odds/clarity-act/)). 법이 아닌 해석과 규칙은 다음 행정부나 법원이 뒤집을 수 있다는 점이 가장 큰 구조적 약점이다.

## 리스크 요인 매트릭스: 무엇이 증권성과 규제 범위를 키우나

세 관할이 공통으로 가장 무겁게 보는 신호는 '수익 배분 권리'와 '약속을 붙인 유상 판매'다. 체인 구조(L1/L2/L3)는 판정에 거의 영향을 주지 않는다.

| 리스크 요인 | 한국 | EU | 미국 | 위험도 |
| --- | --- | --- | --- | --- |
| 배당·지분·잔여재산 권리 | 증권 가능성 높음, 자본시장법 적용 | 양도성 증권, MiFID II 적용 | Digital security | 높음 |
| 매출에서 나오는 '보상' (스테이킹 이자, 수익 공유) | 형식은 활동 대가여도 실질이 수익 분배면 증권 | 배당형 권리면 금융상품 | 타인 노력에 기댄 수익 기대의 핵심 증거 | 높음 |
| 출시 전 유상 판매 (presale, SAFT) | 현행 합법 경로 없음, 정부안은 백서 신고 | 면제 한도를 넘으면 백서 필수 | 증권 공모, 등록이나 면제 필요 | 높음 |
| 로드맵·상장·가격에 대한 구체적 약속 | 광고·권유 내용이 판단 자료 | 마케팅 규칙(Art. 7) 위반 위험 | 투자계약 성립 요건 그 자체 | 높음 |
| 사용을 유도하려고 미리 공지한 에어드롭 (포인트→토큰 전환) | 정부안의 '취득권유' 해당 여부 불명확 | 개인정보를 받으면 무상 면제 불가 | 비공지 에어드롭 안전지대 밖 | 중간 |
| 팀이 업그레이드 키·트레저리·공급량을 통제 | 의무를 지는 발행인이 뚜렷해 불리 | 직접 기준은 아님 | 분리(separation) 불가 | 중간 |
| 자유로운 이전·거래 | 가상자산, 향후 디지털자산 | Crypto-asset | 2차 거래 자체는 증권 거래 아님 | 중간 |
| 이미 작동하는 서비스의 이용권 | 증권 가능성 낮음 | Title II 미적용 (Art. 4(3)(c)) | Digital tool | 낮음 |
| 양도 불가 (SBT) | 가상자산이 아닐 가능성 높음 | Crypto-asset 정의 밖 | 돈의 투자 요소가 약함 | 낮음 |

위험도는 세 관할 중 가장 엄격한 쪽을 기준으로 매긴 판단이며, 판례나 당국 확인을 거친 값이 아니다.

## 리스크를 낮추는 설계 레버

가장 강한 레버는 Howey 4요소 중 하나를 구조적으로 끊는 것이고, 가장 확실한 레버는 거래 가능한 토큰을 처음부터 발행하지 않는 것이다. 레버마다 포기하는 것이 있으니 대가와 함께 본다.

| 레버 | 끊는 요소 | 효과 | 대가 |
| --- | --- | --- | --- |
| 1. 거래형 토큰 없이 시작 (ETH 가스 + 양도 불가 포인트) | 전부 | 세 관할 모두에서 증권·가상자산 규제 범위를 거의 벗어난다 | 초기 참여 인센티브와 토큰 자금조달 수단을 잃는다 |
| 2. 서비스 먼저, 토큰 나중 | 타인의 노력 | EU 이용권 면제와 미국 digital tool 논거가 생긴다 | 출시가 늦어진다 |
| 3. 자금은 지분으로, 토큰은 팔지 않기 | 돈의 투자 (토큰 쪽) | 토큰 공모 자체가 사라진다 | 지분 희석, 지분 쪽 증권법은 따로 지켜야 한다 |
| 4. 매출 분배·이자·바이백 약속 금지 | 수익 기대 | 세 관할 공통 최대 위험 신호를 없앤다 | 토큰 가치 서사가 약해진다 |
| 5. 마케팅 규율 (가격·상장·수익 언급 금지) | 수익 기대 | 미국 '구체적 약속'을 피하고 EU Art. 7을 지킨다 | 홍보 문구가 밋밋해진다 |
| 6. 공지 없는 소급 에어드롭, 개인정보 미수집 | 돈의 투자 | 미국 에어드롭 기준과 EU 무상 면제를 함께 충족한다 | Sybil(다중 계정) 방어가 어려워진다 |
| 7. 점진적 탈중앙화와 분리 공시 | 타인의 노력 | 미국 separation 출구가 열린다 | 업그레이드·운영 통제력을 내려놓아야 한다 |
| 8. 지역 차단 (geo-fencing) | 관할 자체 | 준비 안 된 관할의 리스크를 피한다 | 시장이 줄고 VPN 우회 리스크는 남는다 |
| 9. 면제 한도 안 소규모 조달 | 공시 부담 | EU €1M·150명, 미국 제안 $5M 안에서 실험할 수 있다 | 한도 관리 부담, 미국안은 아직 미확정 |

레버 4와 5는 비용이 거의 없어 어떤 초안에도 기본값으로 넣을 만하다. 프로토콜 수수료 소각(burn)은 바이백보다 덜 위험하다고 판단하지만, '가격 상승 장치'로 홍보하는 순간 같은 신호가 된다.

## 초안 6종에 대입

여섯 초안 중 증권성 리스크는 시퀀서 순수익 몫을 주는 Gil의 GIL이 가장 높고, 토큰이 없는 Dari와 학습 모드의 Gnomon이 가장 낮다. 실제 출시는 범위 밖이므로, 아래 판정은 각 라이트페이퍼의 규제 섹션에 넣을 설계 제약으로 읽으면 된다. 초안 내용은 [코인 5종 초안 비교](five-coins/README.md)와 [시간 기반 양자내성 코인 라이트페이퍼](gnomon-litepaper.md) 기준이다.

| 초안 | 토큰 구조 | 증권성 핵심 쟁점 | 증권법 밖에서 더 큰 규제 | 증권성 위험도 |
| --- | --- | --- | --- | --- |
| Gil (L2, AI 에이전트 결제) | GIL: 시퀀서 담보, 순수익 몫, 투표. 투자자 17%. gas는 gUSD | 순수익 몫 권리는 세 관할 공통의 최상위 증권 신호다. 투자자 판매는 투자계약 | gUSD가 스테이블코인 발행으로 해석될 위험 | 높음 |
| Sum (L1, DePIN), v1 주력 | SUM: staking·gas·거버넌스, 투자자 13%. DC: 달러 고정, 양도·환불 불가 이용권 | 투자자 판매와 로드맵 약속이 투자계약을 만든다. 센서·validator 보상은 일의 대가라 방어하기 쉽다 | 위치·개인정보, DC의 선불수단 해당 여부, 소각 공시 | 중간 |
| Encore (L3, 팬덤) | FAN: 거래형, gas·거버넌스. CHEER: 양도 불가 포인트 | FAN을 약속과 함께 팔면 투자계약. CHEER는 규제 범위 밖에 가깝다 | 유료 추첨의 사행성, 팬덤 IP 라이선스 | 중간 |
| Madang (Base 앱, 공공재 펀딩) | v0는 토큰 없이 스테이블코인 지급. MDG는 조건부, 판매 0% | 판매가 없어 '돈의 투자'가 없다. 미리 약속한 보상형 배포만 주의 | 기부금품법 등록, 그랜트 과세 | 낮음 |
| Gnomon (L2, 시간·양자내성) | 학습 모드에서는 토큰 발행 없음, gas는 ETH. GNMN은 자리표시자 | 토큰을 내지 않는 한 쟁점이 없다. 발행하면 빠른 패치 권한 때문에 '분리'가 어렵다 | 운영 주체가 뚜렷해 사업자 규제 대상이 되기 쉽다 | 낮음 |
| Dari (BTC Lightning 송금) | 토큰 없음 | 증권성 질문 자체가 없다 | 해외송금·가상자산이전업 등록, 특금법 신고, travel rule | 낮음 |

증권성 위험도가 낮다고 규제 부담이 작은 것은 아니다. Dari는 증권성이 없지만 인가·등록 부담은 여섯 중 가장 크다. 위험도는 초안의 현재 문안을 기준으로 한 판단이다.

### Sum (v1 주력): 보상은 방어하기 쉽고, 위험은 투자자 판매에 몰려 있다

SUM에서 센서 운영자와 validator에게 가는 보상은 세 관할에서 가장 방어하기 쉬운 부분이고, 투자자 배분 13%와 TGE 전 약속이 증권성 리스크의 대부분을 만든다.

- **일의 대가로 주는 보상 (운영자 35%, staking):** SEC 기업금융국은 2025-09-29 DePIN 프로젝트 DoubleZero에 no-action letter를 냈다. Peirce 위원은 네트워크 규칙에 따라 기여자에게 지급하는 토큰이 투자가 아니라 일의 대가여서 Howey를 충족하지 않는다고 설명했다 ([SEC 성명](https://www.sec.gov/newsroom/speeches-statements/peirce-092925-deep-statement-doublezero-no-action-letter)). 2026-03 해석도 프로토콜 채굴과 staking을 증권 공모로 보지 않는다. 다만 no-action letter는 그 프로젝트의 사실관계에만 적용된다.
- **EU에서는 보상 종류에 따라 갈린다:** validator 보상은 원장 유지·검증 보상으로 Title II에서 빠진다(Art. 4(3)(b)). 센서 운영 보상은 센서 데이터가 '대가'로 읽힐 수 있어 무상 면제에 드는지 불명확하다(내 해석).
- **투자자 13%와 팀의 약속:** 2026-03 해석상 SAFT와 사전판매는 토큰이 증권이 아니어도 증권 공모다. 한국에서는 법 시행 전 합법 경로가 없고, 시행 후에는 백서 신고 대상이다. 공동사업의 결과를 나눠 받는 권리로 읽히면 투자계약증권이 된다.
- **자체 L1이라 '분리'가 설계 목표가 된다:** validator 25명, 재단의 부트스트랩 위임 5%, 재단의 소각 대행은 재단의 핵심 경영 노력으로 읽힐 수 있다. 미국 safe harbor(Rule 400)를 쓰려면 이 역할을 끝내는 조건과 일정이 필요하다.
- **BME 소각은 공시 사건이다:** 한국 법안은 무상분배, 소각, 대량 거래를 즉시 공시 대상으로 둔다. 재단이 소각을 대행하면 일정 자체가 미공개 중요정보가 될 수 있어, 규칙 기반 자동 소각이 유리하다.
- **DC:** 양도·환불이 불가능한 이용권이라 EU crypto-asset 정의 밖에 가깝다. '주로 지급수단으로 쓰이는 가치안정형 자산'이라는 한국 디지털지급토큰 정의와도 거리가 있다는 것이 내 판단이다. 선불전자지급수단 해당 여부는 이번에도 확인하지 못했다.

Sum 라이트페이퍼의 규제 섹션에 넣을 조건은 다음과 같다.

- [ ] 투자금은 지분으로 받는 안을 기본으로 두고, 토큰 배분으로 줄 때는 관할별 사모 면제 범위를 확인한다
- [ ] 보상은 측정 가능한 일(센서 가동, 검증)에만 연동하고 재단 매출과 연동하지 않는다
- [ ] 소각은 재단 재량이 아니라 프로토콜 규칙으로 자동 실행한다
- [ ] 재단 역할(부트스트랩 위임, 업그레이드 권한)의 종료 조건과 일정을 명시한다
- [ ] 센서 하드웨어 판매 문구에서 토큰 수익을 약속하지 않는다
- [ ] DC는 양도·환불 불가를 유지하고, 선불수단 해당 여부를 확인 항목으로 남긴다

### Encore: CHEER는 낮음, FAN은 배포 방식에 달렸다

Encore에서는 CHEER가 세 관할 모두에서 리스크가 낮고, FAN은 배포 방식에 따라 중간에서 높음으로 갈린다. [Fandom Appchain (L3) Litepaper v0](encore-litepaper-v0.md)의 열린 질문인 "FAN이 꼭 필요한가"에 대한 규제 측 답은 "CHEER와 ETH 가스만으로 출발해도 된다"이다.

| 토큰 | 한국 | EU | 미국 | 종합 |
| --- | --- | --- | --- | --- |
| CHEER: 양도 불가 SBT 포인트, 제곱근 가중 응모권 추첨 | 2차 거래 불가라 가상자산이 아닐 가능성 높음. 수익 권리가 없어 증권 아님 | 이전 불가라 crypto-asset 정의 밖 | 돈을 내고 사지 않으면 투자계약 아님. 성격상 digital tool | 낮음 |
| FAN: 거래형 ERC-20, 가스와 거버넌스, 공급량 10억 개(예시) | 지금은 가상자산, 법 시행 후 디지털자산. 판매하면 백서 신고. 매출 연동 보상이면 증권 위험 | 기타 암호자산. 공개 판매나 상장에 백서 필요 | 자산은 commodity나 tool일 수 있지만, 약속을 붙인 판매는 증권 공모 | 중간\~높음 |

#### CHEER의 함정 세 가지

1. **돈으로 살 수 있게 하면 성격이 바뀐다.** 유료 응모 추첨은 사행성(복권) 규제로, 결제 기능은 선불전자지급수단 규제로 번질 수 있다. 증권법 밖의 리스크다.
2. **"CHEER가 나중에 FAN으로 바뀐다"는 문장 하나가 위험하다.** 미국 기준으로 사용을 유도하는 사전 공지 에어드롭이 되고, CHEER의 안전성을 FAN의 리스크에 묶어 버린다.
3. **Litepaper 자체가 공지가 될 수 있다.** 공개 문서에 FAN 배포 계획을 확정해 적지 않는 편이 안전하다고 판단한다.

#### FAN을 유지한다면: v1 체크리스트

- [ ] 공개 사전판매(presale) 없음. 초기 자금은 지분 투자로 조달
- [ ] 매출 분배, 스테이킹 이자, 바이백 약속 없음
- [ ] 배포는 공지 없는 소급 에어드롭, 개인정보 미수집
- [ ] 한국 거주자 대상 판매·마케팅은 기본법 시행 전까지 차단
- [ ] EU 상장에 대비해 MiCA 백서 초안 준비
- [ ] 업그레이드 키·트레저리를 타임락·DAO로 넘기는 기준을 내부에서 정의하고, 완료되면 분리 공시

### Gil · Madang · Gnomon · Dari: 라이트페이퍼의 '미확인' 항목 정리

각 초안의 법·규제 메모에 '미확인'으로 남아 있던 항목 중 이번 조사로 답이 나온 것이다.

- **Gil, GIL 수익 분배의 증권성:** 위험하다. '시퀀서 순수익 몫을 받을 권리'는 금융위가 꼽는 증권 신호(사업 성과에 따른 배당)이자 EU의 주식형 권리다. 미국에서도 팀이 운영하는 단일 시퀀서(v0)의 수익을 나누면 타인의 노력에 기댄 수익이 된다. 수익 몫을 스테이커가 직접 시퀀싱을 수행하는 v1 이후로 미루고, '몫'이 아니라 수행한 일의 수수료로 설계하면 검증 보상에 가까워진다.
- **Gil, gUSD:** 달러에 1:1로 고정된 자체 브랜드 토큰은 EU에서 EMT, 미국에서 payment stablecoin, 한국에서 디지털지급토큰 발행으로 해석될 수 있고, 세 곳 모두 인가받은 발행인만 허용한다. 미국 2026-03 해석이 1:1 래핑을 증권으로 보지 않는 것과 스테이블코인 발행 규제는 별개다. 기존 인가 스테이블코인을 그대로 gas로 쓰는 편이 안전하다는 것이 내 판단이다.
- **Madang, 판매 없는 보상형 배포:** 한국에서 '취득권유'에 해당하는지는 시행령에 위임돼 여전히 미정이다. EU는 무상이면 Title II 밖이지만 개인정보나 다른 대가를 받으면 무상이 아니다. 미국에서 일의 대가로 주는 배포는 에어드롭 기준이 아니라 DoubleZero식 '일의 대가' 논리로 따져야 한다. MDG 판매 0%와 v0 무토큰은 세 관할 모두에서 가장 방어하기 쉬운 구조다.
- **Madang, 해외 USDC 지급:** 한국 법안은 외국 스테이블코인을 금융위 신고와 국내 지점 등록을 거친 것만 국내에서 발행·상환·상장하게 한다. 앱이 Base 위 USDC로 지급하는 행위 자체가 막히는지는 확인하지 못했다.
- **Gnomon, 빠른 패치와 탈중앙의 충돌:** 긴급 패치 lane과 Security Council은 안전에는 좋지만 '특정인이 스마트계약 변경에 영향을 줄 수 있는' 구조다. 한국 법안의 DeFi 적용 제외와 EU의 '완전한 탈중앙' 제외를 쓸 수 없고, 미국 safe harbor의 '핵심 노력 종료'와도 충돌할 수 있다. GNMN을 발행하지 않고 gas를 ETH로 받는 학습 모드 결정은 규제 면에서도 일관된다.
- **Dari:** 토큰이 없어 증권성 쟁점은 없다. 법안이 시행되면 고객의 BTC를 다루는 사업은 특금법 신고 대신 매매·중개·보관업 인가 대상이 되고, 자기자본 요건은 20억원 이상(대통령령)이다.

## 자기 피드백과 2027 시나리오

이 지도는 2026-12-14 스냅샷이고, 세 관할 모두 12개월 안에 다시 움직인다. 아래는 이 분석의 약점과 다가오는 관문이다.

### 자기 피드백

- **출처의 질:** 한국 법안은 원문이 아니라 금융위 보도자료, 로펌 해설, 보도로 확인했다. 백서 면제 사유를 포함해 388개 조문이 하위법령에 위임돼 실제 의무는 달라질 수 있다.
- **내구성:** 미국 판단의 핵심 근거는 법률이 아니라 해석과 제안 규칙이다. 다음 SEC나 법원이 뒤집을 수 있어 장기 설계의 기반으로는 약하다.
- **범위의 빈칸:** 증권성만 봤다. 추첨의 사행성, 선불전자지급수단, AML·travel rule, 세금, 개인정보·위치정보, IP 라이선스는 별도 검토가 필요하다.
- **권고의 편향:** 판정이 리스크 최소화 쪽으로 기울어 있다. 목적이 학습과 포트폴리오이므로, GIL의 수익 몫처럼 위험한 설계도 지우기보다 '왜 위험한지'를 문서화하는 편이 가치가 크다.
- **초안 대입의 한계:** 여섯 초안의 판정은 각 문서의 현재 문안만 보고 내린 것이다. 배분 비율과 일정은 모두 설명용 가정이라, 숫자가 바뀌면 판정도 바뀐다.
- **반대 논리:** 미국 해석은 "대부분의 토큰은 증권이 아니다"라는 쪽으로 열렸다. 지나치게 보수적으로 설계하면 2027년 이후 열리는 기회를 놓칠 수 있다.

### 2027 관문

> 그림 생략 (Markdown 판): 토큰 발행 재검토의 관문은 한국 기본법 통과와 미국 면제 규칙 채택이다 (2027 규제 관문 · 3개 관할)
한국 기본법 통과와 미국 Regulation Crypto Assets 채택이 둘 다 확인되는 시점이, 어느 초안이든 토큰 발행을 다시 검토할 합리적인 트리거다.

## 출처

2026-12-14에 직접 열어 확인한 페이지다. 로펌 해설과 언론 보도는 원문의 요약이므로, 실제 결정 전에는 법안과 규칙 원문을 확인해야 한다.

**한국**

- 금융위원회, [「디지털자산업의 혁신과 이용자 보호에 관한 법률」 제정안 입법 추진](https://fsc.go.kr/po010105/88199) (2026-11-24)
- 법무법인 린, [제정안의 주요 내용과 실무상 유의사항](https://www.lawtimes.co.kr/news/articleView.html?idxno=230887) (법률신문, 2026-12-10)
- 파이낸셜뉴스, [규제에 막히고 정쟁에 밀리고…갈 길 먼 디지털자산기본법](https://www.fnnews.com/news/202612141056499320) (2026-12-14)
- 블록미디어, [결국 해 넘기나…디지털자산법, 임시국회 처리도 '가시밭길'](https://www.blockmedia.co.kr/archives/1176812) (2026-12-09)
- 블록미디어, [디자법 해부①: 국내서도 코인 발행 길 열린다](https://www.blockmedia.co.kr/archives/1169826) (2026-11-24)
- 쿠키뉴스, [국내 ICO 허용 추진…발행부터 상장까지 공시 의무화](https://www.kukinews.com/article/view/kuk202611240113) (2026-11-24)
- 전자신문, [9년 만에 국내 코인 발행(ICO) 허용](https://www.etnews.com/20261124000374) (2026-11-24)
- 데일리안, [IPO 하듯 ICO 가능해진다…단 '조건부'로](https://www.dailian.co.kr/news/view/1718944/IPO-%ED%95%98%EB%93%AF-ICO-%EA%B0%80%EB%8A%A5%ED%95%B4%EC%A7%84%EB%8B%A4%EB%8B%A8-%EC%A1%B0%EA%B1%B4-2026)
- 디지털애셋, [디지털자산법 국회 발의 임박...12월 3일 공청회](https://www.digitalasset.works/news/articleView.html?idxno=44587)
- 녹색경제신문, [디지털자산기본법 정부안 25일 공개](https://www.greened.kr/news/articleView.html?idxno=354472) (2026-11-12)
- 법률신문, [토큰증권(STO) 관련 전자증권법 및 자본시장법 개정안 국회 본회의 통과](https://www.lawtimes.co.kr/news/articleViewAmp.html?idxno=215101) (2026-01-19)
- 금융위원회, [토큰 증권 발행·유통 규율체계 정비방안](https://www.fsc.go.kr/po010105/79386) (2023-02-06)
- 금융위원회, [NFT의 가상자산 해당 여부 판단 가이드라인](https://www.fsc.go.kr/po010107/82418) (2024-06-10)

**EU**

- ESMA Interactive Single Rulebook, MiCA [Art. 4](https://www.esma.europa.eu/publications-and-data/interactive-single-rulebook/mica/article-4-offers-public-crypto-assets-other), [Art. 13](https://www.esma.europa.eu/publications-and-data/interactive-single-rulebook/mica/article-13-right-withdrawal), [Art. 15](https://www.esma.europa.eu/publications-and-data/interactive-single-rulebook/mica/article-15-liability-information-given)
- ESMA, [ESMA releases last policy documents to get ready for MiCA](https://www.esma.europa.eu/press-news/esma-news/esma-releases-last-policy-documents-get-ready-mica) (2024-12-17)
- ESMA, [Response to the EC consultation on the MiCA review](https://www.esma.europa.eu/sites/default/files/2026-09/ESMA75-113276571-1721_Response_to_the_EC_consultation_MiCA_regulation_review.pdf) (2026-09-30)
- The TRADE, [ESMA calls for MiCA changes in response to European Commission consultation](https://www.thetradenews.com/esma-calls-for-mica-changes-in-response-to-european-commission-consultation/) (2026-10-02)
- Deloitte, [ESMA clarifies which crypto assets might qualify as financial instruments in the EU](https://www.deloitte.com/lu/en/Industries/investment-management/perspectives/ESMA-clarifies-which-crypto-assets-might-qualify-as-financial-instruments-in-the-EU.html)

**미국**

- SEC, [SEC Clarifies the Application of Federal Securities Laws to Crypto Assets](https://www.sec.gov/newsroom/press-releases/2026-30-sec-clarifies-application-federal-securities-laws-crypto-assets) (보도자료 2026-30, 2026-03-17)
- SEC, [SEC Proposes New Regulation Crypto Assets](https://www.sec.gov/newsroom/press-releases/2026-76-sec-proposes-new-regulation-crypto-assets) (보도자료 2026-76, 2026-08-18)
- DLA Piper, [SEC and CFTC issue interpretive release on crypto: Top points](https://www.dlapiper.com/en/insights/publications/2026/03/sec-and-cftc-issue-interpretive-release-on-crypto) (2026-04-01)
- Davis Wright Tremaine, [SEC Proposes New Rules for Investment Contracts Involving Crypto Assets](https://www.dwt.com/blogs/financial-services-law-advisor/2026/08/sec-regulation-crypto-assets-proposal) (2026-08-26)
- Astraea, [SEC Innovation Exemption and Token Safe Harbor: A Founder's Guide](https://astraea.law/insights/sec-innovation-exemption-founders-guide) (2026-12-10 갱신)
- DeFi Rate, [CLARITY Act Update: Senate Status, Odds & Timeline](https://defirate.com/odds/clarity-act/) (2026-12-13)
- Crypto Briefing, [SEC and CFTC advance crypto rules for 2027 after Congress stalls on market structure](https://cryptobriefing.com/sec-cftc-advance-crypto-rules-2027/)

* SEC, [Commissioner Peirce statement on the DoubleZero no-action letter](https://www.sec.gov/newsroom/speeches-statements/peirce-092925-deep-statement-doublezero-no-action-letter) (2025-09-29)
