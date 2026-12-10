# Balance

Four habits played 400 market days. Each day builds a forecast, the habit bids from that forecast, and the plant is paid the cleared real-time price (noise and spikes included). No alarms. Ambient is 72 F.

Fuel is **$8.10/MMBtu**. At that price a full-load hour burns about **$57/MWh**, so a print under the fuel cost loses money. The price floor stays $34/MWh. Running every hour at the floor loses money. That is the point of the pass: Max is not free money.

| Habit | What it bids | Average day |
| --- | --- | --- |
| Naive | Medium (210 MW) every hour | $14,313 |
| Average | The four block buttons from the forecast | $103,373 |
| Expert | Max when the forecast covers fuel, otherwise Off | $108,738 |
| Always Max | 300 MW every hour | $81,867 |

Always Max was the best of the four on **71 of 400** days (18%). It is not the habit to teach.

The base forecast pre-fills **Overnight Off, Morning Max, Afternoon Peak Max, Evening Off**. Hour ending 07 sits inside the morning Max block and still loses about $2,900 at the forecast, because $52/MWh is under the $57/MWh fuel cost. An hour-by-hour plan skips that hour. That is the gap between Average and Expert.

A shaped default offer (low overnight, full on the peak) finishes the forecast day at about **$27,747**. The same offer at a flat $34/MWh loses money.

## What changed

`Plant.FuelPriceDollarsPerMmBtu` moved from $3.25 to $8.10. Block buttons now need a $52 / $58 / $66 average before they suggest Low, Medium, or Max. Below $52 the suggestion is Off.

## Day types

Each row is 200 days of that type alone. The morning ticker names the type. The first teaching day stays Ordinary so the notes are not a windy night. Fuel on a gas spike is 1.6×, about $91/MWh at full load. A windy night lets hours 1–6 print below $0/MWh. A grid emergency caps hour ending 15 at $250/MWh.

| Day | Naive | Block suggestion | Hour-by-hour | Always Max |
| --- | --- | --- | --- | --- |
| Ordinary | $13,340 | $101,726 | $107,942 | $80,476 |
| Heat wave | $90,978 | $212,638 | $218,854 | $191,388 |
| Shoulder | -$38,908 | $16,159 | $24,111 | $5,837 |
| Gas spike | -$184,432 | -$17,610 | $9,600 | -$165,203 |
| Windy night | -$60,778 | $101,726 | $107,942 | -$25,405 |
| Grid emergency | $43,436 | $144,722 | $150,938 | $123,472 |

On every special day the hour-by-hour plan beats always-Max. A gas spike and a windy night punish staying online overnight.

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
