#!/usr/bin/env python3
"""Where do coding agents spend their time? Reads Claude Code transcripts (JSONL).

  agent-time.py [--active MIN] [--since MIN] [--rules FILE] PATH...

PATH is a transcript or a folder of them (a session's subagents/ folder, for example).
Prints hours per kind of tool call, what the long waits were for, and, with --active,
the last step of every agent that wrote something in the last MIN minutes.

Tool time is start to result, as the agent saw it. A command moved to the background counts
only until it was moved, and tools that ran in parallel are added up, so the total can be
more than the clock time. --rules replaces the kinds: a JSON list of [name, regex], first match wins.
"""
import argparse, collections, datetime as dt, json, os, re, sys, time

RULES = [
    ['remote build or test', r'remote-build|ssh [^|]*\b(cargo|swift|xcodebuild|gradlew|npm|pytest|go) '],
    ['queue or lock', r'\b(flock|lockf)\b|job (list|run|wait)'],
    ['local build or test', r'\b(cargo|swift|go) (test|build|check|clippy)|xcodebuild|gradlew|pytest|npm (test|run)'],
    ['CI or landing', r'\bgh (run|pr)\b|merge-when-green|\bgit push\b'],
    ['polling', r'\b(until|while)\b.*\bsleep\b|^\s*sleep '],
]


def when(s):
    return dt.datetime.fromisoformat(s.replace('Z', '+00:00'))


def transcripts(paths):
    for p in paths:
        if os.path.isfile(p):
            yield p
        for root, _, files in os.walk(p):
            for f in files:
                if f.endswith('.jsonl'):
                    yield os.path.join(root, f)


def events(path):
    with open(path, errors='replace') as fh:
        for line in fh:
            try:
                d = json.loads(line)
            except ValueError:
                continue  # a line still being written
            content = (d.get('message') or {}).get('content') if isinstance(d, dict) else None
            if d.get('timestamp') and isinstance(content, list):
                yield when(d['timestamp']), d.get('type'), [b for b in content if isinstance(b, dict)]


def kind(name, inp, rules):
    if name not in ('Bash', 'Monitor'):
        return 'other tools'
    cmd = str(inp.get('command', ''))
    return next((n for n, rx in rules if rx.search(cmd)), 'other shell')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('paths', nargs='+')
    ap.add_argument('--since', type=float, metavar='MIN', help='count only calls from the last MIN minutes')
    ap.add_argument('--active', type=float, metavar='MIN', help='show the last step of agents active in the last MIN minutes')
    ap.add_argument('--rules', help='JSON list of [name, regex]')
    a = ap.parse_args()
    rules = [(n, re.compile(rx, re.S)) for n, rx in (json.load(open(a.rules)) if a.rules else RULES)]
    cutoff = dt.datetime.now(dt.timezone.utc) - dt.timedelta(minutes=a.since) if a.since else None
    total, calls, agents, last = collections.Counter(), collections.Counter(), 0, []
    for path in transcripts(a.paths):
        open_calls, step, said, seen = {}, '', '', False
        for t, who, blocks in events(path):
            for b in blocks:
                if b.get('type') == 'text' and who == 'assistant' and b.get('text', '').strip():
                    said = ' '.join(b['text'].split())
                elif b.get('type') == 'tool_use':
                    inp = b.get('input') or {}
                    open_calls[b.get('id')] = (t, b.get('name', ''), inp)
                    step = '%s: %s' % (b.get('name'), inp.get('description') or '')
                elif b.get('type') == 'tool_result' and b.get('tool_use_id') in open_calls:
                    start, name, inp = open_calls.pop(b['tool_use_id'])
                    if cutoff and start < cutoff:
                        continue
                    seen = True
                    k = kind(name, inp, rules)
                    total[k] += (t - start).total_seconds()
                    calls[k] += 1
        agents += seen
        idle = time.time() - os.path.getmtime(path)
        if a.active and idle < a.active * 60:
            last.append((idle, os.path.basename(path)[:-6][:24], step[:90], said[-160:]))
    whole = sum(total.values())
    if not whole:
        sys.exit('no finished tool calls found')
    print('%d agents, %.1f hours in tools' % (agents, whole / 3600))
    for k, s in total.most_common():
        print('  %-22s %6.1f h %4.0f%%  %5d calls' % (k, s / 3600, 100 * s / whole, calls[k]))
    for idle, name, step, said in sorted(last):
        print('\n%s, %d s ago\n  %s\n  %s' % (name, idle, step, said))


if __name__ == '__main__':
    main()
