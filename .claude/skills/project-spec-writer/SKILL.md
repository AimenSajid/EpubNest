---
name: project-spec-writer
description: Writes RSpec specs that match the current project's own testing conventions, learning those conventions from the existing test suite on first use and caching them in .claude/spec-conventions.md for every later run. Use this skill whenever the user asks to write, add, extend, fix, or refactor specs or tests in a Ruby or Rails project, including phrases like "test this class", "add coverage for", "write a request spec", "this spec is failing", or "add tests for this PR". Also use it when the user asks to learn, capture, refresh, or update the project's test conventions or testing style. Use it even when the user doesn't mention conventions; matching the house style is the whole point.
---

# Project Spec Writer

Every Rails codebase has its own testing dialect: whether it uses `let` or `before`, `build_stubbed` or `create`, request specs or controller specs, how `context` blocks are worded, and so on. Specs written in generic "good RSpec" style get flagged in review because they don't look like the rest of the suite. This skill learns the local dialect once, saves it, and writes every spec in that dialect.

The saved conventions live in the project at `.claude/spec-conventions.md`. It is plain markdown, so the team can read it, edit it, and commit it.

## Step 0: Choose the mode

Look for `.claude/spec-conventions.md` at the repository root.

- **File missing:** run **Extraction mode**, then **Writing mode** for whatever the user asked.
- **File present, but the user asked to refresh/relearn conventions:** run **Extraction mode**, then summarize what changed compared with the old file.
- **File present, but stale:** if its `generated_at` is more than 90 days old, or the current spec file count differs from its recorded `spec_file_count` by more than 25%, mention this to the user in one line and offer a refresh. Then continue in Writing mode with the existing file unless they say otherwise.
- **File present and current:** go straight to **Writing mode**.

If the user only asked to learn conventions (no spec requested), stop after Extraction mode.

## Extraction mode

Read `references/extraction-guide.md` before starting. It lists what to capture and how to judge confidence.

1. **Measure.** Run the analysis script from the repository root:
   ```bash
   ruby <path-to-this-skill>/scripts/analyze_specs.rb . > /tmp/spec_stats.json
   ```
   It outputs JSON: pattern counts across all specs, the same counts for recently changed specs, files per spec type, factory and support-file info, linter setup, and exemplar candidates. The counts are regex-based, so treat them as strong signals, not exact truths.

2. **Read the configuration.** Read `.rspec`, `spec/rails_helper.rb`, `spec/spec_helper.rb`, the files in `spec/support/`, the test group of the `Gemfile`, and `.rubocop.yml` (especially any `RSpec/` cops). Linter rules are the only conventions that are actually enforced, so they matter most.

3. **Read exemplars.** From `exemplar_candidates` in the JSON, read two or three files per spec type that the project actually uses. Look for things the script cannot count: how `it` descriptions are phrased, how setup is ordered, how much is shared vs repeated, and comments or helpers the team relies on.

4. **Write the conventions file.** Create `.claude/spec-conventions.md` following `references/conventions-template.md` exactly. Tag every rule with its confidence (`enforced`, `dominant`, `mixed`, `assumed`) and the evidence behind it. Include short exemplar snippets, since a 15-line real example teaches the style better than a paragraph of rules.

5. **Report briefly.** Tell the user the five or six most distinctive conventions found (the ones that differ from generic RSpec habits), mention any areas where the suite is mixed, and suggest committing the file so teammates and future sessions share it.

## Writing mode

1. **Load the conventions.** Read `.claude/spec-conventions.md` in full.

2. **Understand the code under test.** Read the class or file to be tested, the things it collaborates with, and any factory it will need.

3. **Find local precedent.** If the class already has a spec, read it; you are extending it, so match it. Otherwise read one or two existing specs of the same type nearby (e.g. another service object spec). Local precedent beats global statistics, because conventions often differ between parts of a large app.

4. **Place the file.** Use the directory, file naming, and `type:` metadata the conventions specify for this kind of spec.

5. **Write the spec.** Follow the conventions file. Cover the behaviour that matters: the main success path, the meaningful edge cases and failure branches, and anything the user specifically asked about. Avoid padding coverage with tests that assert framework behaviour.

6. **Self-review.** Go through the checklist at the end of the conventions file and fix anything that doesn't match.

7. **Run it.** Run `bundle exec rspec <spec_file>`, and if RuboCop is set up, `bundle exec rubocop <spec_file>`. Fix failures and offences. If a failure reveals what looks like a real bug in the code under test rather than a mistake in the spec, stop and tell the user instead of bending the spec to pass. If you can't run commands in this environment, say so clearly so the user knows the spec is unverified.

## When conventions conflict

Use this order of precedence, highest first:

1. Enforced linter rules (`.rubocop.yml`)
2. The existing spec file for this class, if there is one
3. Nearby specs of the same type
4. `dominant` conventions
5. `mixed` conventions, following the recent trend recorded in the file
6. General RSpec good practice

Follow the project even when you'd personally choose differently; consistency is what reviewers want. If a convention causes a real problem (for example, heavy `let!` usage making a spec very slow), mention it once in your reply without changing the style on your own.

## Edge cases

- **The user corrects a convention** ("we actually prefer `build_stubbed` here"): update the relevant rule in `.claude/spec-conventions.md`, tag it `stated`, and follow it from then on. A direct statement from the team outranks statistics.
- **No specs exist yet:** say so, then ask the user what style they want, or offer rubocop-rspec defaults. Record whatever is chosen with the `assumed` or `stated` tag.
- **Minitest instead of RSpec:** the script reports `framework: "minitest"`. Follow the Minitest notes in `references/extraction-guide.md`; the overall workflow is the same.
- **Engines or multiple spec roots:** the script accepts several directories (`ruby analyze_specs.rb engines/billing/spec spec`). If conventions differ meaningfully between roots, give each its own section in the conventions file.
- **Very large suites:** the script handles thousands of files fine; for exemplars, still read only a handful.
