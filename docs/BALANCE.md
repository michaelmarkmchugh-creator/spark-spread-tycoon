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

## How to re-run

```
lune run tests/balance.luau
```

`tests/run.luau` checks the same ordering on 120 days: naive stays between $0 and $40,000, expert beats average, average beats always-Max, and always-Max is best on fewer than 40% of days.
