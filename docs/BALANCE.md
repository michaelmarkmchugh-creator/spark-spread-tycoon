# Balance

Four habits played 400 market days. Each day builds a forecast, the habit bids from that forecast, and the plant is paid the cleared real-time price (noise and spikes included). No alarms. Ambient is 72 F.

Fuel is **$8.10/MMBtu**. At that price a full-load hour burns about **$57/MWh**, so a print under the fuel cost loses money. The price floor stays $34/MWh. Running every hour at the floor loses money. That is the point of the pass: Max is not free money.

| Habit | What it bids | Average day |
| --- | --- | --- |
| Naive | Medium (210 MW) every hour, ignoring the forecast | $14,313 |
| Block suggestion | The four block buttons from the forecast | $103,373 |
| Pre-filled default | The block suggestion, submitted if the player never bids | $103,373 |
| Expert | Max when the forecast covers fuel, otherwise Off | $108,738 |
| Always Max | 300 MW every hour | $81,867 |

Always Max was the best of the four on **71 of 400** days (18%). It is not the habit to teach.

Naive is Medium, **210 MW**, in all 24 hours. It does not read the forecast, the fuel multiplier, the windy floor, or the emergency cap. It is a comparison habit. It is not what an untouched player runs.

If the day-ahead window closes and the player has not submitted a plan, days 1–3 submit the block suggestion. From day 4, the same empty bid submits the auto plan. `AUTO_PLAN_EFFICIENCY` is **0.85**. For each day-part the game tries Off and then every 10 MW from minimum load up to the suggestion, and keeps the megawatts whose forecast margin is closest to 85% of that block's suggestion. It never bids above the suggestion, and it will not take a block that projects a loss when the suggestion is profitable. The cash is not scaled. The plant really runs those megawatts. On a gas spike the suggestion is already near break-even, so the closest safe point is the suggestion itself.

The base forecast pre-fills **Overnight Off, Morning Max, Afternoon Peak Max, Evening Off**. Hour ending 07 sits inside the morning Max block and still loses about $2,900 at the forecast, because $52/MWh is under the $57/MWh fuel cost. An hour-by-hour plan skips that hour. That is the gap between Average and Expert.

A shaped default offer (low overnight, full on the peak) finishes the forecast day at about **$27,747**. The same offer at a flat $34/MWh loses money.

## What changed

`Plant.FuelPriceDollarsPerMmBtu` moved from $3.25 to $8.10. Block buttons simulate Off, Low, Medium, and Max and keep the level that makes money. Off wins a tie.

## Day types

Each row is 200 days of that type alone. The morning ticker names the type. The first teaching day stays Ordinary so the notes are not a windy night. Fuel on a gas spike is 1.6×, about $91/MWh at full load. A windy night lets hours 1–6 print below $0/MWh. A grid emergency caps hour ending 15 at $250/MWh.

| Day | Block suggestion | Days 1–3 empty bid | Auto plan (day 4+) | Hour-by-hour | Always Max | Naive |
| --- | --- | --- | --- | --- | --- | --- |
| Ordinary | $101,726 | $101,726 | $87,879 | $107,942 | $80,476 | $13,340 |
| Heat wave | $212,638 | $212,638 | $179,693 | $218,854 | $191,388 | $90,978 |
| Shoulder | $16,159 | $16,159 | $14,225 | $24,111 | $5,837 | -$38,908 |
| Gas spike | $1,108 | $1,108 | $1,108 | $9,600 | -$165,203 | -$184,432 |
| Windy night | $101,726 | $101,726 | $87,879 | $107,942 | -$25,405 | -$60,778 |
| Grid emergency | $144,722 | $144,722 | $125,947 | $150,938 | $123,472 | $43,436 |

Days 1–3 match the block suggestion. From day 4 the auto plan lands near 85% of that margin on an ordinary day ($87,879 / $101,726), a heat wave, a shoulder, a windy night, and a grid emergency. The gas-spike suggestion is only about $1,108, so stepping down would miss 85% by more than staying put, and the auto plan keeps it. Every auto-plan row is still green. Naive still loses on a shoulder day, a gas spike, and a windy night. The first three days are Ordinary or Heat wave only.

### Gas spike buttons, before and after

The buttons used to score fuel at the normal $57/MWh even when the day charged 1.6×, about $91/MWh. They recommended blocks that looked profitable and then lost money. They now score each level with that day's fuel multiplier, the windy price floor, and the emergency cap. Off still wins a tie.

| Gas spike, 200 days | Block suggestion | Hour-by-hour | Always Max | Naive |
| --- | --- | --- | --- | --- |
| Before, normal fuel | -$17,610 | $9,600 | -$165,203 | -$184,432 |
| After, 1.6× fuel in the buttons | $1,108 | $9,600 | -$165,203 | -$184,432 |

The block suggestion is a small profit. Hour-by-hour still wins, because it can skip a thin hour inside a block the button holds. Windy nights and the emergency cap were already in the forecast the buttons saw. Passing the floor and the cap into the scorer keeps a later forecast from bidding through a price the market will not pay.

### Shoulder buttons, before and after

The block buttons are the main way to bid. The first shoulder cut used fixed price bands, so a thin afternoon was labeled Medium. Medium's heat rate is worse than full load, and that button lost money.

| Shoulder, 200 days | Block suggestion | Hour-by-hour | Always Max |
| --- | --- | --- | --- |
| Before, price bands | -$7,346 | $24,111 | $5,837 |
| After, profit-tested buttons | $16,159 | $24,111 | $5,837 |

Each day-part is now scored by simulating Off, Low, Medium, and Max on those hours. The button keeps the level that makes money. Off wins a tie. On a shoulder day the afternoon button is Max, which is a small profit, and the other three day-parts are Off. Hour-by-hour still wins, about 1.5× the buttons, because it can drop the one thin hour inside that afternoon block. The button has to hold the whole block.

## How to re-run

```
lune run tests/balance.luau
```

`tests/run.luau` checks the same ordering on 120 days: naive stays between $0 and $40,000, expert beats average, average beats always-Max, and always-Max is best on fewer than 40% of days.
