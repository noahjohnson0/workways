## Checks

- See a check fail once before you trust its green. Try it on something you know is there.
- Tell "found nothing" from "did not run": look at exit codes, never hide errors in loops, require counts above zero.
- A backup is proven by a restore that the real program opens, not by checksums.
- Tests don't use tight clock limits, today's date or fixed waits.
- Report what you didn't check together with the result.

Method: docs/methods/false-green.md
