# Benchmarks

<!-- Copy to docs/benchmarks.md. Budget: 15 KB. Row-level data stays in results.jsonl; this page explains it. -->

<What is compared, on what workload.> Every number in the result tables is a row in
[`results.jsonl`](../results.jsonl); section 5 names the rows. Tables are rebuilt by `scripts/<build-tables>`.

1. [Method](#1-method)
2. [Machine](#2-machine)
3. [Software and inputs](#3-software-and-inputs)
4. [Commands](#4-commands)
5. [Results](#5-results)
6. [Correctness](#6-correctness)

## 1. Method

- **What is measured.** <Each metric: numerator, denominator, where the clock starts and stops, on which side
  (client or in-process), the same for every system.>
- **Warm-up and caches.** <Identical for every system; what is untimed.>
- **Repeats.** <k interleaved repeats per cell, rotated order, same machine and day. The rule that picks the
  published number (median, with spread).>
- **Contention.** <How the machine state was sampled, and what makes a row invalid. A failed probe invalidates the
  row; it never counts as idle.>
- **Inputs.** <Prompt set or dataset: source URLs, revision, tokenizer, lengths, hash. A row records the hash.>

## 2. Machine

| field | value |
|---|---|
| model, identifier | <...> |
| CPU | <chip, P+E core counts> |
| GPU | <core count> |
| memory, rated bandwidth | <size>, <GB/s> |
| storage | <if the workload reads from disk> |
| OS | <version> |
| changed limits | <every sysctl or power setting, or "none"> |
| power | <mains or battery> |

## 3. Software and inputs

| system | version or commit | weights or data (file, revision, hash) | mode |
|---|---|---|---|
| <this project> | <...> | <...> | <plain / accelerated> |
| <competitor> | <...> | <...> | <its recommended settings, cited> |

<Differences between systems' inputs, with size and bits per weight of each.>

## 4. Commands

```
<every command, with every flag that was set>
```

## 5. Results

<Tables: median and spread per cell, n per cell, like with like. A tie within noise is written as a tie.
Rows: <file> lines or ids. Resource trades disclosed here, next to the table they help.>

## 6. Correctness

<Reference and version, what was compared, what was not, tolerance, the reference's own noise. Link
docs/correctness.md for the detail.>
