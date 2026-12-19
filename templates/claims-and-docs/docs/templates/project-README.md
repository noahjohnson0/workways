# <name>

<!-- Copy to README.md. Budget: 3-4 KB. Everything else goes in docs/. Delete these comments. -->

<One paragraph: what it is, who it is for, what is public.>

| <what it supports> | <variant> | <limit> |
|---|---|---|
| <...> | <...> | <...> |

## Features

- **<feature>.** <One sentence, and the flag that controls it> ([<doc>](docs/<doc>.md#<section>)).
- **<feature>.** <Every claim here links to the doc that backs it.>

## Performance

<!-- One table, one machine, numbers from results.jsonl via a script. The machine line is not optional. -->

<Metric>, <workload>, <settings>. <Product model> (<identifier>, <CPU P+E cores>, <GPU cores>, <memory>,
<rated bandwidth>), <OS version>, measured <date>:

| <input size> | <this project> | <competitor A> | <competitor B> |
|---|---|---|---|
| <...> | <median> | <median> | <median> |

<Repeats per cell and spread. Any difference in inputs (weights, quantization). Any resource trade.>
Method, machines, versions and every command: [docs/benchmarks.md](docs/benchmarks.md).

## Install

```
<one install command>
<one first-run command>
```

## Limits

- <What it does not do. Short and specific.>

## Roadmap and license

[ROADMAP.md](ROADMAP.md). <License>. <Not affiliated with ...; credits in THIRD_PARTY.md>.
