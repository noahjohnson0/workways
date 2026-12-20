# Moving a running agent session to another account

## Problem

A coding agent hits its account's usage limit in the middle of a task, and another account has room. Resuming the session there looks like one command. In practice the old process keeps running, the new one stops at a question nobody sees, the helpers and background builds are gone, and two processes write to one transcript.

This is the checklist for a tool or a lead agent that moves sessions, learned from moving several in one day.

## Before the move

- **Decide late.** Moving at 90% wastes the rest of the window. Prepare the handoff shortly before the limit, move on the agent's own limit error, and wait instead if the reset is minutes away.
- **Write down what dies with the process.** Helper agents, background builds, watchers and polling loops are children of the agent and end with it. Record each helper's task and last step, and each command with its output file. Long jobs belong to a service, not to the agent.
- **Read the input box.** Unsent text is lost. Gray suggested text is not a draft.
- **Look for other copies.** Ask every machine and window where this session runs. No answer means ask again, never "nowhere".

## The move

1. Interrupt the running turn. A busy agent only queues a typed `/exit` and never leaves.
2. Signal the process, and wait until it is gone. Compare pid and start time every time, since a pid can be reused between the check and the signal.
3. Check once more that nothing runs the session.
4. Start it under the new account, with the same folder, model, effort and permission mode.
5. Read the screen. Type only into an empty input box.

## After the move

- **Trust prompts:** the new account hasn't trusted the folder, so the agent waits on a question. Carry trust over only where the old account already had it. Otherwise bring the prompt to the person.
- **Typed notes:** text sent right after a resume can answer a permission prompt, join a half-written draft or run as a command in a bare shell.
- **New ids:** if the agent offers to copy the session, the copy has a new id. Locks, message queues, labels and lineage keyed by the old id must follow it.
- **Hidden terminals:** the agent can come back in a new terminal while the window still shows the old one. Report both ids together.
- **Ownership:** a job queued by the old process can start hours later. Keep the record of who started it, and look up who owns it now.
- **Hand over the list:** give the resumed session the helpers and commands from the first step, or it won't know they're gone.

## Gotchas

- **Don't edit a transcript to get past an ownership check.** If the agent refuses a session from another account, put it back on its own account and say when that one resets.
- **Duplicate resumes come from helpfulness.** A window that finds its terminal gone, an app update and a person can each resume the same session. One lock per session id, taken before starting, stops all three.
- **A young process can be misread.** Seen while it is still its launcher, it's remembered as the launcher. Read its command line again.
- **A question only the person may answer must stay visible** until it's answered. A toast that fades takes the recovery command with it.
- **Don't claim "nothing lost".** Check the last message of the resumed session against the old one.
