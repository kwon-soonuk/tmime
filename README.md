# tmime: a coin design lab

**Designing a cryptocurrency from a blank page the way you would build safety-critical software: draft it, attack it, redesign it, enforce the rules in code, then measure it on a real network.**

[![ci](https://github.com/kwon-soonuk/tmime/actions/workflows/ci.yml/badge.svg)](https://github.com/kwon-soonuk/tmime/actions/workflows/ci.yml)

> [!WARNING]
> **Learning and portfolio project.** The code is not audited and must never hold real funds (local chain or testnet only).
> No token exists, is issued or is for sale. Nothing here is investment, financial or legal advice.
> All project and token names are placeholders.

## In 30 seconds

- **What it is.** A research notebook you can run. Five coin drafts across L1, L2 and L3 were compared and scored. One idea, **Gnomon**, went all the way to a tested prototype on a public testnet.
- **The idea.** Gnomon is a time-themed, quantum-aware, safety-first Ethereum L2 design with one rule: **every power has a clock on it.** Withdrawals wait, upgrades wait, admin keys wait, and even signature algorithms carry expiry dates.
- **The evidence.** Six Solidity contracts with 201 passing tests, a live Sepolia deployment, and three cost studies (vault gas under Ethereum's next fork, post-quantum signatures, STARK proving).
- **The honest part.** Measurements changed the design twice: a Sepolia gas bill led to vaults as clones, and the STARK study showed today's cheap settlement proofs are not quantum-safe.

## Results at a glance

As of 2026-12-15. Measured unless marked as a model or a cited figure.

| Work | Question | Headline result | Where |
| --- | --- | --- | --- |
| **Gnomon prototype v0.3.1** | Can "every power has a clock" be enforced in code? | 6 contracts, **201 tests pass**, 100% line and branch coverage, tests catch **146 of 147** planted bugs | [`gnomon-prototype/`](gnomon-prototype/) |
| **Sepolia deployment** | Does it hold up on a public network? | **Live since 2026-12-15**, source verified on Sourcify. The local gas model matched the Sepolia receipt **to the unit** | [`sepolia.md`](gnomon-prototype/deployments/sepolia.md) |
| **Vaults as clones** | New state pricing (EIP-8037) made one vault cost 12.6M gas. Fixable? | Per-user vault **16.8M → 0.72M gas (23.5x)** under the coming rules, 14.8x under today's | [`clone_costs.md`](gnomon-prototype/bench/results/clone_costs.md) |
| **PQ signature bench** | What do quantum-safe signatures cost on Ethereum? | Own SLH-DSA verifier in Solidity: **≈ 766K gas**, cross-checked against liboqs. ML-DSA-44 verifies in **19 µs** natively | [`pq-sig-bench/`](pq-sig-bench/) |
| **STARK proving cost** | What does a rollup tx cost when signatures are proven, not posted? | Hybrid ECDSA + ML-DSA-44 tx **≈ 1.59M prover gas**, 77% of it signatures. Break-even fee **≈ $0.001 per tx** (model). Groth16 settlement is **not** post-quantum | [`stark-cost/`](stark-cost/) |
| **Guardian watch bot** | Can a bot replace "48 hours to notice an attack"? | 8 attack scenarios, 31/31 checks, **median detection 0.24 s** (local chain) | not in this repo yet |
| **Sum v1 security budget** | When can a data L1 pay for its own security? | Model: not before **≈ $8M a year** of real demand | [`sum-v1/`](sum-v1/) |
| **Gnomon v0 stress test** | Where does the first design break? | Verdict **redesign**: 3 critical holes, all fixed in v0.2 | [`gnomon-stress-test/`](gnomon-stress-test/) |

## How the pieces fit

```mermaid
flowchart LR
    A["5 coin drafts<br/>L1 / L2 / L3 / no chain"] --> B["Rubric + safety gates<br/>none reached grade B"]
    B --> C["Gnomon v0<br/>every power has a clock"]
    C --> D["Stress test<br/>verdict: redesign"]
    D --> E["Prototype v0.2 → v0.3.1<br/>6 contracts, 201 tests"]
    E --> F["Sepolia deploy<br/>real time, real gas"]
    F -- "vault cost 12.6M gas" --> E
    E --> G["Cost studies<br/>PQ signatures, STARK proving"]
    G -- "expiry dates, dual-clock idea" --> E
```

The loop matters more than any single box: each measurement fed back into the design.

## Key findings

1. **Most coins do not need their own chain.** Only one of five drafts could argue for one, and only conditionally.
2. **Count independent failures, not signers.** Nine council members on one signing tool fall together. A study of 38 real incidents and the Gnomon stress test agree.
3. **Growth does not buy security.** In the Sum model, the value a chain can safely secure stalls at about 5x its yearly revenue.
4. **Measure on the real network early.** One Sepolia receipt, 6.9x the local estimate, forced the clone redesign.
5. **Cryptography needs a calendar.** Signature expiry dates live on-chain as parameters (`CryptoClock`): moving a date earlier is instant, moving it later takes 14 days.
6. **Today's cheap proofs are not quantum-safe.** Groth16 settles for about 278K gas, a cited hash-based verifier for about 5.7M. Next step: "dual-clock settlement", a cheap proof every hour plus a post-quantum checkpoint every day.

## Repository map

| Path | What | Stack |
| --- | --- | --- |
| [`gnomon-prototype/`](gnomon-prototype/) | Time vault, vault factory (97-byte clones), scheduled payments, rate-limited bridge model, Lamport signatures, crypto clock. Includes the Sepolia kit and deployment record | Solidity 0.8.30, Foundry |
| [`gnomon-stress-test/`](gnomon-stress-test/) | Nine small models that broke the v0 design | Python, numpy |
| [`pq-sig-bench/`](pq-sig-bench/) | Post-quantum signature sizes, speed and EVM gas | C (liboqs), Python, Solidity |
| [`stark-cost/`](stark-cost/) | zkVM batch program, prover host, L1 settlement contract, fee model | Rust (SP1), Solidity, Python |
| [`sum-v1/`](sum-v1/) | Security-budget model and a browser simulator | Python (stdlib only), HTML |
| [`docs/`](docs/) | Drafts, comparisons, scoring, failure study, regulation map, litepapers v0 to v0.3, stress-test report | Markdown, mostly Korean |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | On every push: Solidity format check, build and full test run; both Python models must reproduce the committed results byte for byte | GitHub Actions |

Long-form documents are mostly in Korean. Code, test names and this overview are in English, and the test names read like a spec, for example `test_Scenario_StolenOwnerKey_ThiefGetsNothing`, `test_SevenStolenCouncilKeys_CannotMoveFunds` and `test_Scenario_EcdsaBroken_DelayIsTheShield`.

## Try it

```bash
# Gnomon contracts. Needs Foundry 1.10 or newer (https://getfoundry.sh)
cd gnomon-prototype
forge install --no-git foundry-rs/forge-std@v1.18.0 OpenZeppelin/openzeppelin-contracts@v5.7.0
forge test                              # Foundry 1.10+ lists 185: it groups the 20 invariant runs per file
forge test --match-test Scenario -vv    # just the attack stories

# Full local demo, no private keys needed (two terminals)
anvil
bash demo/local-demo.sh

# Sum security-budget model (Python 3.10+, standard library only)
python3 sum-v1/sim.py
```

The Sum simulator also runs in a browser: open [`sum-v1/simulator/index.html`](sum-v1/simulator/index.html). Proving (`stark-cost/`) and the native signature bench (`pq-sig-bench/`) need Linux and more setup; each folder's README has exact steps.

## What this shows

- **Mechanism design:** time locks, asymmetric upgrade lanes, rate limits, security budgets, staged launches.
- **Adversarial thinking:** a stress test of my own design, a study of 38 real incidents, threat scenarios turned into tests.
- **Smart contract engineering:** fuzz, invariant and mutation testing, Slither triage, gas measured under current and upcoming Ethereum rules, a testnet deployment with verified source.
- **Applied cryptography and ZK:** a FIPS 205 verifier in Solidity, liboqs benchmarks, proving costs measured in a zkVM.
- **Reproducibility:** pinned versions, fixed seeds, CI that fails if a model's output changes.

## What's next

- **Dual-clock settlement:** hourly cheap proofs plus a daily post-quantum checkpoint, with each proof system registered in `CryptoClock` with an expiry date.
- **Guardian bot on Sepolia:** watch the live vault read-only (dry run), then publish the bot here.
- **Sum devnet:** four validators running the `x/credit` module to test the 2/3 judgment threshold for real.
- **Sepolia demo:** day-2 withdrawal and the key-theft drill (from 2026-12-17), then a second deployment with v0.3.1 clones.

## Limits

- **Not audited.** Do not use with real funds.
- `GuardedBridge` is a model of a rollup's rules, not a rollup: there are no state roots, data availability or withdrawal proofs.
- Reaction-time assumptions (48 hours to notice, 14 minutes to gather 3 signatures) are model values. The bot's sub-second detection was measured on a local chain only.
- Dollar figures, probabilities and usage are illustrative. Market inputs are as of 2026-12-15 (ETH $1,380, base fee 0.08 gwei).
- Glamsterdam rules (EIP-7976, EIP-2780, EIP-8037, EIP-8038) are not final on mainnet. They were measured on anvil's `amsterdam` mode and on Sepolia.
- Some figures are cited, not reproduced (other teams' ML-DSA and Falcon verifier gas, a hash-based proof verifier's gas, GPU prices). Each folder labels them.
- Regulation facts are as of 2026-12-14. Built with an AI assistant (Claude): the owner chose the directions and trade-offs, and much of the research, code and text was drafted by the assistant.

---

## 한국어 안내

이 저장소는 가상화폐를 처음부터 설계해 본 기록입니다. 실제 출시가 아니라 학습과 포트폴리오가 목적입니다. 코인 초안 다섯 개를 L1·L2·L3로 비교하고 채점한 뒤, 그중 **Gnomon**을 골라 공격하고, 재설계하고, 코드와 테스트로 강제하고, 공개 테스트넷에 올려 실제 비용을 쟀습니다. 위의 [Results at a glance](#results-at-a-glance) 표가 결과 요약입니다.

### 읽는 순서

처음이라면 [문서 목록](docs/README.md)의 순서대로 읽는 것을 권합니다. 시간이 없다면 네 개만 보세요.

1. [코인 5종 초안 비교](docs/five-coins/README.md): 레이어마다 무엇을 얻고 무엇을 잃는지
2. [Gnomon 스트레스 테스트](docs/gnomon-stress-test.md): 내 설계가 어디서 무너지는지 스스로 찾는 과정
3. [Gnomon 라이트페이퍼 v0.2](docs/gnomon-litepaper-v0.2.md), [v0.3](docs/gnomon-litepaper-v0.3.md)과 [프로토타입](gnomon-prototype/README.md): 찾은 구멍을 재설계하고 코드와 테스트로 강제하는 과정
4. [Sepolia 배포 기록](gnomon-prototype/deployments/sepolia.md)과 [클론 비용 표](gnomon-prototype/bench/results/clone_costs.md): 실제 네트워크에서 잰 값이 설계를 바꾼 과정

### 핵심 발견

- **새 체인은 대개 필요 없다.** 자체 체인이 정당화된 경우는 "체인 합의 안에 규칙을 넣어야 할 때" 하나였다.
- **안전은 서명자 수가 아니라 독립적인 실패의 수로 정해진다.** 위원 9명이 같은 서명 도구를 쓰면 침해 한 번에 7명이 함께 뚫린다. 실패 사례 38건과 Gnomon 스트레스 테스트가 같은 결론을 냈다.
- **성장은 보안 문제를 풀지 않는다.** Sum 모델에서 체인이 안전하게 받칠 수 있는 계약 가치는 수요가 커져도 연 매출의 약 5배에서 멈췄다.
- **실제 네트워크에서 일찍 재라.** Sepolia의 새 상태 가격(EIP-8037) 때문에 배포 가스가 로컬 리허설의 6.9배였고, 이 영수증 하나가 금고를 클론 구조로 바꾸게 했다.
- **암호에도 달력이 필요하다.** 서명 방식의 만료 날짜를 코드가 아닌 값(`CryptoClock`)으로 두어, 날짜를 당기는 일은 즉시, 미루는 일은 14일 뒤에만 되게 했다.
- **오늘의 값싼 증명은 양자내성이 아니다.** Groth16 정산은 약 27.8만 가스, 해시 기반 직접 검증은 약 570만 가스(인용)다. 그래서 "매시간 값싼 증명 + 하루 한 번 양자내성 체크포인트"라는 이중 시계 정산을 다음 과제로 잡았다.
- **가장 싼 안전장치는 만들지 않는 것이다.** 토큰이나 자체 체인을 빼면 체크리스트 항목이 통째로 사라진다.

### 핵심 개념 (Glossary)

| 용어 | 뜻 |
| --- | --- |
| L1 / L2 / L3 | L1은 스스로 합의하는 기본 체인(예: Ethereum). L2는 거래를 모아 L1에 정산하고 보안을 빌리는 체인. L3는 L2 위에 한 번 더 올린 체인 |
| ZK rollup | 거래 묶음이 맞게 처리됐다는 영지식 증명(validity proof)을 L1에 올리는 L2 |
| STARK / zkVM | STARK는 해시 함수만으로 만드는 증명 방식이라 양자내성에 가깝다. zkVM은 일반 프로그램(여기서는 Rust)의 실행을 증명해 주는 가상 머신 |
| Groth16 | 아주 작고 검증이 싼 증명 방식. 타원곡선(BN254)에 기대므로 양자컴퓨터에 취약 |
| Timelock | 변경을 예약한 뒤 정해진 시간이 지나야 실행되게 하는 장치. 사용자가 반대하면 그 사이에 빠져나갈 수 있음 |
| Exit window (탈출 창) | 원치 않는 업그레이드가 적용되기 전에 사용자가 자산을 L1으로 뺄 수 있는 시간 |
| Security Council | 긴급 패치 권한을 가진 다중 서명 위원회. 빠르지만 그 자체가 공격 표면 |
| PQC (양자내성 암호) | 양자컴퓨터로도 깨기 어려운 서명. NIST 표준 ML-DSA(격자 기반), SLH-DSA(해시 기반) |
| Lamport 서명 | 해시 함수만으로 만드는 일회용 서명. 양자컴퓨터에도 안전하지만 키 하나로 한 번만 서명할 수 있음 |
| Glamsterdam / EIP-8037 | 이더리움의 다음 업그레이드. 그중 EIP-8037은 새 코드와 새 저장 슬롯의 가스를 크게 올림(코드 1바이트 200 → 1,530). Sepolia는 2026-10-06부터 적용 |
| EIP-1167 클론 | 코드를 한 번만 배포하고, 사용자마다 그 코드를 빌려 쓰는 아주 작은 컨트랙트(97바이트)를 주는 방식 |
| Security budget (보안 예산) | 체인을 공격하는 데 드는 비용을 유지하려고 매년 쓰는 돈. PoS에서는 대개 스테이킹 보상 |
| BME (Burn-and-Mint Equilibrium) | 서비스 이용 시 토큰을 태우고 보상으로 새로 발행해 공급을 맞추는 모델 |
| Rate limit (유출 한도) | 정해진 시간에 빠져나갈 수 있는 금액의 상한. 버그가 나도 손실을 한도 안으로 묶음 |
| Invariant test (불변식 테스트) | 무작위 호출 수천 번 뒤에도 항상 참이어야 하는 성질을 검사하는 테스트 |
| Mutation testing (변형 검사) | 코드를 일부러 망가뜨렸을 때 테스트가 실패하는지 확인해 테스트의 힘을 재는 방법 |

### 한계와 고지

- **감사 없음.** 외부 보안 감사를 받지 않았습니다. 실제 자금에 쓰지 마세요.
- **투자·법률 자문 아님.** 규제 사실은 2026-12-14, 시장 수치는 2026-12-15 기준이며 바뀔 수 있습니다.
- **토큰 없음.** 어떤 토큰도 발행·판매하지 않았고 그럴 계획도 없습니다.
- **가칭.** Gnomon(GNMN), Sum, Gil, Dari, Madang, Encore는 모두 가칭이고 상표 검토를 하지 않았습니다.
- **가정과 인용.** 달러 수치, 확률, 사용량은 설명용 가정입니다. 측정하지 않고 인용한 값은 각 폴더에 표시했습니다.
- **AI 협업.** 방향과 절충은 저장소 주인이 정했고, 리서치·코드·문서 초안의 상당 부분은 AI 어시스턴트(Claude)가 작성했습니다.

## License

[MIT](LICENSE). Third-party files keep their own licenses (SP1 verifier contracts and the patched `keccak` crate in `stark-cost/`).
