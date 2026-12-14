# 시간 기반 양자내성 코인 라이트페이퍼 (초안)

작성일: 2026-12-14

## 한눈에 보기 (TL;DR)

그노몬(Gnomon, 가칭)은 이더리움에 정산하는 **L2 ZK 롤업(STARK 기반)**이고, "시간"을 브랜드가 아니라 **안전장치 자체**로 씁니다. 그노몬은 해시계에서 그림자를 드리워 시간을 읽게 해 주는 막대입니다. 빠른 패치와 안전의 충돌은 "모든 권한에 시계를 단다"는 원칙으로 풉니다.

- **레이어:** L2. 신생 L1은 자체 경제적 보안이 약하고, L3는 의존하는 체인이 하나 더 늘어 안전 우선 원칙과 맞지 않습니다.
- **시간 메커니즘:** 3단 업그레이드 레인(즉시 정지, 긴급 패치, 7일 이상 대기하는 정규 업그레이드), 서명 방식마다 만료일을 다는 암호 유효기간(crypto expiry), 시간 금고(time vault)와 예약 트랜잭션, 해시 체인 기반의 검증 가능한 시계.
- **양자내성:** 사용자 계정 기본값은 기존 서명과 ML-DSA-44(FIPS 204)를 함께 쓰는 하이브리드입니다. 증명 시스템은 해시 기반 STARK입니다. 단, 이더리움 L1 자체가 양자내성으로 바뀌기 전(이더리움 재단 목표 2029년)까지는 완전한 양자내성이 아닙니다.
- **수익:** 시퀀서 마진(L2 수수료에서 L1 데이터·정산 비용과 증명 비용을 뺀 값)이 본체이고, 예약 실행 프리미엄과 타임스탬프 API가 부가 수익입니다. 수수료의 고정 비율을 보안 예산에 묶습니다.
- **가장 큰 약점:** 수요 없는 L2는 수익이 나지 않습니다. 그래서 체인을 띄우기 전에 기존 L2 위 스마트 컨트랙트로 시간 금고와 예약 실행 수요부터 검증합니다.

이 문서는 기술 기획 초안이며 투자 조언이 아닙니다. 수치 중 "제안값"으로 표시한 것은 검증 전 설계 파라미터입니다.

## 개념 사전

이 문서를 읽는 데 필요한 용어 17개를 "이 설계에서 어디에 쓰이는지"와 함께 정리했습니다. 처음 보는 용어가 나오면 이 표로 돌아오면 됩니다.

| 용어 | 한 줄 설명 | 이 설계에서의 역할 |
| --- | --- | --- |
| L1 (Layer 1) | 자체 검증자와 합의로 돌아가는 기본 블록체인. 예: 이더리움, 비트코인 | 그노몬이 최종 정산과 자산 보관을 맡기는 곳(이더리움) |
| L2 롤업 (rollup) | 거래를 L1 밖에서 처리하고 결과와 증명만 L1에 올리는 체인 | 그노몬 자체의 형태 |
| L3 | L2 위에 다시 올린 체인. 더 싸지만 의존 단계가 하나 늘어남 | 안전 우선 원칙 때문에 채택하지 않음 |
| ZK / 유효성 증명 (validity proof) | "이 계산이 맞다"를 수학적으로 증명해 L1이 재계산 없이 확인 | L2 상태 전이가 올바른지 보증 |
| STARK | 해시 함수만으로 만드는 ZK 증명 방식. 신뢰 설정(trusted setup) 불필요 | 양자 컴퓨터에 강한 증명 시스템으로 선택 |
| 시퀀서 (sequencer) | L2에서 거래 순서를 정해 블록을 만드는 운영자 | 수수료를 받는 주체, 수익의 원천 |
| DA (data availability) | 누구나 체인 상태를 재구성할 수 있도록 데이터를 공개 보관하는 것 | L1 비용의 큰 부분. 상태 변화분(state diff)만 올려 절감 |
| 계정 추상화 (account abstraction, AA) | 계정이 서명 검증 규칙을 스스로 정하는 구조 | 서명 방식을 주소 변경 없이 양자내성으로 교체 |
| 프리컴파일 (precompile) | 체인에 내장된 고속 함수. 같은 연산을 컨트랙트로 짤 때보다 훨씬 쌈 | ML-DSA, SLH-DSA 서명 검증을 저렴하게 |
| 타임락 (timelock) | 결정과 실행 사이에 강제로 두는 대기 시간 | 모든 업그레이드에 "빠져나갈 시간"을 보장 |
| 보안 위원회 (Security Council) | 비상시 빠르게 행동하는 다중서명 위원회 | 긴급 정지와 긴급 패치 권한 보유 |
| 탈출 창 (exit window) | 원치 않는 업그레이드가 적용되기 전 사용자가 자산을 빼낼 수 있는 기간 | 정규 업그레이드는 최소 7일 |
| Stage 0/1/2 | ETHBEAT(구 L2BEAT)가 롤업의 탈중앙화 성숙도를 매기는 3단계 | 메인넷 출시 시 Stage 1 충족이 목표 |
| PQC (post-quantum cryptography) | 양자 컴퓨터로도 깨기 어렵다고 보는 새 암호. NIST가 표준화 | 사용자 서명과 복구 키에 적용 |
| ML-DSA / FN-DSA / SLH-DSA | NIST 양자내성 서명 3종. 격자 기반 2종(ML-DSA, FN-DSA=Falcon)과 해시 기반 1종(SLH-DSA) | ML-DSA는 기본 서명, SLH-DSA는 복구 키 |
| 하이브리드 서명 | 기존 서명과 양자내성 서명을 둘 다 요구하는 방식 | 어느 한쪽이 깨져도 계정이 안전 |
| VDF (verifiable delay function) | 계산에 일정 시간이 반드시 걸리고, 결과는 빨리 검증되는 함수 | "시간이 흘렀음"을 증명. 양자 취약한 방식은 배제 |

추가로 Q-Day는 실용적인 양자 컴퓨터가 현행 공개키 암호를 깨는 날을 가리키는 업계 표현입니다.

## 요구사항 해석과 설계 원칙

요구 다섯 가지를 우선순위로 세우면 안전 > 빠른 보안 패치 > 수익 > 시간 > 양자내성이고, 둘이 충돌하면 앞의 것이 이깁니다. "안전이 가장 중요"라는 말을 최상위 제약으로, "양자 저항도 있으면 좋음"을 선택 목표로 읽었습니다.

| 요구 | 측정 가능한 형태로 바꾸면 | 설계 대응 |
| --- | --- | --- |
| 안전 최우선 | 운영자나 거버넌스가 실수하거나 공격당해도 사용자가 자산을 빼낼 수 있다 | 출시 때부터 Stage 1, 탈출 창 7일 이상, L1 강제 포함(forced inclusion) |
| 빠른 보안 패치 | 치명적 버그 발견 후 몇 시간 안에 피해 확산을 멈춘다 | 즉시 정지 레인 + 범위가 좁은 긴급 패치 레인 |
| 수익 | 수수료 수입이 운영·보안 비용을 넘는다 | 시퀀서 마진 + 시간 기반 부가 서비스 |
| 시간 키워드 | 시간을 빼면 메커니즘이 작동하지 않는다 | 시간 잠금 업그레이드, 암호 유효기간, 시간 금고, 예약 실행, 검증 가능한 시계 |
| 양자내성 | Q-Day 이후에도 사용자 서명을 위조할 수 없다 | 하이브리드 PQ 계정, 해시 기반 복구 키, STARK 증명 |

### 다섯 가지 설계 원칙

1. **모든 권한에는 시계가 달린다 (Every power has a clock).** 권한이 클수록 실행 전 대기 시간이 길고, 즉시 쓸 수 있는 권한은 범위와 지속 시간이 좁습니다.
2. **의존하는 시스템 수를 최소화한다.** 신뢰해야 하는 외부 체인, 브리지, 위원회가 하나 늘 때마다 공격 표면도 늘어납니다.
3. **암호는 교체 가능한 부품이다 (crypto agility).** 서명 방식은 영구 선택이 아니라 만료일이 있는 부품으로 다룹니다.
4. **보안은 예산이다.** 수수료 수입의 고정 비율을 감사와 버그 바운티에 먼저 배정합니다.
5. **수요 검증이 먼저, 체인은 나중이다.** 체인 인프라는 비싸고 되돌리기 어려우므로, 시간 기능의 수요를 앱 수준에서 먼저 확인합니다.

## 레이어 선택: L2 ZK 롤업

그노몬은 이더리움에 정산하는 L2 ZK 롤업이며, 증명은 STARK 계열을 씁니다. 안전과 빠른 패치를 동시에 만족하는 레이어는 L2뿐이고, 양자내성은 L1이 더 유리하지만 우선순위가 가장 낮아서 양보했습니다.

| 기준 | 새 L1 | L2 롤업 (선택) | L3 |
| --- | --- | --- | --- |
| 안전 (누가 자산을 지키나) | 자체 검증자. 신생 코인은 스테이킹 가치가 작아 공격 비용이 낮음 | 이더리움 검증자가 최종 정산을 지킴 | L2와 그 L2의 거버넌스에 이중 의존 |
| 보안 패치 속도 | 하드포크 필요. 검증자 다수가 노드를 업데이트해야 함 | 위원회 다중서명으로 수 시간 내 가능 | 빠르지만 L2가 멈추면 함께 멈춤 |
| 양자내성 통제권 | 합의까지 전부 직접 설계 가능 | 계정·증명은 통제, L1 정산은 이더리움에 의존 | L2와 L1 둘 다에 의존 |
| 수익 구조 | 블록 보상·수수료. 검증자에게 많이 나감 | 시퀀서 마진이 운영자에게 남음 | 시퀀서 마진, 비용은 가장 낮음 |
| 구축 난이도 | 가장 높음 (합의, 네트워크, 검증자 모집) | 중간 (검증된 스택 위에 구축) | 가장 낮음 |

### 왜 낙관적 롤업이 아니라 ZK(STARK)인가

세 가지 이유로 STARK 기반 유효성 롤업을 기본안으로 둡니다.

1. **증명 자체가 양자에 강합니다.** STARK는 해시 함수에만 기대므로, 페어링 기반 SNARK처럼 양자 컴퓨터에 깨지는 가정이 없습니다.
2. **큰 양자내성 서명이 L1 데이터 비용으로 번지지 않습니다.** 유효성 롤업은 서명 검증을 증명 안에서 끝내고 L1에는 상태 변화분만 올립니다. ML-DSA 서명(2,420바이트)이 Ed25519(64바이트)보다 약 38배 크다는 부담이 DA 비용이 아니라 증명 계산으로 옮겨 갑니다. 이 부분은 스택 구조에서 나온 추론이며, 실제 스택에서 측정이 필요합니다.
3. **출금이 빠릅니다.** 낙관적 롤업은 이의 제기 기간(보통 7일)을 기다려야 하지만, 유효성 롤업은 증명이 L1에서 검증되면 끝납니다.

### 자체 L2라서 얻는 것: 프리컴파일 통제권

자체 L2는 양자내성 서명 검증을 체인에 내장(precompile)할 수 있습니다. 선례로 P256 서명 프리컴파일(RIP-7212)은 검증 1회에 3,450가스인데, 컨트랙트 구현은 가장 싼 경우도 약 69,000가스였습니다 ([Alchemy](https://www.alchemy.com/overviews/what-is-rip-7212)). 같은 방식으로 ML-DSA와 SLH-DSA 검증을 저렴하게 만들 수 있고, 이는 토큰만 발행하는 방식으로는 불가능합니다.

### 스택 선정 기준 (Phase 0에서 결정)

특정 스택은 아직 고르지 않았고, 아래 다섯 기준을 모두 만족하는 것을 고릅니다.

1. L1 검증 컨트랙트가 해시 기반 증명을 직접 검증하거나, 페어링 기반 래핑을 걷어낼 계획이 공개되어 있다.
2. 계정 추상화가 프로토콜 기본 기능이다.
3. 운영자가 프리컴파일을 추가할 수 있다.
4. Stage 1 거버넌스 컨트랙트(위원회, 타임락)가 이미 운영 중이다.
5. 외부 감사를 받았고, 실제 자금이 걸린 메인넷 운영 이력이 있다.

후보군은 크게 둘입니다. Cairo 기반 Starknet 계열은 STARK와 기본 AA를 갖췄고, OpenZeppelin이 Falcon-512 검증기를 실험 중입니다(감사 전, [README](https://raw.githubusercontent.com/OpenZeppelin/cairo-pq-verifiers/bece5c0/README.md)). EVM 계열 ZK 스택은 개발자 생태계가 넓지만, 양자내성 프리컴파일을 직접 추가해야 합니다.

## 시간 메커니즘: 시간을 안전장치로 쓰기

그노몬에서 시간은 세 가지 일을 합니다. 권한을 늦춰 사용자에게 빠져나갈 시간을 주고(안전), 암호에 만료일을 달아 양자 이전을 일정으로 관리하고(양자내성), 미래 실행과 시각 증명을 상품으로 팝니다(수익). 시간을 빼면 일곱 가지 메커니즘 중 어느 것도 작동하지 않습니다.

| 메커니즘 | 작동 방식 | 지키거나 만드는 것 | 양자내성 | 도입 시점 |
| --- | --- | --- | --- | --- |
| 시간 잠금 업그레이드 | 정지, 긴급 패치, 정규 업그레이드의 3단 레인. 권한이 클수록 대기가 길다 (아래 업그레이드 섹션) | 빠른 패치와 사용자 탈출권의 양립 | 해당 없음 (거버넌스 규칙) | 메인넷 출시 |
| 암호 유효기간 (crypto expiry) | 서명 방식마다 도입일, 비권장일, 금지일을 체인 레지스트리에 기록. 긴급 레인으로 날짜를 앞당길 수 있음 | 양자 이전을 "그날"이 아니라 일정으로 관리 | 핵심 장치 | 메인넷 출시 |
| 시간 금고 (time vault) | 설정한 금액 이상 출금은 대기 시간(제안값 24\~72시간)을 거치고, 그 사이 보호자 키로 취소 가능 | 키 도난, 피싱 피해 차단 | 복구 키는 해시 기반 SLH-DSA | 메인넷 출시 |
| 예약 트랜잭션 (chrono-tx) | 미래 블록이나 시각에 실행될 거래를 미리 등록하고 수수료를 선불 | 정기 결제, 분할 매수, 상속 스위치. 수익원 | 해당 없음 | 메인넷 출시 |
| 시간가중 거버넌스 | 투표권 = 토큰 수 × 잠금 기간 비율. 오래 묶을수록 강함 | 단기 자금으로 거버넌스를 탈취하는 공격의 비용 증가 | 해당 없음 | 메인넷 출시 |
| 검증 가능한 시계 | 시퀀서가 해시 체인 "틱"을 연속 생성하고 L1 블록에 고정, STARK로 압축 증명 | 타임스탬프 증명 API(수익), 순서 조작 감시 | 해시 기반이라 양자 친화적. 순차성의 양자 안전성은 연구 과제 | 2단계 |
| 시간 잠금 암호화 멤풀 | 거래를 정해진 시각까지 암호화해 앞지르기(MEV) 차단 | 공정한 순서 | 현재 방식은 양자 취약 → 보류 | 보류 |

시간가중 투표권은 커브(Curve)의 vote-escrow 모델과 같은 계열이며, 계산식은 아래와 같습니다. b는 잠근 토큰 수, t\_lock은 잠금 기간, t\_max는 최대 잠금 기간(제안값 2년)입니다.

```latex
V = b \times \frac{\min(t_{lock},\, t_{max})}{t_{max}}
```

### 왜 고전적 VDF와 시간 잠금 암호화는 뺐는가

"시간" 테마의 대표 기술 두 가지가 양자내성과 정면으로 충돌하기 때문입니다.

- **RSA군·클래스군 기반 VDF:** 이 VDF들은 "차수를 모르는 군"에 안전성을 기댑니다. 그런데 양자 알고리즘은 유한 아벨군의 차수를 다항 시간에 계산할 수 있어 순차성이 무너집니다 ([CWI 서베이](https://ir.cwi.nl/pub/31559/Imaginary-Quadratic-Class-Groups-and-a-Survey-of-Time-Lock-Cryptographic-Applications.pdf)). 양자내성 VDF는 2023년에도 "약한 VDF" 수준의 연구 단계였습니다 ([Decru·Maino·Sanso](https://eprint.iacr.org/2023/1197)).
- **drand tlock 같은 시간 잠금 암호화:** drand 공식 문서가 직접 "양자내성이 아니며, 양자 컴퓨터가 장기 봉인 암호문도 풀 수 있다"고 밝힙니다. 널리 쓰이는 양자내성 임계 IBE도 아직 없다고 적었습니다 ([drand 문서](https://docs.drand.love/docs/timelock-encryption/)).

대신 해시 체인을 씁니다. 솔라나의 Proof of History처럼 SHA-256을 이전 출력에 계속 다시 넣으면 병렬화할 수 없는 시간 흐름의 기록이 생깁니다 ([Solana](https://solana.com/pt/news/proof-of-history--a-clock-for-blockchain)). 여기에 STARK 증명을 붙이면 검증이 빨라지며, 스타크웨어는 이 방식의 VDF(VeeDo)를 2020년 이더리움 메인넷에 개념 증명으로 올렸습니다 ([StarkWare](https://medium.com/starkware/presenting-veedo-e4bbff77c7ae)). 다만 증명기는 양자내성이지만 반복 함수 자체의 양자 사전계산 저항성은 미해결 과제로 남아 있습니다 ([ethresear.ch](https://ethresear.ch/t/stark-based-vdfs/8052)).

## 양자내성: 2026년 12월 현황과 선택

그노몬의 기본 계정은 기존 서명과 ML-DSA-44를 함께 요구하는 하이브리드이고, 복구 키는 해시 기반 SLH-DSA입니다. 서명 표준 중 최종 확정된 것은 ML-DSA(FIPS 204)와 SLH-DSA(FIPS 205)뿐이고, FN-DSA(Falcon, FIPS 206)는 아직 초안이기 때문입니다.

### 위협은 얼마나 가까운가

- 2026년 3월 31일 구글 연구진은 256비트 타원곡선 암호(ECDLP-256)를 논리 큐비트 1,200\~1,450개, 물리 큐비트 50만 개 미만으로 수 분 안에 풀 수 있다는 추정을 냈습니다. 이전 추정보다 물리 큐비트가 약 20분의 1로 줄었습니다 ([Google Research](https://research.google/blog/safeguarding-cryptocurrency-by-disclosing-quantum-vulnerabilities-responsibly/)).
- 2026년 10월 27일 확정된 NIST IR 8547은 ECDSA와 EdDSA를 2030년 이후 비권장, 2035년 이후 금지로 정했습니다. 2024년 초안보다 비권장 대상이 넓어졌습니다 ([PostQuantum.com](https://postquantum.com/security-pqc/nist-ir-8547-final/)).

### 서명 방식 비교

크기는 바이트 단위이고, 가스는 이더리움 스마트 컨트랙트로 검증할 때의 공개 측정값입니다. 그노몬은 자체 프리컴파일로 이 비용을 크게 낮출 계획입니다.

| 방식 | 표준 상태 | 공개키 (B) | 서명 (B) | EVM 검증 비용 | 그노몬에서의 역할 |
| --- | --- | --- | --- | --- | --- |
| Ed25519 (현행 방식 예시) | 현행. 2030년 이후 비권장 | 32 | 64 | 해당 없음 | 하이브리드의 고전 쪽. 양자에 취약 |
| [ML-DSA-44](https://blog.cloudflare.com/ml-dsa-will-have-to-do/) | FIPS 204 최종 (2024년 8월) | 1,312 | 2,420 | 약 123만 가스 ([Fireblocks, 2026년 9월](https://www.kucoin.com/news/flash/ethereum-s-post-quantum-signature-verification-cost-drops-6-6x-to-1-23m-gas)) | 기본 서명 |
| [FN-DSA-512 (Falcon)](https://www.encryptionconsulting.com/education-center/fn-dsa-fips-206/) | FIPS 206 초안 (2025년 8월 승인 요청, 최종은 2026년 말\~2027년 초 예상) | 897 | 666 | 약 45만 가스 (ZKNox 실험 브랜치), 메인 브랜치 NIST 호환판 약 380만 ([ETHFALCON](https://raw.githubusercontent.com/ZKNoxHQ/ETHFALCON/main/README.md)) | 최종 표준 후 선택 옵션 |
| [SLH-DSA-128s](https://blog.cloudflare.com/another-look-at-pq-signatures/) | FIPS 205 최종 (2024년 8월) | 32 | 7,856 | 공개 측정값 못 찾음 | 복구 키와 금고 취소 키 |

Falcon은 가장 작지만 서명 단계에서 부동소수점 연산을 쓰고, 부채널(side-channel)에 안전하게 구현하기 어렵다는 지적이 있습니다 ([Cloudflare](https://blog.cloudflare.com/ml-dsa-will-have-to-do/)). 지갑 소프트웨어에서 키가 새는 위험을 피하려고 기본값을 ML-DSA로 둡니다.

### 다른 체인은 어디까지 왔나

| 체인 | 2026년 현황 | 목표 시점 |
| --- | --- | --- |
| [Algorand](https://algorand.co/blog/algorand-targets-broad-quantum-resilience-by-2027) | 2022년부터 Falcon 기반 State Proof 운영. 2026년 8월 v5.0.0으로 메인넷 Falcon-1024 계정 도입 | 2027년 말 광범위 양자내성 |
| [Ethereum](https://thequantuminsider.com/2026/11/27/ethereum-shift-hash-based-signatures-post-quantum-security/) | 합의 계층 BLS를 해시 기반 서명(leanXMSS)으로 교체 예정. 실행 계층은 AA와 프리컴파일로 이전. 10개 이상 클라이언트 팀이 주간 PQ 데브넷 운영 ([CoinDesk](https://www.coindesk.com/tech/2026/03/25/ethereum-foundation-prepares-for-quantum-threat-with-new-cryptography-roadmap)) | 재단 내부 목표 2029년 12월 |
| [Bitcoin](https://cointelegraph.com/features/bitcoin-s-quantum-upgrade-path-what-bip-360-changes-and-what-it-does-not) | BIP-360(P2MR)이 공개키 노출을 줄이는 출력 타입을 제안. 양자내성 서명 자체는 아직 없음 | 정해지지 않음 |

DefiLlama의 양자 준비도 추적기에서 "메인넷 기본값" 단계에 도달한 체인은 아직 하나도 없고, 가장 앞선 체인들도 "메인넷 선택 적용" 단계입니다 ([DefiLlama](https://defillama.com/quantum-readiness/algorand)). 즉 그노몬이 기본값을 PQ 하이브리드로 잡으면 그 자체로 차별점이 됩니다.

### 그노몬의 양자 대응 설계

1. **하이브리드 기본 계정.** 고전 서명과 ML-DSA-44 둘 다 통과해야 거래가 유효합니다. 새 PQ 방식도 깨질 수 있다는 점에 대비한 보험입니다.
2. **해시 기반 복구 키 사전 등록.** 계정을 만들 때 SLH-DSA 복구 키의 해시를 함께 기록해 둡니다. 비탈릭의 2024년 제안처럼, 긴급 시 "이 계정의 해시 비밀을 안다"는 증명으로 소유권을 옮길 수 있습니다 ([ethresear.ch](https://ethresear.ch/t/how-to-hard-fork-to-save-most-users-funds-in-a-quantum-emergency/18901)).
3. **암호 유효기간 레지스트리.** 고전 단독 서명의 비권장·금지 일정을 NIST IR 8547(2030년, 2035년)에 맞춰 체인에 기록합니다. 양자 공격 징후가 보이면 긴급 레인으로 날짜를 앞당깁니다.
4. **프리컴파일.** ML-DSA와 SLH-DSA 검증을 체인에 내장하고, Falcon은 FIPS 206 최종 발표 후 추가합니다.
5. **남는 의존성.** 브리지의 최종 안전은 이더리움의 양자 이전에 달려 있습니다. 이 부분은 그노몬이 통제할 수 없으며, 자기비판 섹션에서 다룹니다.

## 업그레이드와 보안 패치 거버넌스

업그레이드 권한은 세 레인으로 나뉘고 레인마다 다른 시계가 달립니다. 대기 없이 쓸 수 있는 권한은 정지와 공개된 버그 패치뿐이며, 그 밖의 모든 변경은 사용자가 빠져나갈 수 있는 7일 이상의 대기를 거칩니다.

> 그림 생략 (Markdown 판): 모든 권한에 시계가 달린다: 즉시 권한은 좁고 짧게, 큰 권한은 오래 기다린다 (업그레이드 3단 레인 · 결정 주체, 대기 시간, 권한 범위)
레인 0과 1은 즉시 움직이는 대신 범위가 좁고 기한이 있으며, 레인 2는 범위가 넓은 대신 사용자에게 떠날 시간을 줍니다. 이 구조는 ETHBEAT(구 L2BEAT) Stage 1 요건, 즉 위원회 밖에서 시작된 업그레이드는 7일 이상의 탈출 창을 둬야 한다는 규칙을 그대로 따릅니다 ([ETHBEAT](https://ethbeat.org/stages)).

### 보안 위원회 구성 (제안값)

- **9명 중 7명 서명(약 78%):** Stage 1의 75% 기준을 넘깁니다. L2BEAT의 위원회 요건인 8명 이상, 외부 위원 50% 이상, 명단 공개도 함께 따릅니다 ([L2BEAT](https://medium.com/l2beat/stages-update-security-council-requirements-4c79cea8ef52)).
- **분산:** 위원은 서로 다른 조직과 관할권에서 뽑고, 모두 하드웨어 키를 씁니다. 위원 서명도 PQ 하이브리드로 단계적으로 바꿉니다.
- **위원회 자체에도 시계:** 임기는 1년이고 한 번에 일부만 교체해, 위원회 전체가 한꺼번에 바뀌지 않게 합니다.

### 훈련 바퀴에도 만료일을 단다

출시 초기의 넓은 긴급 권한은 "훈련 바퀴(training wheels)"이며, 만료일을 미리 공개합니다. Stage 2로 가면 탈출 창은 30일 이상이 되고, 위원회는 체인 위에서 판정 가능한 버그에만 개입할 수 있습니다. 즉, 성숙할수록 패치 속도를 일부러 내려놓는 것이 이 설계의 약속입니다.

## 토크노믹스와 수익 모델

수익의 본체는 시퀀서 마진이고, 시간 기능은 다른 L2와 구별되는 부가 수익입니다. 수수료 분배의 첫 줄은 보안 예산이며, 안전 기능 자체에는 원가 이상을 받지 않습니다.

### 수익 공식

```latex
\text{Margin} = \sum \text{L2 fees} - (C_{DA} + C_{settle} + C_{prove} + C_{ops})
```

C\_DA는 L1에 데이터를 올리는 비용, C\_settle은 L1에서 증명을 검증하는 비용, C\_prove는 증명 생성 비용, C\_ops는 서버·위원회·감사 같은 고정 운영비입니다. 거래가 늘어도 C\_settle과 C\_ops는 거의 그대로라서, 거래량이 일정 수준을 넘어야 흑자가 됩니다. 초기에는 적자 구간이 있다고 보고 계획해야 합니다.

### 수익원

| 수익원 | 누가 내나 | 과금 방식 | 비고 |
| --- | --- | --- | --- |
| 기본 가스비 (base fee) | 모든 사용자 | 혼잡도에 따라 자동 조정 (EIP-1559 방식) | 건당 소액. 수익의 대부분 |
| 우선순위 팁 (priority fee) | 빨리 처리되길 원하는 사용자 | 사용자가 정하는 추가 수수료 | 혼잡할 때만 의미 있음 |
| 예약 실행 프리미엄 | 정기 결제, 분할 매수, 상속 스위치 사용자 | 등록 시 선불 + 미래 블록 공간 예약료 | 그노몬 고유 상품 |
| 타임스탬프 증명 API | 문서·데이터 무결성이 필요한 기업 | 구독 또는 건당 | 해시 기반이라 장기 보관에 유리 |
| 받지 않음: 안전 기능 | 시간 금고, 키 교체, PQ 이전 | 원가 수준 | 안전에 돈을 매기면 사용자가 안전을 건너뜀 |

### 수수료 분배 (제안값)

1. 증명·DA·정산 같은 변동 원가를 먼저 뺍니다.
2. 남은 마진의 20%를 보안 예산(외부 감사, 버그 바운티, 보안 위원회 운영)에 고정 배정합니다.
3. 나머지는 재단 금고(treasury)와 시퀀서·증명자 스테이커에게 거버넌스가 정한 비율로 나눕니다.

### 코인(가칭 GNMN)의 역할

- **시간가중 거버넌스:** 오래 잠글수록 투표권이 커집니다.
- **시퀀서·증명자 스테이킹:** 탈중앙화 단계에서 운영자가 담보로 맡기고, 잘못하면 삭감(slashing)됩니다.
- **가스 토큰은 처음엔 ETH를 권장합니다.** L1 비용을 ETH로 내므로 환율 위험이 없고, 사용자도 새 코인을 먼저 살 필요가 없습니다. 자체 코인을 가스로 쓰면 코인 수요는 늘지만 가격 변동이 수수료와 마진에 그대로 전달됩니다.

수익을 코인 보유자에게 나누는 구조는 국가에 따라 증권으로 볼 수 있습니다. 출시 전 해당 국가의 법률 검토가 필요하며, 이 문서는 법률·투자 조언이 아닙니다.

## 위협 모델

가장 큰 위협은 양자 컴퓨터가 아니라 업그레이드 권한의 탈취와 코드 버그입니다. 이 설계에서 자산이 한 번에 크게 빠져나갈 수 있는 경로가 이 둘이고, 양자는 시간이 지날수록 커지는 위협입니다. 아래 표는 영향이 큰 순서입니다.

| 위협 | 공격자 | 영향 | 대응 | 남는 위험 |
| --- | --- | --- | --- | --- |
| 악의적 업그레이드 (거버넌스 탈취) | 토큰을 사모으거나 빌린 공격자 | 브리지 자금 탈취 | 정규 레인 타임락 7일 이상, 시간가중 투표, 위원회 거부권 | 초기 토큰 집중 |
| 보안 위원회 키 탈취·담합 | 내부자, 국가급 해커 | 긴급 레인 남용 | 75% 서명 기준, 외부 위원 50% 이상, 하드웨어 키, 긴급 조치 사후 승인 | 위원 다수가 동시에 뚫리는 경우 |
| 증명·컨트랙트 버그 | 버그를 찾은 누구나 | 가짜 상태가 L1에서 인정됨 | 복수 감사, 버그 바운티, 즉시 정지 레인, 장기적으로 복수 증명 시스템 | 감사가 놓친 버그 |
| 시퀀서 검열·중단 | 운영자 또는 외부 압력 | 거래 거부, 출금 불가 | L1 강제 포함 경로, 탈출 경로 | 초기에는 단일 시퀀서 |
| 양자 컴퓨터의 서명 위조 | 대형 양자 컴퓨터 보유자 | 공개키가 노출된 계정 탈취 | 하이브리드 기본 계정, 암호 유효기간, 해시 기반 복구 키 | L1 이더리움의 이전 완료 전까지 브리지 |
| 지금 저장, 나중에 해독 (harvest now, decrypt later) | 암호문을 모아두는 공격자 | 봉인된 거래·비밀 노출 | 페어링 기반 시간 잠금 암호화를 도입하지 않음 | 앱 개발자가 따로 쓰는 경우 |
| 시각 조작 | 시퀀서 | 예약 실행·시간 금고의 대기 시간 왜곡 | L1 블록 시각 대비 허용 오차 제한, 보안이 중요한 대기는 L1 기준으로 계산 | 허용 오차 안의 조작 |
| PQ 구현 결함 | 부채널 공격자 | 지갑에서 비밀키 유출 | Falcon은 표준 확정·감사 후 도입, 검증된 라이브러리만 사용 | 신생 라이브러리의 미발견 버그 |
| 규제 리스크 | 규제 당국 | 토큰 분류, 서비스 제한 | 출시 전 법률 검토, 수익 분배 구조 재검토 | 국가별 법 변화 |

## 자기비판: 요구사항이 충돌하는 지점

이 설계는 다섯 요구를 모두 "조금씩 양보"해서 맞췄고, 가장 크게 양보한 것은 양자내성과 패치 속도입니다. 아래는 스스로 찾은 약점과 그에 대한 판정입니다.

1. **빠른 패치는 곧 뒷문입니다.** 긴급 레인이 있는 한, 위원회가 뚫리면 사용자 자금이 위험합니다. 판정: 범위와 지속 시간을 좁혔을 뿐 없애지는 못했습니다. Stage 2로 가려면 위원회는 체인 위에서 판정 가능한 버그에만 개입해야 하므로, 성숙할수록 패치 속도는 일부러 느려집니다.
2. **L2의 양자내성은 L1을 넘을 수 없습니다.** 사용자 계정과 증명은 양자내성이어도, 브리지의 최종 안전은 이더리움의 BLS·ECDSA 교체에 달려 있습니다. 판정: 양자내성이 최우선이었다면 L1이 맞는 답입니다. 사용자가 "있으면 좋음"이라고 했기에 L2를 골랐고, 우선순위가 바뀌면 이 결정을 다시 봐야 합니다.
3. **"시간"의 화려한 기술은 양자에 약합니다.** 고전 VDF와 시간 잠금 암호화는 양자 컴퓨터에 깨집니다. 판정: 그래서 시간 정체성을 거버넌스 시간, 암호 만료일, 해시 체인 같은 덜 화려한 장치에 두었습니다. 마케팅 효과는 줄지만 안전과 일관됩니다.
4. **수요 없는 L2는 수익이 없습니다.** 2026년 L2 시장은 이미 붐비고, 예약 실행과 타임스탬프는 틈새 시장입니다. 무료 타임스탬프 도구도 이미 있습니다. 판정: 체인부터 만들지 않고, 기존 L2 위 컨트랙트로 수요를 먼저 검증하는 Phase 0을 넣었습니다.
5. **시간가중 투표는 권력을 고래에게 모읍니다.** 오래 묶을 여유가 있는 대형 보유자가 유리하고, 투표권을 사고파는 시장도 생길 수 있습니다. 판정: 1인당 상한이나 위원회 거부권 같은 보완이 필요하며, 아직 미해결입니다.
6. **PQ 서명 방식 자체가 젊습니다.** 2022년에 NIST 후보였던 SIKE와 Rainbow가 고전 컴퓨터로 깨진 전례가 있습니다. 판정: 하이브리드 서명으로 한쪽이 깨져도 버티게 했지만, 그 대가로 서명 비용이 두 배가 됩니다.
7. **출시 시점에는 시퀀서가 하나입니다.** 검열 저항은 L1 강제 포함 경로에 기대고, 그 경로는 느립니다. 판정: 탈중앙 시퀀싱은 3단계 목표로 미뤘습니다.

### 이 설계를 버려야 하는 조건

- Phase 0에서 시간 금고·예약 실행을 실제로 쓰려는 사용자가 확인되지 않으면, 자체 L2 대신 다른 L2 위의 앱으로 남습니다.
- 양자내성이 최우선 요구로 바뀌면, PQ 네이티브 L1 설계로 전환을 검토합니다.
- 이더리움의 양자 이전이 2030년을 넘겨 밀리는데 양자 공격 비용 추정은 계속 내려가면, 정산 레이어 선택을 다시 봅니다.

## 로드맵과 다음 결정

첫 단계는 체인 구축이 아니라 기존 L2 위에서 시간 금고와 예약 실행의 수요를 확인하는 것입니다. 각 단계는 기간이 아니라 관문의 기준을 통과해야 넘어갑니다.

> 그림 생략 (Markdown 판): 체인보다 수요 검증이 먼저: 관문 세 개를 통과해야 다음 단계로 간다 (로드맵 · 4단계, 관문 3개, 기간 미정)
관문 A에서 수요가 확인되지 않으면 자체 L2는 만들지 않고 앱으로 남습니다. 관문 C는 그노몬이 통제할 수 없는 이더리움의 양자 이전에도 걸려 있습니다.

### 학습·포트폴리오 모드 (현재 목적)

이 프로젝트의 목적은 학습, 포트폴리오, 연구이며 실제 출시는 보류입니다. 그래서 Phase 0만 실제로 만들고 Phase 1\~3은 설계 문서로 남기며, 관문 A의 기준도 "실사용 수요"에서 "누구나 재현할 수 있는 결과물"로 바꿉니다.

- **만들 것:** 시간 금고와 예약 실행 컨트랙트, 그리고 테스트. 테스트넷까지만 배포합니다.
- **연구할 것:** PQ 서명의 크기와 검증 비용 직접 측정, 해시 체인 시계의 한계.
- **보여줄 것:** 이 라이트페이퍼, 설계 결정 기록(ADR), 코드 저장소.
- **하지 않을 것:** 토큰 발행, 메인넷 배포, 수익 분배.

### 지금 정해야 할 것

- [ ] 가스 토큰: ETH(권장) 또는 자체 코인. 학습 모드에서는 ETH로 고정해도 됩니다.
- [ ] 스택 계열: Cairo/Starknet 계열 또는 EVM ZK 계열. 레이어 섹션의 다섯 기준으로 비교합니다.
- [ ] 이름: 그노몬(Gnomon)과 GNMN은 가칭이며, 포트폴리오에 공개하기 전에 기존 프로젝트와 겹치는지 확인이 필요합니다.

### 다음 산출물 후보

1. 시간 금고·예약 실행 컨트랙트 명세 (Phase 0용)
2. 수수료·비용 시뮬레이션 시트 (손익분기 거래량 계산)
3. 보안 위원회 헌장 초안 (레인별 권한과 만료일)

## 출처

2026년 12월 14일에 열어 확인한 페이지입니다.

- [Google Research: Safeguarding cryptocurrency by disclosing quantum vulnerabilities responsibly (2026-03-31)](https://research.google/blog/safeguarding-cryptocurrency-by-disclosing-quantum-vulnerabilities-responsibly/)
- [PostQuantum.com: NIST IR 8547 최종본 정리](https://postquantum.com/security-pqc/nist-ir-8547-final/)
- [Encryption Consulting: FN-DSA (FIPS 206) 현황](https://www.encryptionconsulting.com/education-center/fn-dsa-fips-206/)
- [Cloudflare: ML-DSA will have to do (2026-07)](https://blog.cloudflare.com/ml-dsa-will-have-to-do/)
- [Cloudflare: Another look at PQ signatures (2024-11)](https://blog.cloudflare.com/another-look-at-pq-signatures/)
- [ZKNox ETHFALCON README](https://raw.githubusercontent.com/ZKNoxHQ/ETHFALCON/main/README.md)
- [KuCoin News: ML-DSA-44 EVM 검증 1.23M 가스 (Fireblocks, 2026-09)](https://www.kucoin.com/news/flash/ethereum-s-post-quantum-signature-verification-cost-drops-6-6x-to-1-23m-gas)
- [OpenZeppelin cairo-pq-verifiers README](https://raw.githubusercontent.com/OpenZeppelin/cairo-pq-verifiers/bece5c0/README.md)
- [Alchemy: What is RIP-7212](https://www.alchemy.com/overviews/what-is-rip-7212)
- [The Quantum Insider: Ethereum hash-based signatures (2026-11-27)](https://thequantuminsider.com/2026/11/27/ethereum-shift-hash-based-signatures-post-quantum-security/)
- [CoinDesk: Ethereum Foundation PQ roadmap (2026-03-25)](https://www.coindesk.com/tech/2026/03/25/ethereum-foundation-prepares-for-quantum-threat-with-new-cryptography-roadmap)
- [Cointelegraph: BIP-360 (2026-03-10)](https://cointelegraph.com/features/bitcoin-s-quantum-upgrade-path-what-bip-360-changes-and-what-it-does-not)
- [Algorand: quantum resilience by 2027](https://algorand.co/blog/algorand-targets-broad-quantum-resilience-by-2027)
- [DefiLlama: Quantum readiness](https://defillama.com/quantum-readiness/algorand)
- [ethresear.ch: How to hard-fork to save most users' funds in a quantum emergency (2024-03-09)](https://ethresear.ch/t/how-to-hard-fork-to-save-most-users-funds-in-a-quantum-emergency/18901)
- [ETHBEAT (구 L2BEAT): Stages](https://ethbeat.org/stages)
- [L2BEAT: Stages update, Security Council requirements](https://medium.com/l2beat/stages-update-security-council-requirements-4c79cea8ef52)
- [drand: Timelock encryption](https://docs.drand.love/docs/timelock-encryption/)
- [CWI: Imaginary Quadratic Class Groups and a Survey of Time-Lock Cryptographic Applications](https://ir.cwi.nl/pub/31559/Imaginary-Quadratic-Class-Groups-and-a-Survey-of-Time-Lock-Cryptographic-Applications.pdf)
- [Decru, Maino, Sanso: Towards a Quantum-resistant Weak VDF (2023)](https://eprint.iacr.org/2023/1197)
- [ethresear.ch: STARK-based VDFs](https://ethresear.ch/t/stark-based-vdfs/8052)
- [StarkWare: Presenting VeeDo](https://medium.com/starkware/presenting-veedo-e4bbff77c7ae)
- [Solana: Proof of History](https://solana.com/pt/news/proof-of-history--a-clock-for-blockchain)
