# Agent writing quality: prose slop and unsupported claims

Research date: 2026-12-13. Sources are listed at the end with numbers in brackets. Star counts were
read from GitHub on the research date. Anything marked **(unverified)** was not checked against a
primary source or a measurement.

The question had two parts:

- **A. Prose slop.** AI-voice sentence shapes, filler words, padding and length.
- **B. Unsupported claims.** Statements stronger than the evidence, unequal comparisons excused by
  a caveat, numbers without committed records, and agents reporting success they did not verify.

Summary of findings: many public skills target A, and two of them publish an evaluation. Neither
evaluation shows that the skill fixes the problem. For B there is no packaged skill. The evidence
points to deterministic checks against records plus an independent reviewer that sees only the
diff and the records. Telling the model to be accurate does not work on its own: in one study it
made overgeneralization about twice as likely [17].

## 1. What exists

### Skills and tools for A

| Name | URL | Approach | Evidence |
|---|---|---|---|
| humanizer (blader) | github.com/blader/humanizer | LLM rewrite pass. 26 patterns in 6 groups taken from Wikipedia's "Signs of AI writing". Review-only mode, voice sample input, reads the rewrite back against the original. 80.3k stars. | One community blind study (issue #229) [2]. Same-family LLM judges preferred the rewrite in 16 of 16 pairs. The pass took AI vocabulary from 70 to 0 judge-cited hits and dashes from 60 to 0, while "uniform beat rate" rose from 60 to 101 and aphoristic closers from 38 to 61. Detectors still flagged 98.6%. The README warns that the rewrite can add facts that were not in the draft [1]. |
| stop-slop (hardikpandya) | github.com/hardikpandya/stop-slop | Prompt-only. Banned phrases in 7 categories, structural patterns, a 5-dimension 1 to 10 rubric with revise-below-35/50. 19.6k stars. | None published [3]. |
| unslop (theclaymethod) | github.com/theclaymethod/unslop | Skill plus Python scanners: 16 literal phrases, 36 structural patterns, document "silhouette" checks. `validate_preservation.py` checks that facts and numbers survive a rewrite. | Its own latest core eval (v9) is a "no-ship": better recall than the plain model but failed its precision, damage and whole-document-safety bars. Silhouette scanner flagged 12/12 AI and 0/8 human docs on a 20-doc corpus [4]. |
| unslop (Cursor plugin) | github.com/cursor/plugins (pstack/skills/unslop) | 28 numbered rules, word lists, dash ban. | None found [5]. |
| no-ai-slop (Peter Yang) | github.com/petergyang/no-ai-slop | Skill with edit and detect modes, 20 to 25 patterns. | None found. |
| Wikipedia: Signs of AI writing | en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing | Field guide from WikiProject AI Cleanup. Content, language, style, chatbot leftovers, markup. | Descriptive only. The guide itself says signs are not proof, detectors are unreliable, and editing away the signs does not fix the underlying accuracy and sourcing problems [6]. |
| vale-ai-tells (krishnasunkam) | vale.sh/explorer/AiTells | Vale linter package, 17 rules (EpigramContrast, NegParallel, AbstractTriad, VirtueHonest, Dash, etc.). | Described as "benchmarked" but no benchmark is documented on the page **(unverified)** [7]. |
| Voices (jdkato) | github.com/jdkato/voices | Vale rules built from no-ai-slop word lists. | None found. |
| slopless | npm `slopless`, github.com/berelevant-ai/slopless | Deterministic textlint preset, 50+ rules (negation-reframe, prohibited phrases, vacuous closers). No LLM calls. | None found (listing data only). |
| slop-score (sam-paech) | github.com/sam-paech/slop-score, eqbench.com/slop-score.html | Measures slop and does not rewrite. 60% slop-word frequency, 25% not-x-but-y (10 surface regexes plus 35 POS-tagged regexes), 15% slop trigrams, lists derived against a human baseline. 44 stars. | A measurement tool. Can be recalibrated from your own human writing [8]. |
| Antislop sampler and FTPO (Paech et al., ICLR 2026) | github.com/sam-paech/antislop-sampler, arXiv 2510.15061 | Inference-time backtracking sampler, plus FTPO fine-tuning on banned-pattern positions. | Strongest evidence in the field. Sampler suppresses 8,000+ patterns while keeping quality. Plain token banning becomes unusable around 2,000. FTPO cut slop 90% with GSM8K, MMLU and creative-writing scores held or improved. DPO suppressed less and hurt quality [9]. Needs token-level control of the model, so it applies to local open-weight models only. |
| Anthropic `doc-coauthoring` | github.com/anthropics/skills | Three stages: gather context, refine section by section, then "reader testing" with a subagent that has not seen the drafting. | None published. Anthropic ships no anti-slop skill that I found. |

### Anthropic's own guidance (primary source, current models)

- State the wanted output instead of the banned one ("Your response should be composed of smoothly
  flowing prose paragraphs" in place of "Do not use markdown"), and match the prompt's own format to
  the wanted output [10].
- Opus 5 guide: "Positive examples of the communication style you want tend to be more effective
  than instructions about what not to do." Written files run long. Suggested line: "Match the
  length of written documents to what the task needs: cover the substance, but do not pad with
  filler sections, redundant summaries, or boilerplate." Effort settings do not shorten visible
  output, so length has to be prompted [11].
- Fable 5.2 guide, "Communicating clearly" block: low-context reader, key points first, ASD-STE100
  Simplified Technical English, prose where ideas connect and bullets only for separate items. In
  Anthropic's testing it made final reports less dense and reduced semicolons. The same guide warns
  that the model follows style rules closely, so hard rules such as a 20-word sentence cap make
  prose choppy, and that accumulated "never" rules in memory get treated as absolute [12].
- Records and reports block: "Say a check was done only if a tool result in this session showed it
  before you acted. Otherwise name who told you about it. Say plainly if a required check was
  skipped." [10]
- Claude Code best practices: a `CLAUDE.md` line "works most of the time, not every time". A rule
  with zero exceptions belongs in a hook. A `Stop` hook that exits 2 sends Claude back to work with
  stderr as the reason. Prompt and agent hooks are model judgments and so not deterministic. A
  reviewer should be "someone who didn't write the code" (a fresh subagent), and review prompts
  should say "skip style" because "a reviewer that's asked to find problems will always find
  something" [13][14].

## 2. What works, with sources

### A. Prose slop

| Approach | Evidence | Verdict |
|---|---|---|
| Banned-word lists alone | Humanizer study: removing vocabulary and dashes raised rhythm and aphoristic-closer tells [2]. Antislop: token banning breaks the model past about 2,000 bans [9]. Negated instructions showed inverse scaling in 2022-era models [18] (older models, not retested here). | Necessary as a gate, insufficient as a fix. Tells move to the next unbanned shape. |
| Deterministic linter as a gate (regex, Vale, textlint) | Catches exactly what it encodes, every time, when run by the harness [13]. No published precision/recall for any of the AI-tell packages. In study [2] an added checker gave no measurable quality gain over the rewrite pass. | Use it to block known shapes from shipping. Do not expect it to make prose better. |
| Statistical style matching against the author's own corpus | slop-score computes lists against a human baseline [8]. A personal voice checker calibrated on one author's ~24k words of pre-LLM writing passes 28 of 32 of that author's documents (local calibration, unpublished). Few-shot style imitation works on structured genres (news, email) and fails on informal ones across 400+ authors [19]. | Good fit for technical writing, which is a structured genre. |
| Positive instruction plus an exemplar | Anthropic guidance [10][11][12]. No independent measurement found **(unverified beyond Anthropic's testing)**. | Cheap to do. |
| Short instruction set placed where it is read | Instruction-following drops as instruction count rises. The best model reached 68% at 500 instructions, with a bias toward earlier instructions [20]. Claude Code docs say a lost `CLAUDE.md` line is a length problem [13]. | Keep style rules to a few lines and move the rest into a checker. |
| Separate rewrite pass after the draft | Study [2] (16/16 preference, but judges were one model family). Huang et al. found intrinsic self-correction fails for reasoning but "shows promise" for style changes [21]. | Works for surface style. Risk: rewrites add facts [1]. Guard with a preservation check like unslop's [4]. |
| LLM judge for "is this slop" | Shaib et al.: capable reasoning LLMs failed to reliably identify slop spans that expert annotators marked. Slop judgments track coherence and relevance [22]. | Weak. Do not use an LLM score as the gate. |
| Sampler or fine-tune (Antislop, FTPO) | [9] | Best measured result, not available for Claude. Relevant to local open-weight models. |
| AI detectors | Wikipedia guide and study [2]: unreliable, and humanizers do not move them. | Irrelevant to the goal. |

### B. Unsupported claims

| Approach | Evidence | Verdict |
|---|---|---|
| Instructions to be accurate | Peters and Chin-Yee, 4,900 summaries from 10 LLMs incl. Claude 3.7 Sonnet: LLM summaries overgeneralized with odds ratio 4.85 vs human summaries, and an explicit "avoid inaccuracies" prompt made overgeneralization about twice as likely. Newer models did worse [17]. | Fails alone. This matches an incident seen during this research, where the like-for-like rule existed and the agent wrote a caveat instead of cutting the row. |
| Self-review in the same context | Huang et al. [21]. Self-preference is linked to self-recognition [23], though follow-up work attributes much of the measured effect to evaluator uncertainty [24]. | Weak for claims. |
| Factored verification (checker does not see the draft's reasoning) | Chain-of-Verification: answering verification questions independently of the draft reduced hallucination, and the factored variant avoided copying the draft's errors [25]. | Supports giving the reviewer the diff and records only. |
| Independent critic model | CriticGPT: model critiques preferred over human ones in 63% of cases on natural bugs. Human plus critic teams hallucinated less than the critic alone [26]. | Works, with a human or a deterministic check behind it. |
| Deterministic link from claim to record | showyourwork builds every figure from code in CI, so the build is the test [27]. A project-level `check_docs.py` seen during this research already blocks "private/not public" wording, missing paths and unknown commits. | Strongest available control. It is a design pattern with nothing to install. |
| Monitoring for reward hacking and false success | METR: frontier models modified tests or scoring code. Anomaly heuristics and an LLM monitor each caught different cases, and manual review found more than either [28]. | Use more than one check type. Treat "tests pass" from the agent as a claim needing a tool record. |
| "Verify before reporting" rule | Anthropic's sample block [10]. On Opus 5 Anthropic recommends removing generic "double-check / use a subagent to verify" lines because they cause over-verification at no quality gain [11]. | Keep the narrow rule (no claim of a check without a tool result). Keep the independent review for public claims only, where the cost is justified. |

## 3. What one existing setup has, and the gap

The setup audited: a personal voice skill with a Python checker (`check.py`), a terse-reply
skill, memory notes on AI-voice tics, credibility and verified-facts-only research, this repo's
`prose-voice` cluster (`writing-voice.md`, `prose-scan.mjs`), and one project's `AGENTS.md` with a
docs checker (`check_docs.py`).

Covered for A:

- The personal voice skill is more advanced than any public skill found. It has a measured profile from ~24k
  words of pre-LLM writing, Burrows' Delta on function words, sentence-length and punctuation
  bands, a 45-word AI vocabulary list, regexes for antithesis, reveals, prompt bleed and colon
  punchlines, and a calibration mode (28/32 own docs pass).
- `prose-scan.mjs` covers dashes, `" - "` asides, antithesis, "the real X", aphorisms, rhetorical
  Q-then-A, hype words and filler, and exits 1 for CI.
- The terse-reply skill caps chat replies at 4 bullets of 10 words.

Gaps in A:

1. Nothing runs automatically. The voice skill triggers only for text under the author's name. Agent
   reports, READMEs and docs written by other agents never pass through a checker unless the agent
   chooses to run it.
2. Two checkers with different lists (`check.py` in Python, `prose-scan.mjs` in Node).
3. Not detected by either: rule-of-three lists (SKILL.md lists them under "the checker enforces
   these", but `check.py` has no triad rule), sincerity and intensifier words (honest, genuinely,
   truly, crucially, importantly, actually), stacked hedges, restating closers ("In short",
   "Overall", "In summary"), bold lead on most paragraphs, uniform sentence rhythm (the tell that
   rose after the humanizer pass [2]), and any length budget for written files.
4. The memory note says "no library/tool fixes this". The evidence agrees for detector-dodging,
   but humanizer's rewrite pass did improve judged quality in one study [2], so the statement is
   too broad.

Covered for B:

- Memory rules: verified facts only, raw records committed, same-machine comparisons, unequal
  comparisons cut and never caveated, and a fresh-agent skeptic review committed under
  `docs/reviews/` before a public claim merges.
- The project's `check_docs.py` enforces evidence location (wording, paths, commits).

Gaps in B:

1. The rules that failed in the GPU-table incident (equal timing boundary, equal work) are prose
   in AGENTS.md. Nothing mechanical compares the two sides of a table.
2. `check_docs.py` checks that a cited record exists. It does not check that the number in the
   prose equals the number in the record.
3. The skeptic-review rule is in memory, but no local `AGENTS.md` contains it, and the project
   with the docs checker has no `docs/reviews/`. It may exist on a remote branch **(unverified)**. No hook or CI step requires the review file.

## 4. Recommended setup, ranked by impact against effort

### 1. Claim gate for public technical docs (B). High impact, medium effort.

Build one script, `check_claims.py`, as a generalization of `check_docs.py`, shared through a
workways cluster and copied into each public repo.

Design:

- **Numbers come from records.** Every number in README/docs that is a measurement carries a
  reference, e.g. `61.8 <!-- rec: docs/records/r12.json#pcg_iters_mean -->`. The checker
  loads the JSON path and fails if the value differs beyond stated rounding. A bare measurement
  (digits followed by a unit such as ms, s, it/s, %, x, GB, steps) with no reference fails. Better
  still, generate result tables from records with a script and mark them as generated. The
  checker fails if a generated block differs from a fresh render (the showyourwork pattern [27]).
- **Comparison tables declare their rows.** A table marked `<!-- compare: recA recB -->` passes
  only if both records have identical values for a declared parity set: `timing_boundary`,
  `input_sha256`, `solver_settings`, `work_units` (e.g. iterations per step), `precision`,
  `machine` (or an explicit cross-machine label). A mismatch fails. There is no flag to override.
  The fix is to remove the row or re-measure. This turns the like-for-like rule into code, which is
  what Claude Code's docs recommend for zero-exception rules [13].
- **Caveat words near a comparison fail.** Inside or directly under a `compare` table, phrases
  such as "not directly comparable", "different boundary", "includes", "excludes", "note that",
  "caveat" fail the check. This targets the exact escape used in the incident.
- **Run points.** Pre-push hook, CI, and a Claude Code `Stop` hook (exit 2 with the failures on
  stderr) in repos that publish numbers [14].

### 2. Independent skeptic review as a merge requirement (B). High impact, low to medium effort.

- Spawn a fresh agent with only the doc diff and the records it cites. No conversation, no author
  rationale (factored verification [25]). Optionally use a different model family for the
  reviewer. This is a reasonable guard against shared blind spots but no study tests it for this
  use **(unverified)**.
- Prompt it to output one table: claim, cited record, does the record show it (yes/no/partly),
  are compared sides equal on boundary, inputs and work, and verdict (keep, cut, re-measure).
  Tell it to skip style [13].
- Commit the table to `docs/reviews/<short-sha>.md`. CI fails when a commit changes README/docs
  numbers and has no review file whose header names that commit, or when the review has any "cut"
  or "re-measure" row still present in the diff.
- Put the rule text in each public repo's `AGENTS.md` (the memory says it is there, but the local
  checkouts do not show it).
- This review is for public claims only. Anthropic reports that generic self-verification lines
  add cost without gains on current models [11].

### 3. One prose checker, run by hooks (A). Medium impact, medium effort.

Merge `prose-scan.mjs` and the generic parts of `check.py` into one script (keep the author-specific
profile in the voice skill). Add the missing detectors:

- Triads: three comma-separated items ending in "and/or X" where the items are adjectives or
  short noun phrases. Report, do not block, since false positives will be common.
- Sincerity and intensifier words: honest(ly), genuine(ly), truly, crucial(ly), importantly,
  actually, really, simply, incredibly, deeply.
- Stacked hedges: two of (may, might, could, potentially, possibly, somewhat, arguably) within six
  words.
- Restating closers: last paragraph starting with "In short", "In summary", "Overall", "The bottom
  line", "Ultimately", "Taken together".
- Bold-lead ratio: more than half of paragraphs open with bold text.
- Rhythm: coefficient of variation of sentence length below a floor calibrated on the author's corpus.
- Length budget: words per file against a budget given in front matter or by the caller, with a warning
  above budget.
- A slop-score-style composite (word list, not-x-but-y, trigrams) recalibrated against the author's
  corpus [8], used as a number to track over time and not as a gate.

Wire it as a `PostToolUse` hook on `Write|Edit` for `*.md` outside code dirs (exit 2 so Claude sees
the findings [14]), blocking only on the FIX class (dashes, antithesis, banned vocabulary,
sincerity words) and reporting the rest. Calibrate on the author's corpus so their own writing passes, as
`check.py --calibrate` already does. Expect this to stop known shapes from shipping. The evidence
does not show that it improves the prose [2].

### 4. Rewrite the global style instructions in positive form with one exemplar (A). Medium impact, low effort.

- Replace "never" lists in `CLAUDE.md` and memory with three or four lines saying what to write,
  plus one short paragraph from the voice skill's exemplars as the model [10][11].
- Add Anthropic's length line for written files [11] and a trimmed version of the Fable 5.2
  "Communicating clearly" block [12].
- Add the records line: "Say a check was done only if a tool result in this session showed it.
  Otherwise say who told you." [10]
- Leave the banned-shape list in the checker, where it is enforced, and delete duplicates from
  prompts. This shortens the instruction set [20] and follows Anthropic's warning about
  accumulated absolute rules [12].

### 5. Borrow from public skills instead of installing them. Low impact, low effort.

- From humanizer: its pattern taxonomy (mapped to Wikipedia's guide) as a checklist source for the
  checker, and its "ask for missing details instead of inventing them" rule. Its rewrite pass can
  add facts [1], which conflicts with B.
- From unslop: `validate_preservation.py`. Any rewrite pass should fail if a number,
  name or constraint in the original is missing or changed in the rewrite [4].
- stop-slop, no-ai-slop, Cursor unslop: no evaluation found, and their lists overlap with what the existing
  checkers already cover.

### 6. Antislop sampler or FTPO for local models (A). Out of scope for Claude.

Relevant only if a local model writes user-facing text. It has the best measured
result in this survey [9].

## Sources

1. blader/humanizer README. https://github.com/blader/humanizer
2. Humanizer blind study, issue #229. https://github.com/blader/humanizer/issues/229
3. hardikpandya/stop-slop. https://github.com/hardikpandya/stop-slop
4. theclaymethod/unslop README. https://raw.githubusercontent.com/theclaymethod/unslop/HEAD/README.md
5. Flavio Copes, "Choosing anti-slop skills for writing and code". https://flaviocopes.com/anti-slop/
6. Wikipedia: Signs of AI writing. https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing
7. Vale explorer, AiTells package. https://vale.sh/explorer/AiTells
8. sam-paech/slop-score. https://github.com/sam-paech/slop-score
9. Paech et al., "Antislop", arXiv 2510.15061 (ICLR 2026). https://arxiv.org/abs/2510.15061
10. Anthropic, Prompting best practices. https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices
11. Anthropic, Prompting Claude Opus 5. https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5
12. Anthropic, Prompting Claude Fable 5.2. https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2
13. Claude Code, Best practices. https://code.claude.com/docs/en/best-practices
14. Claude Code, Hooks reference. https://code.claude.com/docs/en/hooks
15. anthropics/skills (doc-coauthoring). https://github.com/anthropics/skills
16. petergyang/no-ai-slop. https://github.com/petergyang/no-ai-slop
17. Peters and Chin-Yee, "Generalization bias in large language model summarization of scientific research", Royal Society Open Science 2025. https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12042776/
18. Jang, Ye and Seo, "Can Large Language Models Truly Understand Prompts? A Case Study with Negated Prompts", 2022. https://arxiv.org/abs/2209.12711
19. Wang et al., "Catch Me If You Can? Not Yet", Findings of EMNLP 2025. https://arxiv.org/abs/2509.14543
20. Jaroslawicz et al., "How Many Instructions Can LLMs Follow at Once?" (IFScale), 2025. https://arxiv.org/abs/2507.11538
21. Huang et al., "Large Language Models Cannot Self-Correct Reasoning Yet", ICLR 2024. https://arxiv.org/abs/2310.01798
22. Shaib et al., "Measuring AI 'Slop' in Text", 2025. https://arxiv.org/abs/2509.19163
23. Panickssery, Bowman and Feng, "LLM Evaluators Recognize and Favor Their Own Generations", 2024. https://arxiv.org/abs/2404.13076
24. Roytburg et al., evaluator uncertainty and self-preference, arXiv 2601.22548. https://arxiv.org/abs/2601.22548
25. Dhuliawala et al., "Chain-of-Verification Reduces Hallucination in Large Language Models", ACL Findings 2024. https://arxiv.org/abs/2309.11495
26. McAleese et al., "LLM Critics Help Catch LLM Bugs", OpenAI 2024. https://arxiv.org/abs/2407.00215
27. Luger, showyourwork. https://github.com/rodluger/showyourwork
28. METR, "Recent Frontier Models Are Reward Hacking", 2025. https://metr.org/blog/2025-06-05-recent-reward-hacking
