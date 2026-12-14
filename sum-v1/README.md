# Sum v1: 보안 예산 시뮬레이션

연구 질문: **데이터 수요로 운영되는 자체 L1은 언제 스스로의 보안 비용을 감당할 수 있나?**

학습·포트폴리오용 모델입니다. 모든 달러 수치는 가정이며 예측이나 투자 판단 근거가 아닙니다.

## 실행

```bash
python3 sim.py                    # 기본값으로 3개 시나리오 실행
python3 sim.py --k 40 --L 50      # 파라미터 바꿔 보기
python3 sim.py --help             # 전체 파라미터

# v1 변경안: 매출의 20%를 validator에게, staking 발행 20M → 5M, validator 10곳
python3 sim.py --fee_share 0.2 --stake_first 20000000 --stake_last 5000000 --n_validators 10 --out v1.csv
```

Python 3.10 이상, 표준 라이브러리만 사용합니다.

산출물
- `results.csv`: 시나리오(bear, base, bull) × 10년, 연도별 지표
- `results.summary.json`: 시나리오별 요약과 임계값
- `simulator/index.html`: 같은 모델을 브라우저에서 슬라이더로 움직여 보는 계산기

## 모델

| 기호 | 뜻 | 기본값 |
|---|---|---|
| D | 1년간 Data Credit에 쓰인 달러 (수요) | 시나리오별 |
| k | 시장이 수요의 몇 배로 유통 시총을 매기는가 | 20 |
| P(t) | 출시 프리미엄, 반감기 2년 | 시작 $20M |
| s | 스테이킹 비율 | 0.40 |
| L | Sum 데이터에 의존하는 계약 가치 ÷ D | 20 |
| δ | 공격자가 잃는 stake 가치 비율 | 1.0 |
| i | 스테이킹 인플레이션율 | 연 30M → 20M SUM |
| fee_share | 매출 중 소각하지 않고 validator에게 주는 비율 | 0 |

```
유통 시총        M = k·D + P(t)
소각률           burn / supply = D / M            (BME 항등식)
공격 비용        CoC_halt = δ·s·M/3,  CoC_false = δ·s·M·2/3
공격 이익        PfC = L·D
안전 여유        margin = CoC_false / PfC          (1 이상이면 안전)
보안 지출 비율   staking 발행 USD / D = i·k_eff
validator 수     floor(take · staking 발행 USD / opex)
```

프리미엄이 사라진 뒤(M ≈ k·D)의 닫힌 식

```
안전 조건          L ≤ δ·(2/3)·s·k
보안 지출 ≤ 매출   i·k ≤ 1
순디플레이션       1/k > 발행률
validator 유지     D ≥ N·opex / (take·i·k)
```

## 시나리오

| | 첫해 D | 연 성장률 | 근거 |
|---|---|---|---|
| bear | $0.05M | 20% | 수요가 거의 안 붙는 경우 |
| base | $0.2M | 50% | 10년 뒤 연 $7.7M. Helium의 2026년 Data Credit 정산 규모(분기 $0.7M~$3.4M)와 같은 자릿수 |
| bull | $0.5M | 80% | 10년 뒤 연 $99M |

## 한계

- 시총을 `k·D + P(t)`로 두는 것은 단순화입니다. 실제 시장은 서사와 유동성에 더 크게 움직입니다.
- 공격 비용은 "기존 stake의 2/3를 장악하고 그 가치의 δ를 잃는다"로 잡았습니다. 대량 매수의 가격 충격, 뇌물 공격, 위임 stake의 대리인 문제는 넣지 않았습니다.
- L, opex, take는 근거가 약한 가정입니다. 슬라이더로 민감도를 보는 용도로만 쓰세요.
- 연 단위 계산이라 분기·월 단위 변동(언락 절벽, 가격 급락)은 보이지 않습니다.
