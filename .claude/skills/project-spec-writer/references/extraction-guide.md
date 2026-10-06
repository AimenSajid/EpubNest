# Extraction Guide

Read this when running Extraction mode. It explains what to capture, how to decide how confident a convention is, and how to turn the script output into a useful conventions file.

## Contents
1. The goal
2. Confidence tags
3. Dimensions to capture
4. Reading the script output
5. Choosing and trimming exemplars
6. What to leave out
7. Minitest projects

## 1. The goal

The conventions file should let someone (or a future Claude session) write a spec that a reviewer on this team would accept without style comments. Focus on what is **distinctive** about this suite. If the project does something every RSpec project does, a single line is enough; spend the words on the places where this team made a choice.

## 2. Confidence tags

Every rule gets exactly one tag, plus a short piece of evidence.

| Tag | Meaning | Typical evidence |
|---|---|---|
| `enforced` | A linter or config makes it mandatory | `.rubocop.yml` cop, `.rspec` flag, `rails_helper` setting |
| `dominant` | The team clearly prefers it: roughly 75% or more of occurrences, and recent files agree | "`build_stubbed` 412 vs `create` 38" |
| `mixed` | No clear winner overall | Record both styles and which one recent files favour |
| `assumed` | No evidence in the suite; a default was chosen | "No shared examples exist; rubocop-rspec default" |
| `stated` | A person on the team said so directly | Added later, when the user corrects a rule |

Recent files matter more than old ones. If the whole suite is 60/40 but files changed in the last year are 90/10, the convention is effectively `dominant` for new code; note that it is shifting ("dominant in recent specs; older specs use X").

Very small samples need caution. A pattern seen 4 times is not a convention; either leave it out or tag it `assumed`.

## 3. Dimensions to capture

Work through each of these. Skip any that don't apply to the project.

**Setup and layout**
- Which helper file specs require (`rails_helper` vs `spec_helper`), and whether `.rspec` auto-requires it.
- Which spec types exist (`files_by_type`) and which are effectively retired. For example, many apps stopped writing controller specs in favour of request specs; if `controllers` has few recent files and `requests` has many, new endpoint tests go in `spec/requests`.
- Whether `type:` metadata is written explicitly or inferred from the directory.
- File naming and how the directory tree mirrors `app/`.

**Structure and wording**
- `RSpec.describe` vs bare `describe` at the top level.
- `describe '#method'` / `describe '.method'` usage.
- How `context` blocks start: "when", "with", "without", or something else.
- How `it` descriptions read: present tense ("returns the total"), "should" style, or one-liners with `it { is_expected.to ... }`.
- Typical nesting depth (from `nesting_depth`); a team with median depth 2 will dislike five levels of contexts.
- Expectations per example (`expects_per_example`) and whether `aggregate_failures` is used.

**Setup style**
- `let` vs `let!` vs `before`. Note where `let!` appears; often it's only used for records that must exist before a query runs.
- Named `subject(:thing)` vs anonymous `subject`.
- Use of shared examples and shared contexts, and their names (list the shared examples that exist so they get reused instead of reinvented).

**Test data**
- FactoryBot vs fixtures.
- `create` vs `build` vs `build_stubbed`, and whether that differs by spec type (model specs hitting the database are normal; service specs often stub).
- `FactoryBot.` prefix or bare methods (the syntax methods mixin).
- Trait usage and naming; whether Faker is used in factories.

**Mocking and external calls**
- Verified doubles (`instance_double`, `class_double`) vs plain `double`.
- `allow ... to receive` + `have_received` (spy style) vs `expect ... to receive` set up before the call.
- Whether `allow_any_instance_of` appears (many teams ban it).
- How HTTP is stubbed: WebMock `stub_request`, VCR cassettes, or wrapper classes that get doubled.
- How time is controlled: `travel_to`, `freeze_time`, or Timecop.

**Matchers and helpers**
- shoulda-matchers for validations and associations.
- Status checks: `have_http_status(:ok)` vs `have_http_status(200)`.
- Custom helpers in `spec/support` (e.g. a `json_response` helper for request specs, sign-in helpers). These are high value: list each one with a one-line description of what it does.

**Enforced rules**
- Copy the meaningful `RSpec/` cop settings from `.rubocop.yml` (`lint.rspec_cop_lines`), e.g. `RSpec/NestedGroups: Max: 3`, `RSpec/MultipleExpectations`, `RSpec/ExampleLength`. These go first in the conventions file.

## 4. Reading the script output

The key fields:

- `files_by_type`: spec types with total and recent file counts.
- `counts_all` / `counts_recent`: raw pattern counts.
- `ratios_all` / `ratios_recent`: precomputed shares. A ratio is "share of the first thing among the two compared"; for example `let_bang_share_of_let: 0.12` means 12% of `let`-style definitions use `let!`. A `null` ratio means neither pattern appeared.
- `factories`, `support_files`, `lint`, `gems`: environment facts.
- `exemplar_candidates`: up to five mid-sized, recently changed files per spec type.

The counts come from regex matching, so they can be off in a few ways: multi-line expressions, heredocs, or commented-out code. When a number looks surprising, open two or three files to check before writing a rule based on it.

## 5. Choosing and trimming exemplars

Include one short snippet per spec type the project actively uses, up to about six in total.

- Take them from real files listed in `exemplar_candidates`, preferring recent ones.
- Trim each to roughly 10–25 lines that show the style: the top-level describe, setup, one or two contexts, and a couple of examples.
- Replace business-sensitive literals (real emails, keys, customer names) with neutral values.
- Put the source path above each snippet so it can be reopened for more context.

## 6. What to leave out

- Generic RSpec advice that doesn't reflect a choice this team made.
- Rules with no evidence behind them (unless tagged `assumed`).
- Long copies of existing files; snippets only.
- Any secrets, credentials, or tokens found in specs or support files.

## 7. Minitest projects

If `framework` is `minitest`, the same workflow applies with different dimensions:

- `ActiveSupport::TestCase` / `ActionDispatch::IntegrationTest` subclasses, and whether `test "..." do` or `def test_...` style is used.
- Fixtures (the Rails default) vs FactoryBot.
- `setup` blocks vs inline setup; `assert_*` vs `must_*` spec-style expectations.
- Mocha vs `Minitest::Mock` for doubles.

Most RSpec patterns in the script won't match Minitest files, so lean more on reading exemplars. Note in the conventions file that statistics were limited.
