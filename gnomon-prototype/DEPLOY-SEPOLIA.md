# Gnomon 프로토타입을 Sepolia 테스트넷에 올리기

> **테스트넷 전용입니다.** 외부 감사를 받지 않은 코드라서, 배포 스크립트가 테스트넷 체인 ID가 아니면 스스로 멈춥니다(`Deploy.isTestChain`).
> 실제 자산이 든 지갑은 쓰지 말고, 이 가이드에서 새로 만드는 테스트 전용 지갑만 쓰세요.

## 한눈에 보기

| 항목 | 내용 |
| --- | --- |
| 올리는 것 | `TimeVault` 1개, `ChronoScheduler` 1개 (v0.2 코드). `GuardedBridge`는 테스트 안에서만 씁니다 |
| 네트워크 | 이더리움 Sepolia (체인 ID 11155111) |
| 비용 | 실제 돈 0원. 무료 테스트 ETH 0.02개 정도면 충분합니다 (가스비는 거의 0이고, 데모 금액은 대부분 내 다른 주소로 돌아옵니다) |
| 시간 | 준비와 배포 30분 안팎. 데모는 0일차, 그리고 48시간 뒤에 한 번 더 |
| 키 관리 | 개인 키는 내 PC의 암호화 키스토어에만 있습니다. 채팅, `.env`, 깃 어디에도 평문으로 두지 않습니다 |

이 가이드의 명령은 로컬 체인(anvil)에서 같은 순서로 끝까지 리허설했습니다(2026-12-15).
로컬 가스 사용량은 배포 2,972,164, 데모 세 단계 합계 680,609였습니다. Sepolia에서는 Glamsterdam 업그레이드(2026-10)의 상태 생성 비용 인상 때문에 배포에 20,601,136이 들었습니다([배포 기록](deployments/sepolia.md) 참고). 가스 가격이 사실상 0이라 비용은 테스트 ETH 0.0001개도 안 됩니다.

### v0.3.1(클론)로 다시 배포할 때 달라지는 점

이 가이드는 v0.2 배포를 기준으로 썼습니다. v0.3.1 코드로 2차 배포를 하면 아래가 달라집니다. 2026-12-15에 anvil의 amsterdam 규칙(Sepolia와 같은 가스 규칙)으로 리허설했습니다.

| 항목 | v0.3.1 |
| --- | --- |
| 올리는 것 | `CryptoClock`, `VaultFactory`(안에서 금고 공유 코드도 배포), 금고 클론 1개, `ChronoScheduler` |
| `.env`에 추가 | `CLOCK_GOVERNOR`, `CLOCK_COUNCIL` (서로 다른 주소). 두 번째 사용자부터는 `VAULT_FACTORY`, `CHRONO_SCHEDULER`에 1차 배포 주소를 적으면 클론만 만듭니다 |
| 가스 (리허설) | 시계 7,559,310 · 공장 21,623,645 · 클론 717,248 · 스케줄러 7,960,074, 합계 약 3,786만. 두 번째 사용자는 클론 하나 717,248뿐 (`VAULT_FACTORY`, `CHRONO_SCHEDULER` 지정) |
| 결과 읽기 | Foundry의 "Deployed contracts" 목록에서 `TimeVault`는 공유 코드이고 내 금고는 `-` 줄입니다. 내 금고 주소는 `== Return ==`의 `vault`입니다 |

**순서 주의.** 1차(v0.2) 배포의 `day2`와 `drill`을 먼저 끝내고 2차 배포를 하세요. 데모 스크립트는 마지막 `Deploy` 실행 기록(`broadcast/.../run-latest.json`)에서 주소를 읽으므로, 2차 배포를 하면 새 금고를 보게 됩니다. 이미 2차 배포를 했다면 `GNOMON_VAULT`, `GNOMON_SCHEDULER`에 1차 주소를 적고 실행하면 됩니다. v0.3.1의 `OnchainDemo`는 v0.2 금고와 v0.3.1 클론 둘 다에서 돌아가도록 고쳤습니다(로컬 체인에서 두 경우 모두 day0 → day2 → drill 통과).

공장 배포가 2,100만 가스를 넘지만 거래당 가스 상한(EIP-7825, 16,777,216)에 걸리지 않습니다. Glamsterdam의 EIP-8037은 새 상태 비용을 "상태 가스"라는 별도 칸으로 세고, 상한은 실행 가스에만 적용되기 때문입니다([EIP-8037](https://eips.ethereum.org/EIPS/eip-8037)).

## 먼저 알아 둘 개념

- **테스트넷.** 메인넷과 같은 규칙으로 돌지만 코인에 가치가 없는 공개 체인입니다. Sepolia는 앱과 컨트랙트 개발용으로 권장되는 이더리움 테스트넷입니다(Holesky는 2025년 9월에 종료).
- **가스와 테스트 ETH.** 트랜잭션마다 수수료(가스)를 냅니다. 테스트넷에서는 faucet(수도꼭지)에서 무료로 받은 테스트 ETH로 냅니다. 돈을 주고 사지 마세요.
- **RPC.** 내 PC가 블록체인 노드에 질문하고 트랜잭션을 보내는 주소입니다. 여기서는 가입이 필요 없는 공개 RPC를 씁니다.
- **키스토어(keystore).** 개인 키를 비밀번호로 암호화한 파일입니다. Foundry는 `~/.foundry/keystores`에 두고, 서명할 때만 비밀번호를 묻습니다. 개인 키를 `.env`에 평문으로 적는 흔한 방식보다 안전합니다.
- **시뮬레이션과 브로드캐스트.** `forge script`는 먼저 내 PC에서 트랜잭션을 돌려 보고(시뮬레이션, 서명 불필요), `--broadcast`를 붙여야 실제로 서명해서 보냅니다. "보내기 전에 돌려 본다"가 기본 습관입니다.
- **소스 검증(verification).** 체인에는 컴파일된 바이트코드만 올라갑니다. 소스를 공개 저장소 [Sourcify](https://sourcify.dev)에 올려 "이 바이트코드는 이 소스에서 나왔다"를 누구나 확인하게 합니다. API 키가 필요 없습니다.
- **체인 ID.** 네트워크마다 붙은 번호입니다. Sepolia는 11155111, 이더리움 메인넷은 1입니다.

## 역할 주소 세 개

`TimeVault`는 서로 다른 세 주소를 요구합니다. 데모에서는 셋 다 내가 만든 테스트 지갑입니다.

| 지갑 이름 | 금고에서의 역할 | 데모에서 하는 일 |
| --- | --- | --- |
| `gnomon-owner` | 소유자. 출금 예약과 실행 | 배포와 모든 데모 트랜잭션에 서명. 테스트 ETH는 이 주소에만 필요 |
| `gnomon-guardian` | 보호자. 취소와 패닉만 가능 | 예약 출금과 예약 결제를 받는 "친구" |
| `gnomon-recovery` | 복구 주소. 배포 후 바꿀 수 없음 | 키 도난 훈련에서 금고 잔액을 전부 받음 |

## 1단계. Foundry 설치 (한 번만)

Windows에서는 PowerShell을 열고 [공식 설치 문서](https://www.getfoundry.sh/introduction/installation)의 명령을 그대로 붙여 넣습니다.

```powershell
$bin = "$env:USERPROFILE\.foundry\bin"
New-Item -ItemType Directory -Force -Path $bin | Out-Null
Invoke-WebRequest https://github.com/foundry-rs/foundryup/releases/latest/download/foundryup_win32_amd64.exe -OutFile "$bin\foundryup.exe"
[Environment]::SetEnvironmentVariable('Path', "$bin;" + [Environment]::GetEnvironmentVariable('Path', 'User'), 'User')
$env:Path = "$bin;$env:Path"
foundryup
```

macOS, Linux, Git Bash, WSL에서는 `curl -L https://foundry.paradigm.xyz | bash`를 실행하고 터미널을 다시 연 뒤 `foundryup`을 실행합니다.
새 터미널에서 `forge --version`이 버전을 보여 주면 성공입니다.

## 2단계. 테스트 전용 지갑 세 개 만들기

PowerShell:

```powershell
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.foundry\keystores" | Out-Null
cast wallet new "$env:USERPROFILE\.foundry\keystores" gnomon-owner
cast wallet new "$env:USERPROFILE\.foundry\keystores" gnomon-guardian
cast wallet new "$env:USERPROFILE\.foundry\keystores" gnomon-recovery
```

macOS, Linux, Git Bash: `mkdir -p ~/.foundry/keystores` 뒤에 `cast wallet new ~/.foundry/keystores gnomon-owner` (나머지 둘도 같은 방식).

- 명령마다 비밀번호를 묻습니다. 입력해도 화면에 아무것도 안 보이는 게 정상입니다. 비밀번호 관리자에 저장하세요.
- 명령마다 `Address: 0x...`가 찍힙니다. 주소는 공개 정보라서 메모해도, 남에게 보여 줘도 됩니다.
- 개인 키는 화면에 나오지 않고 암호화 파일에만 들어갑니다. **경로 없이 `cast wallet new`만 치면 개인 키가 화면에 그대로 찍히니** 경로를 꼭 붙이세요.
- 주소를 다시 보려면 `cast wallet address --account gnomon-owner` (비밀번호 입력).

## 3단계. 테스트 ETH 받기

`gnomon-owner` 주소로 테스트 ETH를 0.02개 이상(여유 있게 0.05개) 받습니다. 아래 중 하나면 됩니다.
목록은 2026-09 기준으로 작동이 확인된 곳입니다([출처](https://github.com/dallaspu/sepolia-faucets-2026)). 조건은 바뀔 수 있습니다.

| faucet | 조건 |
| --- | --- |
| [Google Cloud Web3 Faucet](https://cloud.google.com/application/web3/faucet/ethereum/sepolia) | 구글 계정. 메인넷 잔액 불필요 |
| [pk910 PoW Faucet](https://sepolia-faucet.pk910.de/) | 가입 없음. 브라우저가 계산(작업 증명)한 만큼 지급 |
| [QuickNode Faucet](https://faucet.quicknode.com/ethereum/sepolia) | 가입 없음. 12시간마다 |

잔액 확인: `https://sepolia.etherscan.io/address/<owner 주소>`를 열거나

```bash
cast balance --ether <owner 주소> --rpc-url https://ethereum-sepolia-rpc.publicnode.com
```

## 4단계. 코드 준비

```bash
cd <tmime 저장소 폴더>/gnomon-prototype
forge install --no-git foundry-rs/forge-std@v1.18.0 OpenZeppelin/openzeppelin-contracts@v5.7.0
forge test
```

`136 tests passed`가 나오면 준비가 끝났습니다. Foundry 1.10 이상은 한 파일의 불변식 테스트를 한 묶음으로 세서 `124 tests passed`로 보이는데, 위쪽에 `[PASS] invariant_...`가 15줄 있으면 같은 결과입니다. (Windows에서 줄바꿈이 CRLF로 바뀌어도 Foundry가 컴파일 전에 LF로 맞추므로 바이트코드는 같습니다.)

## 5단계. `.env` 작성 (공개 정보만)

```powershell
copy .env.example .env
notepad .env
```

macOS, Linux에서는 `cp .env.example .env` 뒤에 편집기로 엽니다. 채울 칸은 다섯 개입니다.

1. `VAULT_OWNER`, `VAULT_GUARDIAN`, `VAULT_RECOVERY`: 2단계에서 나온 세 주소
2. `FEE_RECIPIENT`: `VAULT_OWNER`와 같은 주소
3. 패닉 비밀과 그 해시. 먼저 비밀을 만듭니다.

   ```bash
   cast keccak "gnomon sepolia drill 아무 문장이나 길게"
   ```

   나온 `0x...` 값을 `DEMO_PANIC_SECRET`에 넣습니다. 이어서 그 값의 해시를 만듭니다.

   ```bash
   cast keccak 0x방금나온값
   ```

   나온 값을 `VAULT_PANIC_HASH`에 넣습니다.

**해시 잠금(hash lock)이란?** 체인에는 비밀의 해시만 올라가고, 나중에 비밀 자체를 공개하는 순간 패닉이 걸립니다. 해시 함수는 양자 컴퓨터로도 거꾸로 풀기 어렵다고 보기 때문에, 서명 방식이 깨지는 상황에서도 이 길은 남습니다.
테스트넷 데모라서 비밀을 `.env`에 두지만, 실제 금고라면 무작위 32바이트(예: Git Bash에서 `openssl rand -hex 32`)를 만들어 오프라인에 보관합니다.

## 6단계. 모의 배포 (서명 없음, 비용 없음)

```bash
forge script script/Deploy.s.sol:Deploy --rpc-url sepolia --sender <owner 주소>
```

확인할 것:

- `chain id 11155111`
- `panic secret on true`
- `TimeVault`, `ChronoScheduler` 예상 주소 두 줄
- `Estimated amount required`가 owner 잔액보다 작음
- 마지막 줄 `SIMULATION COMPLETE`

## 7단계. 실제 배포와 소스 검증

```bash
forge script script/Deploy.s.sol:Deploy --rpc-url sepolia --account gnomon-owner --broadcast --verify --slow
```

| 옵션 | 뜻 |
| --- | --- |
| `--account gnomon-owner` | 키스토어로 서명합니다. 비밀번호를 한 번 묻습니다 |
| `--broadcast` | 실제로 네트워크에 보냅니다 |
| `--verify` | 소스를 Sourcify에 올려 검증합니다 (기본값, 키 불필요) |
| `--slow` | 앞 트랜잭션이 확정된 뒤에 다음 것을 보냅니다 |

`ONCHAIN EXECUTION COMPLETE & SUCCESSFUL`과 두 컨트랙트 주소가 나오면 성공입니다.
기록은 `broadcast/Deploy.s.sol/11155111/run-latest.json`에 남습니다(트랜잭션 해시, 주소, 그때의 git 커밋).

확인 링크 (`<주소>`를 바꿔 넣으세요):

- Etherscan: `https://sepolia.etherscan.io/address/<주소>`
- Blockscout: `https://eth-sepolia.blockscout.com/address/<주소>` (Sourcify 검증 소스와 Read/Write 탭)
- Sourcify: `https://repo.sourcify.dev/11155111/<주소>`

검증만 실패했다면 배포는 이미 된 것입니다. 새 트랜잭션 없이 검증만 다시 합니다.

```bash
forge script script/Deploy.s.sol:Deploy --rpc-url sepolia --account gnomon-owner --broadcast --resume --verify
```

Etherscan에도 소스를 올리고 싶다면(선택): etherscan.io 무료 계정에서 API 키를 만들어 `.env`에 `ETHERSCAN_API_KEY=...`를 넣고, 위 명령 끝에 `--verifier etherscan`을 붙입니다.

## 8단계. 온체인 데모

로컬 시연(`demo/local-demo.sh`)을 실제 시간으로 재현합니다. 컨트랙트 주소는 7단계 기록에서 자동으로 읽습니다.

**0일차.**

```bash
forge script script/OnchainDemo.s.sol:OnchainDemo --sig "day0()" --rpc-url sepolia --account gnomon-owner --broadcast --slow
```

- 금고에 0.01 ETH 입금, guardian 주소로 0.002 ETH 출금 예약(48시간 대기)
- 10분 뒤부터 7일 동안 실행할 수 있는 0.001 ETH 예약 결제 등록 (실행자 팁 0.0001 ETH)
- `[simulated]` 줄은 "지금 실행하면 막힌다"를 내 PC에서만 확인한 결과입니다. 실패할 트랜잭션에 가스를 쓰지 않으려고 실제로 보내지 않습니다.

**48시간 뒤.**

```bash
forge script script/OnchainDemo.s.sol:OnchainDemo --sig "day2()" --rpc-url sepolia --account gnomon-owner --broadcast --slow
```

- 예약 출금 실행, 예약 결제 실행(실행한 사람이 팁을 받음), 프로토콜 수수료 0.00001 ETH를 수수료 주소로 지급
- 너무 일찍 돌리면 실행 가능 시각을 알려 주고 아무것도 보내지 않습니다

**마지막: 키 도난 훈련.** 금고를 영구히 은퇴시키므로 맨 끝에 합니다.

```bash
forge script script/OnchainDemo.s.sol:OnchainDemo --sig "drill()" --rpc-url sepolia --account gnomon-owner --broadcast --slow
```

- 소유자 키를 훔친 도둑이 전액 출금을 예약합니다. 대기 시간 때문에 바로 실행할 수 없습니다
- 패닉 비밀을 공개해 금고를 은퇴시키고, 잔액을 전부 복구 주소로 보냅니다
- 대기 시간이 지나도 도둑의 출금은 막혀 있습니다(시뮬레이션으로 확인)

## 문제 해결

| 증상 | 원인과 해결 |
| --- | --- |
| `forge`나 `cast`를 찾을 수 없음 | 새 터미널 창을 여세요. Path는 새 창부터 반영됩니다 |
| `insufficient funds` | owner 잔액 부족. 3단계를 다시 하세요 |
| `testnet only: this prototype is unaudited` | RPC가 테스트넷이 아닙니다. `.env`의 `SEPOLIA_RPC_URL`을 확인하세요 |
| RPC 오류, 시간 초과, `429` | 공개 RPC가 붐빕니다. `.env`의 `SEPOLIA_RPC_URL`을 `https://sepolia.drpc.org`나 `https://gateway.tenderly.co/public/sepolia`로 바꾸세요 |
| `ZeroAddress()` | `.env`의 주소 칸이 비었습니다. 특히 `FEE_RECIPIENT` |
| `InvalidRole()` | 세 역할 주소 중 같은 것이 있습니다 |
| `wait until the delay has passed` | 48시간이 아직 안 지났습니다. 출력된 시각 이후에 다시 하세요 |

## 배포 기록

배포된 주소, 트랜잭션 해시, 블록, 소스 검증 링크는 [`deployments/sepolia.md`](deployments/sepolia.md)에 남깁니다.
