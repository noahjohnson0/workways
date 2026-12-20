# False green: checks that pass without checking anything

## Problem

A check says "fine" and nothing was looked at. Agents run hundreds of checks a day and build the next step on each answer, so one false green costs more than a red one. Every case below happened.

## The rule

Before you trust a check, see it fail once. Run it on something that must fail, or on something you know is there, and only then on the real thing.

## Cases

| What was reported | What had happened | Do instead |
|---|---|---|
| "clean" | `check \|\| echo clean`, and the check died on a shell glob error | tell "found nothing" from "did not run" by exit code |
| "not on main yet", forever | the command line was wrong for every file | try it first on a file you know is on main |
| "no run found" | the list call was refused for a limit over the maximum, its error hidden | run the query once by hand, never hide its errors in a loop |
| "no duplicate job" | `grep -v grep` removed the job, because its own command contained grep | match on the pid or an exact name |
| "no gap in the restored data" | the restore was empty, the archive was missing | require a count above zero |
| backup OK, checksums match | an exclude pattern for live databases also dropped their snapshots | list what must be inside, open a restored copy with the real program |
| "main fails too" | the rebuild reused old object files, so it tested the same code | clean first, look for a string only that version has |
| "result: passed" | another log with the same end marker was printed into the awaited one | one marker per run |
| word not found | under `pipefail`, `cmd \| grep -q word` fails when `cmd` fails | capture the output, then search it |
| new build, same bug | a copied build folder pointed at a deleted checkout, so the old binary ran | clear the caches in a copy |
| backup job green every night | it predates the new data store and doesn't know it | every new store gets a backup line and a restore test |

## Writing a check that can't lie

- Print what was examined, with a count: "0 problems in 78 stores", not "OK".
- Stop when the input is missing.
- Give every run its own names for branches, files and markers.
- A required check that can never report counts as failed, not as waiting.
- For backups, the test is a restore on a real machine. Nothing else counts.
- Say what you didn't check in the same message as the result.

## Tests that go red without a fault

The opposite error gets good changes reverted.

- **A clock limit** ("under 50 ms") measures the machine's load. Count the work instead: rows built, passes over the list.
- **"Today"** breaks in the first minutes after midnight UTC. Give the test a fixed time.
- **A fixed wait** before looking at a page is too short on a busy machine. Poll for the result, up to a generous limit.
- **A sleeping display** runs no scroll animation, so UI tests fail on headless machines. Skip them with the reason, and run them somewhere awake.
- To prove it isn't your change, run the same test several times on your tree and on plain main, on the same machine. "It's probably load" proves nothing.
