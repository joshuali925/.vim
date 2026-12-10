---
name: minimize
description: Rewrite a file, path, or diff to maximum information density in this repo's style. Reuses shared code, inlines single-use helpers and locals, flattens nesting with guard clauses, and drops redundant comments, flags and error handling. Use when the user asks to minimize, compact, condense, or tighten code, or to make it denser or shorter without changing behavior.
---

Minimize the given file, path, or diff. Maximize the information density to match this repo's style.

For a file or path, you own the code. Restructure it freely, beyond line-level edits, to avoid hacks, workarounds, improve performance and maintainability. For a diff, change only the lines the diff touches.

- Extract and reuse shared code; delete the duplicates.
- Inline single-use helpers and single-use locals; flatten call layers.
- Collapse short multi-line statements to one line; don't join plain separate statements (`a; b`).
- Replace nesting with guard-clause early returns.
- Drop comments and error handling the code already conveys.
- Remove hand-toggled flags and collapse their branching to the active path.
- Remove unnecessary variables creation.

For bash scripts:

- Prefer `if [[ condition ]]; then action1; else action2; fi` over `[ ]` or `condition && action1 || action2`.
- Prefer shell builtins over pipe and subshells.

Done when every remaining line earns its place — dense but still readable.
