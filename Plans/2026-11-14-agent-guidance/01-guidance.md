# Put local rules where a contributor can find them

Status: complete

Dependencies: none

Scope: [US-01, US-02, R-01, R-02 and exclusions X-01–X-04](README.md#outcome-and-requirements)

## Summary

The root instructions filled the loading budget before agents could reach rules for the module they were editing.

1. **Make room for local rules.** The root points contributors to the guidance their task needs.
2. **Keep each exception traceable.** Reviewers can follow the relocation map back to the original rule.

## Why the first pass preserved the wording

The root instructions exceeded the project loading limit before an agent reached a single module. Cutting the last few paragraphs would have lost some of the most specific rules. The first pass therefore moved whole sections and individual requirements intact. That gave reviewers a way to check for lost exceptions before anyone shortened the wording.

## How a reader finds a rule

The [root contract](../../AGENTS.md) keeps universal decisions and tells readers which references each task needs. For example, a change to the target graph leads to [targets and distribution](../../.agents/references/targets.md). Rules that matter within one subsystem live near its source. Parent instructions also direct callers and tests there when their own directory chain would miss the rule.

The two oversized skill entry points kept their names and invocation policies. A contributor writing a PR can follow the [GitHub workflow](../../.agents/skills/github-workflow/SKILL.md) to the writing guide without reading the steps for resolving CI failures. Likewise, [building UI](../../.agents/skills/building-ui/SKILL.md) routes layout and accessibility work separately.

## How we checked preservation

In `2df3ec197`, the extraction compared 128 moved blocks with their destinations after adjusting relative links. The [map](relocations.md) preserves their original hashes. Integration of `2e27fc5ba` added one further move. The [Developer instructions](../../Where/WhereUI/Sources/Developer/AGENTS.md) retained the Device Layout Lab rule about keeping the same demo and navigation when switching profiles.

The first audit covered 103 guidance documents, including 57 instruction files. Links passed. The root used 6,783 bytes, the largest chain 27,801, and the largest owned skill entry 10,188. All fit the agreed limits. `mise exec -- ./sync-agents`, the Ruby sync suite (2 tests, 13 assertions), and `git diff --check` passed. Review checked the task routes and generated copies. These Markdown moves needed no app or formatter run.

## What survived review

[PR #499](https://github.com/kyleve/Stuff/pull/499) merged the split and the [repeatable checks](03-validation.md). The initial human prompting guide became a short [maintenance index](../../.agents/README.md) in final review. [06](06-native-claude.md) retired the generated copies. No migration remains in this plan. Use the map to investigate an old move and the current contracts for edits.
