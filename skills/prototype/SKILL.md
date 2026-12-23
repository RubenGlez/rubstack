---
name: prototype
description: Build throwaway code to answer one design question, then encode what it proved.
disable-model-invocation: true
---

# Prototype

## Step 1: Define the question

Before writing any code, state the design question in one sentence:
> "Can [approach] handle [constraint] at [scale]?"
> "Which of [option A] / [option B] produces [outcome]?"
> "What does the state machine look like when [edge case] happens?"

If the question can't be written in one sentence, the prototype is too broad — narrow it first.

Read the feature's roadmap entry and its acceptance tests, if they exist, to understand the full feature context, then surface the specific uncertainty that needs answering.

Confirm the question with the user before proceeding.

## Step 2: Choose the approach

| Question type | Approach |
|---|---|
| Logic / state machine / business rules | Interactive terminal app — simulate inputs, display full state after each action |
| Visual / UX / layout | Multiple UI variations on one route, toggled via `?variant=a` / `?variant=b` |
| Library / external integration | Minimal single-file script that exercises the specific capability |
| Performance / data volume | Benchmark harness with representative data sizes |

## Step 3: Build it

Rules — these are not optional:
- **Mark as temporary**: name files `_prototype-[slug]` or place in a `_spike/` folder near the target location
- **Never committed**: before creating the first file, make sure `.gitignore` has the lines `**/_prototype-*` and `**/_spike/**`, and never `git add -f` past them
- **Single entry point**: one command to run, matching the project's existing conventions
- **In-memory state**: no persistence unless the prototype specifically tests database behaviour
- **Speed over quality**: no tests, no abstractions, minimal error handling
- **Expose state changes**: display full state after every action so every finding is visible
- **No shared code**: do not extract from or integrate into production code

Do not refactor the prototype. Do not make it "production-ready." It exists only to answer the question.

## Step 4: Run and observe

Run the prototype. Work through the scenarios that exercise the question. Note:
- The answer to the design question
- What surprised you (constraints, edge cases, or behaviour that wasn't obvious from the tests or the roadmap)
- Whether the approach is viable

Share findings with the user before encoding anything.

## Step 5: Encode the finding and clean up

The prototype is deleted; what it proved must outlive it in code, and why in a commit ([git-workflow.md](../_shared/git-workflow.md)). Never keep the prototype as a reference and never write the finding up as a doc.

**Approach is viable:**
1. Encode what it proved as the cheapest durable check: an acceptance test for the behavior it showed is reachable, a test or CI step for a performance number it measured (with the budget), a dependency pinned to the version that worked, a type for the state machine it settled ([acceptance-tests.md](../_shared/acceptance-tests.md)). If `/dev-plan` hasn't run yet, hand the finding to it instead.
2. Commit that check with a `Why:` body that holds the finding: the question, what was tried, what was observed (numbers, not adjectives), and the constraints discovered. That body is where `/why` finds it later.
3. Delete ALL prototype code, including `_spike/` folders and `_prototype-*` files.

**Approach is not viable:**
1. If a check would stop someone trying it again (a lint banning the library, a test that shows the limit), add it. Either way, commit with a `Why:` body recording what was tried and why it failed, so the next person who wonders finds the answer with `/why`. With no check to commit, the finding goes in the body of the next commit for this feature.
2. Propose an alternative approach to the user.
3. Delete ALL prototype code.

After cleanup, confirm:
- The check and the commit that record the finding
- That prototype code has been deleted (list the deleted paths)
- The recommended next step: `/prototype` again with a new question, `/dev-plan` if the plan isn't encoded yet, or `/implement`
