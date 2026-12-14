# 1. Encore · L3 · 팬덤

**팬 활동을 양도 불가 기록(CHEER)으로 남기고, 그 기록으로 티켓 우선권과 투표권을 배분하는 L3.** 전체 초안은 [Fandom Appchain (L3) Litepaper v0](../encore-litepaper-v0.md)에 있고, 이 탭은 비교를 위한 요약이다.

## 핵심 설계

| 항목 | 내용 |
| --- | --- |
| 레이어 | L3. Arbitrum chain(AnyTrust)이 Arbitrum One에 정산하고, Arbitrum One이 Ethereum에 정산 |
| 합의·보안 | 상속. Optimistic fraud proof(BoLD) + 데이터 보관 위원회(DAC) |
| 용도 | 팬 활동 기록, CHEER 가중 티켓 추첨, 팬덤 투표 |
| 토큰 모델 | 2-token. FAN(거래 가능 ERC-20, gas·governance, 고정 10억 개 가정) + CHEER(양도 불가 SBT, 시즌별 50% 감쇠) |
| UX | Passkey smart account, paymaster 수수료 대납, 오프체인 본인인증 → 1인 1계정 |
| Governance | FAN 하원(프로토콜·treasury) + CHEER 상원(팬덤 의제), IP holder는 브랜드 의제에만 거부권 |

## 차별점

기존 팬 토큰은 가격이 팬 경험을 지배했다. Encore는 "팬심은 사고팔 수 없다"를 원칙으로, 혜택을 돈이 아니라 기록에 묶는다. 티켓은 선착순 대신 √CHEER 가중 추첨으로 배분해 봇의 순서 경쟁을 없앤다.

## 자체 비판

- **가장 치명적인 리스크:** IP 철수. 아티스트가 떠나면 혜택이 사라지고 루프가 멈춘다.
- **체인 필요성:** 추첨형 드롭이 순서 경쟁을 없애면서 자체 sequencer의 논거가 약해졌다. v0 기준 L3는 필수가 아니라 선택이다.
- **토큰:** FAN의 실수요가 약하다. "CHEER만 두고 ETH를 gas로 쓰는" 더 단순한 설계와 비교해야 한다.
