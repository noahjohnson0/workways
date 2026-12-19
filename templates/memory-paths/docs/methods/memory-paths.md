# "Memory is the limit": measure every path first

A kernel that streams far more bytes than it computes on is limited by memory. That is often true and often said too early: what was
measured is one path to memory, usually the plain load instruction, and the chip has others.

## When this applies

- The profile says a step is limited by bandwidth, and the next move would be to shrink the data or drop the idea.
- The unit is an accelerator with its own on-chip memory: NPU, DSP, a GPU with local or tile memory.
- A published number for the same chip family is well above yours.

## The check

1. **Compute the bytes.** Bytes per step divided by the measured GB/s. If that explains most of the time, the read is the lever. If not,
   stop here, the problem is elsewhere.
2. **List every path from RAM to the arithmetic.** Typical ones:
   - plain vector loads, with and without prefetch
   - a copy engine (DMA) into on-chip memory, with the arithmetic reading from there
   - another buffer type or mapping: cached against uncached, image against buffer, huge pages
   - another unit on the same chip that has a wider port
3. **Search for published numbers per path**, with the exact chip. Write them down as theirs. They are a reason to measure, not a result.
4. **Measure each path three ways:** the copy alone, the copy with the real arithmetic running, and both while the other units are busy as they
   are in production. Only the second and third count.
5. **Write the path next to every bandwidth number.** "33 GB/s by vector loads", never "the NPU reads 33 GB/s".

## Copy engines: what goes wrong

- **Copy, then compute, one after the other.** The two times add up. With a 74 GB/s copy and a 109 GB/s read from on-chip memory, the serial
  version gets about 44 GB/s: 1 / (1/74 + 1/109). Use two buffers, so that one fills while the other is computed.
- **Blocks that are too small.** Starting a copy costs time. Sweep the block size and the queue depth.
- **No time limit.** A descriptor with a bad address can leave the wait loop running forever. Bound the wait, return an error, and keep the
  old path as the fallback.
- **Stale data.** Copy engines may not see what still sits in a CPU cache. Flush or map accordingly, and compare checksums.
- **Same speed, other bits.** Moving the data must not change the result. Compare the output bit for bit with the plain path.

The 74 and 109 GB/s are from Cai et al., "Is Your NPU Ready for LLMs?", arXiv 2607.05475, measured on a Xiaomi 15.

## Block for AGENTS.md

```markdown
- "Memory is the limit" is a claim about one path to memory. Before writing it, list every path the unit has (plain loads, a copy engine
  into on-chip memory, another buffer type) and measure each one with the real arithmetic running. Name the path beside every GB/s.
```
