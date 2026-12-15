# Sepolia 배포 기록 (v0.2)

공개 테스트넷 배포입니다. 감사받지 않은 학습·연구용 코드이고, 테스트 ETH만 씁니다. 절차는 [DEPLOY-SEPOLIA.md](../DEPLOY-SEPOLIA.md)를 보세요.

## 컨트랙트

| 컨트랙트 | 주소 | 탐색기 |
| --- | --- | --- |
| `TimeVault` | `0xaF9e73672B8A305Aea54C6874dcaDA45B52cFC2D` | [Etherscan](https://sepolia.etherscan.io/address/0xaF9e73672B8A305Aea54C6874dcaDA45B52cFC2D) · [Blockscout](https://eth-sepolia.blockscout.com/address/0xaF9e73672B8A305Aea54C6874dcaDA45B52cFC2D) · [Sourcify](https://repo.sourcify.dev/11155111/0xaF9e73672B8A305Aea54C6874dcaDA45B52cFC2D) |
| `ChronoScheduler` | `0x43EaA0D468a3d66A8EfbD9ac7f81dEb565F69274` | [Etherscan](https://sepolia.etherscan.io/address/0x43EaA0D468a3d66A8EfbD9ac7f81dEb565F69274) · [Blockscout](https://eth-sepolia.blockscout.com/address/0x43EaA0D468a3d66A8EfbD9ac7f81dEb565F69274) · [Sourcify](https://repo.sourcify.dev/11155111/0x43EaA0D468a3d66A8EfbD9ac7f81dEb565F69274) |

## 배포 트랜잭션

| 항목 | `TimeVault` | `ChronoScheduler` |
| --- | --- | --- |
| 트랜잭션 | [`0xe58988bb…6864a`](https://sepolia.etherscan.io/tx/0xe58988bb59af9cd370cbf70eca3a9e9821350457cd93e010f986dfb8fea6864a) | [`0x7b6b934a…cf5ed`](https://sepolia.etherscan.io/tx/0x7b6b934a6b1a77db378a17a12e64e4be34158dee8c6fe947f5580786eadcf5ed) |
| 블록 | 12,340,670 | 12,340,671 |
| 사용 가스 | 12,641,062 | 7,960,074 |
| 실효 가스 가격 | 0.00114 gwei | 0.00118 gwei |

- 네트워크: 이더리움 Sepolia (체인 ID 11155111)
- 배포 시각: 2026-12-15 05:03 UTC
- 배포자: `0x28876c9DD343899c76328C41EE8322F8788FF529` (테스트 전용 지갑, Foundry 암호화 키스토어로 서명)
- 소스: 이 저장소의 커밋 `67b74f9` (컨트랙트 코드는 v0.2 커밋 `5624961`과 같음)
- 컴파일러: solc 0.8.30, 최적화 200회, EVM `cancun`
- 배포 비용: 테스트 ETH 약 0.0000236 (가스 20,601,136 × 약 0.00115 gwei)

## 생성자 인자

| 인자 | 값 |
| --- | --- |
| `TimeVault.owner` | `0x28876c9DD343899c76328C41EE8322F8788FF529` |
| `TimeVault.guardian` | `0x93777Ac4C3B8a4755DceB9041B246e4B91e21CE3` |
| `TimeVault.recoveryAddress` | `0xC8907e405E9E6b46142705379157AD45B94434fA` |
| `TimeVault.delay` | 172800초 (48시간, 계약이 허용하는 최솟값) |
| `TimeVault.panicHash` | `0xe4a1550d90cf04584de6899924f6ec08a0cb2dff217e01601b28cc98503d3121` |
| `ChronoScheduler.feeRecipient` | `0x28876c9DD343899c76328C41EE8322F8788FF529` |
| `ChronoScheduler.feePerJob` | 10,000,000,000,000 wei (0.00001 ETH) |

## 소스 검증

- **Sourcify: 두 컨트랙트 모두 `exact_match`.** 생성 바이트코드와 런타임 바이트코드가 둘 다 일치하고, 메타데이터 해시까지 같습니다. 검증 시각은 2026-12-15 05:03 UTC입니다.
- **재현성:** 배포에 쓴 Windows 빌드(줄바꿈 CRLF)와 GitHub 커밋에서 받은 Linux 빌드(줄바꿈 LF)의 바이트코드가 같습니다. Foundry가 컴파일 전에 줄바꿈을 LF로 맞추기 때문입니다.
  누구나 이 커밋을 받아 `forge build`를 돌리면 아래 메타데이터 해시를 담은 같은 바이트코드를 얻습니다.

  | 컨트랙트 | 바이트코드 끝의 메타데이터 IPFS 해시 (CBOR) |
  | --- | --- |
  | `TimeVault` | `6bc53e8ceaa361e4ed2471fd793e043a2735eda041c450bf9b5ba2d049c2e2f9` |
  | `ChronoScheduler` | `46e4f697dccd7b4e02fe7a1624ae37e2ef1a6b1e1b3de1a955d7fd8b0187fe12` |

- **Etherscan:** 아직 검증 전입니다(선택 사항, 무료 API 키 필요). Blockscout는 Sourcify에 올라간 소스를 보여 줍니다.

## 관찰: 배포 가스가 로컬보다 6.9배 많았던 이유

로컬 체인(anvil) 리허설에서는 두 컨트랙트 배포에 가스 2,972,164가 들었는데, Sepolia에서는 20,601,136이 들었습니다.
Sepolia는 2026-10-06에 Glamsterdam 업그레이드를 켰습니다. 측정값이 상태 생성 비용을 올리는 [EIP-8037](https://eips.ethereum.org/EIPS/eip-8037)의 공식과 맞아떨어지므로 이 EIP가 적용된 것으로 봅니다(측정에서 역산한 추정).
이 EIP에서 배포된 코드 1바이트의 저장 비용은 200 가스에서 1,530 가스로, 새 저장 슬롯은 20,000에서 97,920으로, 새 계정은 25,000에서 183,600으로 오릅니다.

| 컨트랙트 | 런타임 크기 | 코드 저장 비용 (1,530 × 바이트) | 실제 사용 가스 |
| --- | --- | --- | --- |
| `TimeVault` | 7,817 바이트 | 11,960,010 | 12,641,062 |
| `ChronoScheduler` | 4,941 바이트 | 7,559,730 | 7,960,074 |

배포 가스의 약 95%가 코드 저장 비용입니다. 메인넷에도 같은 규칙이 들어가면, 사용자마다 `TimeVault`를 새로 배포하는 방식은 비싸집니다. 최소 프록시(EIP-1167 클론)처럼 코드를 한 번만 올리고 공유하는 구조가 설계 과제가 됩니다.
Sepolia의 가스 가격이 사실상 0이라 이번 배포 비용은 테스트 ETH 0.0000236 정도였습니다.

## 온체인 시연

로컬 시연(`demo/local-demo.sh`)을 실제 시간으로 재현합니다. 명령은 [`script/OnchainDemo.s.sol`](../script/OnchainDemo.s.sol)에 있습니다.

| 단계 | 상태 | 트랜잭션 |
| --- | --- | --- |
| 0일차 (2026-12-15 05:12 UTC) | 완료 | 아래 표 |
| 48시간 뒤: 출금 실행, 결제 실행, 수수료 지급 | 2026-12-17 05:12 UTC부터 가능 | |
| 키 도난 훈련: 패닉 비밀 공개, 복구 주소로 이동 | 예정 | |

### 0일차

| 행동 | 트랜잭션 | 블록 | 가스 (로컬 리허설) |
| --- | --- | --- | --- |
| 금고에 0.01 ETH 입금 | [`0xa33cde26…b740a`](https://sepolia.etherscan.io/tx/0xa33cde263620740ee3e956ffd134565f5d08b049b786443db7fde0ab6f5b740a) | 12,340,714 | 22,491 (22,491) |
| guardian에게 0.002 ETH 출금 예약 (op 0) | [`0x06c7f919…472e8`](https://sepolia.etherscan.io/tx/0x06c7f9198cfa5cb8b2ca0dd55488ec118d0ab0f3bf2f095de2701ff192c472e8) | 12,340,715 | 465,285 (119,305) |
| guardian에게 0.001 ETH 예약 결제 (job 0, 팁 0.0001) | [`0xc0dd19af…5dd9f2`](https://sepolia.etherscan.io/tx/0xc0dd19afc53ca46bad95a6381bc4db098db5a7d21e05d3f86e81f9b3cb5dd9f2) | 12,340,716 | 688,881 (160,961) |

- 출금 op 0은 2026-12-15 05:12:12 UTC에 예약됐고, `readyAt` = 1797484332 (2026-12-17 05:12:12 UTC)입니다. 그 전에는 `execute`가 막히는 것을 시뮬레이션으로 확인했습니다. 7일 유예가 지나면(2026-12-24 05:12 UTC) 만료됩니다.
- 예약 결제 job 0은 2026-12-15 05:21:24 UTC부터 7일 동안 누구나 실행할 수 있고, 실행한 사람이 팁을 받습니다.
- 새 저장 슬롯을 만드는 트랜잭션은 로컬보다 3.9~4.3배 많은 가스를 썼습니다. 위의 EIP-8037 관찰과 같은 원인(새 슬롯 97,920 가스)으로 봅니다. 값만 옮기는 입금은 그대로였습니다.
- 이더 이동마다 `0xffff…ffff` 주소에서 `Transfer` 로그가 찍혔습니다. 이더 송금도 ERC-20처럼 로그를 남기는 Glamsterdam의 변경(EIP-7708로 추정)입니다.
