# pq-sig-bench: 양자내성 서명 벤치마크 (Gnomon 설계용)

ML-DSA, SLH-DSA, Falcon(그리고 비교용 ECDSA, Ed25519, Lamport, leanSPHINCS)을
**크기, 서명·검증 속도, 이더리움(EVM) 검증 가스** 세 축으로 비교합니다.
학습·포트폴리오용 연구 자료이며, 감사(audit)받지 않은 코드입니다. 실제 자산 보호에 쓰지 마세요.

*English summary: reproducible benchmark of post-quantum signatures for an Ethereum L2 design.
Native sizes and speed are measured with liboqs 0.17.0. EVM gas for SLH-DSA is measured with
our own FIPS 205 Solidity verifier, checked against liboqs signatures. Falcon and ML-DSA EVM gas
are cited from public sources and labelled as such.*

## 무엇을 측정했고 무엇을 인용했나

| 항목 | 출처 구분 | 방법 |
|---|---|---|
| 키·서명 크기, 키 생성·서명·검증 시간 (14개 알고리즘) | **측정** | `native/bench_sig.c` (liboqs 0.17.0, libsecp256k1 0.7.0, OpenSSL 3.0), 단일 코어, 중앙값 |
| SLH-DSA Python 참조 구현의 정확성 | **측정** | `slhdsa/check_vs_liboqs.py`: liboqs와 양방향 교차 검증, 4개 표준 파라미터셋 |
| SLH-DSA-SHA2-128s/128f EVM 검증 가스 | **측정** | `evm/src/SlhDsaSha2_*.sol` (직접 구현), liboqs가 만든 서명으로 테스트 |
| SLH-DSA-KECCAK-128s/128f (비표준 연구용) | **측정** | 같은 알고리즘에 해시만 Keccak으로 바꾼 변형. 해시 함수의 비용 몫을 분리하려는 실험 |
| Lamport(Gnomon 위원회 서명), ecrecover 가스 | **측정** | 같은 Foundry 하네스 |
| 실제 트랜잭션 가스(기본료 + calldata + 실행) | **측정** | 로컬 anvil 체인(prague 규칙)에 실제 tx 12건 전송, 영수증 gasUsed |
| Falcon-512, ML-DSA EVM 검증 가스 | **인용** | ZKNox README(2026-12-13 커밋), arXiv 2611.08108(재현 수치) |
| 프리컴파일 가스(EIP-8051/8052/8355), leanSPHINCS(EIP-8141/8288) | **제안값** | Draft EIP. 아직 어느 네트워크에도 없음 |
| Glamsterdam 이후 tx 비용 | **측정 + 모델** | EIP-7976(바이트당 64가스 하한) + EIP-2780(기본료 15,000) 공식. anvil 1.10.1의 `--hardfork amsterdam` 영수증 12건과 오차 0가스로 일치 (현재 규칙 공식도 prague 영수증 12건과 오차 0) |
| 한 번만 내는 비용: 검증기 배포, 공개키 등록 | **측정** | `evm/script/state_costs.py`: prague와 amsterdam 규칙으로 실제 tx를 보내 영수증 확인. EIP-8037(새 상태 비용)이 들어간 값 |

## 핵심 결과 (자세한 표: `results/`)

EVM 실행 가스(검증 함수 자체), 3개 벡터 평균:

| 검증기 | 서명 크기 | 실행 가스 | 전체 tx 가스(현재) | 출처 |
|---|---:|---:|---:|---|
| ECDSA (ecrecover) | 65 B | 3,450 | 26,518 | 측정 |
| SLH-DSA-SHA2-128s (이 저장소) | 7,856 B | 766,301 | 913,649 | 측정 |
| SLH-DSA-SHA2-128f (이 저장소) | 17,088 B | 2,222,417 | 2,517,045 | 측정 |
| SLH-DSA-KECCAK-128s* (비표준) | 7,856 B | 369,110 | 516,458 | 측정 |
| Lamport 1회용 (Gnomon 위원회) | 16,384 B | 205,945 | 677,000 | 측정 |
| ML-DSA-44 Solidity (최적 브랜치) | 2,420 B | 735,126 | 816,170 | 인용 |
| Falcon-512 Solidity (실험 브랜치) | 666 B | 447,047 | 493,495 | 인용 |

네이티브 속도(Xeon 2.1GHz 클라우드 VM, 단일 코어, 중앙값):

| 알고리즘 | 공개키 | 서명 | 서명 시간 | 검증 시간 |
|---|---:|---:|---:|---:|
| ECDSA secp256k1 (복원) | 33 B | 65 B | 25–38 µs | 44–64 µs |
| ML-DSA-44 | 1,312 B | 2,420 B | 56 µs | 19 µs |
| Falcon-512 (padded) | 897 B | 666 B | 235 µs | 47 µs |
| SLH-DSA-SHA2-128s | 32 B | 7,856 B | 615 ms | 0.61 ms |
| SLH-DSA-SHA2-128f | 32 B | 17,088 B | 29 ms | 1.76 ms |

ECDSA는 두 번의 실행 사이에 최대 50% 차이가 나서 범위로 적었습니다. PQ 알고리즘은 두 실행이 5% 안에서 일치했습니다.

한 번만 내는 비용(측정, tx 하나의 가스). Glamsterdam의 EIP-8037이 새 상태를 코드 바이트당 1,530가스(지금 200), 새 저장 슬롯당 97,920가스(지금 20,000)로 매깁니다:

| 한 번만 내는 일 | 크기 | 지금 (prague) | Glamsterdam (amsterdam) | 배수 |
|---|---:|---:|---:|---:|
| SLH-DSA-SHA2-128s 검증기 배포 | 1,774 B | 434,750 | 2,949,106 | 6.8× |
| 32 B 공개키(또는 키 해시)를 새 슬롯에 등록 | 32 B | 44,136 | 126,056 | 2.9× |
| Falcon-512 공개키 등록 (SSTORE2) | 897 B | 247,315 | 1,596,429 | 6.5× |
| ML-DSA-44 공개키 등록 (SSTORE2) | 1,312 B | 337,073 | 2,238,215 | 6.6× |
| ML-DSA-65 공개키 등록 (SSTORE2) | 1,952 B | 475,405 | 3,227,867 | 6.8× |
| ML-DSA-44 확장 키 등록 (EIP-8051 방식) | 20,512 B | 4,489,023 | 31,929,765 | 7.1× |

- 공개키를 저장해 두는 쪽이 본전이 되는 사용 횟수: 프리컴파일 경로 7회 → 27~28회, Solidity 경로 17~22회 → 116~144회 (`results/key_registration_breakeven.csv`).
- calldata가 큰 tx에서는 새 상태 비용이 하한에 흡수됩니다: 4,064 B tx에서 새 슬롯을 써도 영수증은 하한 그대로 275,096 (= 15,000 + 64 × 4,064).

## 재현 방법

```bash
# 필요: cc, cmake, ninja, git, python3 + pycryptodome, Foundry 1.5.1 (forge/cast/anvil)
pip install pycryptodome==3.23.0
SOLC=/path/to/solc-0.8.30 bash run_all.sh     # SOLC 생략 시 forge가 solc를 내려받음

# 선택: Glamsterdam(amsterdam) 규칙 측정까지. anvil 1.10 이상이 필요합니다.
# forge/cast는 1.5.1을 그대로 쓰고, anvil만 1.10.1 바이너리를 지정합니다.
ANVIL_AMSTERDAM=/path/to/foundry-1.10.1/anvil SOLC=/path/to/solc-0.8.30 bash run_all.sh
```

liboqs가 매번 새 난수로 서명하므로 SHA2 벡터의 가스는 실행마다 몇 % 달라질 수 있습니다
(검증 경로가 메시지 다이제스트에 따라 달라지기 때문). Keccak·Lamport 벡터는 고정 시드라 바이트 단위로 같습니다.

## 폴더 구조

```
native/     bench_sig.c (속도·크기), slh_tool.c (liboqs CLI), build.sh
slhdsa/     slhdsa.py (FIPS 205 참조 구현: SHA2, SHAKE, 비표준 Keccak), check_vs_liboqs.py
evm/        gen_verifiers.py (Solidity 검증기 생성), gen_vectors.py, src/, test/, script/e2e_anvil.py, script/state_costs.py
analysis/   costs.py (측정 + 인용 결합, 현재 규칙과 Glamsterdam 규칙으로 tx 가스 계산)
results/    native.jsonl, native_run2.jsonl, native_summary.csv, evm_tx_costs.csv, state_costs.csv,
            key_registration_breakeven.csv, summary.json
evm/results gas_exec.csv, e2e_prague.json, e2e_amsterdam.json, state_costs.json, forge_test.txt
```

## 한계 (자체 피드백)

- Falcon·ML-DSA의 EVM 가스는 직접 재현하지 않았습니다. 외부 저장소의 테스트 스위트 실행이 이번 세션의 자동 안전 검사에서 막혔고, 공개 수치와 독립 재현 논문 값을 인용했습니다.
- 이 저장소의 SLH-DSA 검증기는 SHA-256 프리컴파일 가격으로 계산한 하한(해시당 약 208가스 × 2,128회 = 약 44만 가스)의 약 1.7배입니다. 더 최적화할 여지가 있습니다.
- 하드웨어 지갑에서의 서명 시간, STARK 안에서 서명을 증명하는 비용(Gnomon L2의 실제 비용 동인), 부채널 저항성은 측정하지 않았습니다.
- Glamsterdam 규칙(EIP-7976, EIP-2780, EIP-8037, EIP-8038)은 Last Call 단계라 바뀔 수 있습니다. Sepolia는 2026-10-06부터 이 규칙으로 돌고 있습니다. amsterdam 측정은 anvil(revm) 구현 기준이며, 다른 클라이언트와 직접 대조하지는 않았습니다. leanSPHINCS 파라미터도 2026-12-14에 바뀌었습니다(5,646 B에서 6,772 B).

## 라이선스

MIT. `evm/src/Lamport.sol`은 gnomon-prototype에서 복사했습니다. 의존성: liboqs(MIT), libsecp256k1(MIT), forge-std(MIT/Apache-2.0).
