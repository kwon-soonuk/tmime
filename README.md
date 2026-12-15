# Coin design lab: from a blank page to a tested prototype

> [!WARNING]
> **Learning and portfolio project.** The code is not audited and must never hold real funds (local chain or testnet only).
> Nothing here is investment, financial or legal advice. No token exists, is issued or is for sale.
> All project and token names are placeholders, and every dollar figure is an assumption.

## English summary

This repository records how a cryptocurrency was designed from zero across L1, L2 and L3, as a learning exercise rather than a launch.

1. **Explore.** Five deliberately different coin drafts (an L3 fan appchain, an L2 for AI-agent payments, a DePIN L1, a Bitcoin-secured remittance service, a token-only public-goods fund) were written and compared. All five concluded that a new chain is not strictly required, and only the L1 said "conditionally".
2. **Judge.** Six drafts were scored with a weighted rubric plus knock-out gates (security first). None reached grade B, and the L1 failed the security gate.
3. **Go deep on one idea.** *Gnomon* is a time-themed, quantum-aware, safety-first L2 design whose rule is "every power has a clock on it". Its v0 design was stress-tested until it broke (verdict: redesign). The fixes went into litepapers v0.2 and v0.3 and into a Solidity prototype of six contracts (time vault, scheduler, rate-limited bridge, Lamport hash-based signatures, a "crypto clock" that schedules when each signature scheme expires, and a factory that hands out each vault as a 97-byte non-upgradeable clone) with 201 passing tests. A Sepolia deployment showed that new state pricing (EIP-8037) made a full vault cost 12.6M gas; the clone design cuts the per-user cost 23.5x under those rules.
4. **Model the hard question.** *Sum v1* asks when a data L1 can pay for its own security. The model says not before roughly $8M a year of real demand.

Most documents are written in Korean. The code, test names and this summary are in English.

## 무엇이 들어 있나

| 경로 | 내용 | 검증 |
| --- | --- | --- |
| [`gnomon-prototype/`](gnomon-prototype/) | Foundry 프로젝트 v0.3.1. 시간 금고 `TimeVault`, 금고 공장 `VaultFactory`(사용자마다 97바이트 클론), 예약 실행 `ChronoScheduler`, 유출 한도·자동 정지 브리지 `GuardedBridge`, 해시 기반 서명 `Lamport`, 서명 방식별 만료 일정 `CryptoClock` | 테스트 201개 통과 (단위·퍼즈·시나리오 181, 불변식 20). 여섯 컨트랙트 줄·분기 커버리지 100%, 일부러 심은 버그 147개 중 146개 검출(남은 1개는 도달 불가 검사). 사용자당 금고 비용 23.5배 절감(Glamsterdam 규칙 실측) |
| [`gnomon-stress-test/`](gnomon-stress-test/) | Gnomon v0 설계에 극단 하중을 넣는 작은 모델 9개 (Python) | 시드 고정, 결과가 그대로 재현됨 |
| [`sum-v1/`](sum-v1/) | 자체 L1 보안 예산 모델 `sim.py`와 브라우저 시뮬레이터 | 표준 라이브러리만 사용, 결과가 그대로 재현됨 |
| [`docs/`](docs/) | 기획·비교·채점·실패 사례·규제·라이트페이퍼·스트레스 테스트 문서 10종 | 각 문서 끝에 출처 |

CI([`ci.yml`](.github/workflows/ci.yml))가 push마다 Solidity 포맷 검사·빌드·테스트를 돌리고, 두 Python 모델의 결과가 커밋된 파일과 같은지 확인합니다.

## 읽는 순서

처음이라면 [문서 목록](docs/README.md)의 순서대로 읽는 것을 권합니다. 시간이 없다면 세 개만 보세요.

1. [코인 5종 초안 비교](docs/five-coins/README.md): 레이어마다 무엇을 얻고 무엇을 잃는지
2. [Gnomon 스트레스 테스트](docs/gnomon-stress-test.md): 내 설계가 어디서 무너지는지 스스로 찾는 과정
3. [Gnomon 라이트페이퍼 v0.2](docs/gnomon-litepaper-v0.2.md), [v0.3](docs/gnomon-litepaper-v0.3.md)과 [프로토타입](gnomon-prototype/README.md): 찾은 구멍을 재설계하고 코드와 테스트로 강제하는 과정

## 핵심 발견

- **새 체인은 대개 필요 없다.** 자체 체인이 정당화된 경우는 "체인 합의 안에 규칙을 넣어야 할 때" 하나였다.
- **안전은 서명자 수가 아니라 독립적인 실패의 수로 정해진다.** 위원 9명이 같은 서명 도구를 쓰면 침해 한 번에 7명이 함께 뚫린다. 실패 사례 38건과 Gnomon 스트레스 테스트가 같은 결론을 냈다.
- **성장은 보안 문제를 풀지 않는다.** Sum 모델에서 체인이 안전하게 받칠 수 있는 계약 가치는 수요가 커져도 연 매출의 약 5배에서 멈췄다.
- **가장 싼 안전장치는 만들지 않는 것이다.** 토큰이나 자체 체인을 빼면 체크리스트 항목이 통째로 사라진다.

## 빠른 실행

```bash
# Solidity 프로토타입 (Foundry 필요: https://getfoundry.sh)
cd gnomon-prototype
forge install --no-git foundry-rs/forge-std@v1.18.0 OpenZeppelin/openzeppelin-contracts@v5.7.0
forge test

# Sum v1 보안 예산 모델 (Python 3.10+)
python3 sum-v1/sim.py --help

# Gnomon 스트레스 테스트 (numpy 필요)
python3 gnomon-stress-test/gnomon_stress.py
```

Sum 시뮬레이터는 [`sum-v1/simulator/index.html`](sum-v1/simulator/index.html)을 브라우저로 열면 됩니다.

## 핵심 개념 (Glossary)

| 용어 | 뜻 |
| --- | --- |
| L1 / L2 / L3 | L1은 스스로 합의하는 기본 체인(예: Ethereum). L2는 거래를 모아 L1에 정산하고 보안을 빌리는 체인. L3는 L2 위에 한 번 더 올린 체인 |
| ZK rollup | 거래 묶음이 맞게 처리됐다는 영지식 증명(validity proof)을 L1에 올리는 L2 |
| Timelock | 변경을 예약한 뒤 정해진 시간이 지나야 실행되게 하는 장치. 사용자가 반대하면 그 사이에 빠져나갈 수 있음 |
| Exit window (탈출 창) | 원치 않는 업그레이드가 적용되기 전에 사용자가 자산을 L1으로 뺄 수 있는 시간 |
| Security Council | 긴급 패치 권한을 가진 다중 서명 위원회. 빠르지만 그 자체가 공격 표면 |
| PQC (양자내성 암호) | 양자컴퓨터로도 깨기 어려운 서명. NIST 표준 ML-DSA(격자 기반), SLH-DSA(해시 기반) |
| Security budget (보안 예산) | 체인을 공격하는 데 드는 비용을 유지하려고 매년 쓰는 돈. PoS에서는 대개 스테이킹 보상 |
| BME (Burn-and-Mint Equilibrium) | 서비스 이용 시 토큰을 태우고 보상으로 새로 발행해 공급을 맞추는 모델 |
| Invariant test (불변식 테스트) | 무작위 호출 수천 번 뒤에도 항상 참이어야 하는 성질을 검사하는 테스트 |
| Lamport 서명 | 해시 함수만으로 만드는 일회용 서명. 양자컴퓨터에도 안전하지만 키 하나로 한 번만 서명할 수 있음 |
| Rate limit (유출 한도) | 정해진 시간에 빠져나갈 수 있는 금액의 상한. 버그가 나도 손실을 한도 안으로 묶음 |
| Mutation testing (변형 검사) | 코드를 일부러 망가뜨렸을 때 테스트가 실패하는지 확인해 테스트의 힘을 재는 방법 |

## 한계와 고지

- **감사 없음.** 외부 보안 감사를 받지 않았습니다. 실제 자금에 쓰지 마세요.
- **투자·법률 자문 아님.** 규제와 시장 사실은 2026-12-14 기준이며 바뀔 수 있습니다.
- **토큰 없음.** 어떤 토큰도 발행·판매하지 않았고 그럴 계획도 없습니다.
- **가칭.** Gnomon(GNMN), Sum, Gil, Dari, Madang, Encore는 모두 가칭이고 상표 검토를 하지 않았습니다.
- **가정.** 달러 수치, 확률, 사용량은 모두 설명용 가정이며 측정값이 아닙니다.
- **AI 협업.** 리서치와 코드 초안은 AI 어시스턴트(Claude)와 함께 작성했습니다.

## License

[MIT](LICENSE)
