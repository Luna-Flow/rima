# RIMA editing contract

This contract applies to the structured editor in the 0.1 preview. Source mode delegates ordinary text movement and selection to the browser. A host may choose its own behavior for focus, submission and navigation between fields.

## Positions

A logical caret is a stop in a specific editable row. A stop stores a UTF-16 source offset and a row identifier. Stops are visited in source order, including the entrance and exit of each structural argument. Identical offsets in different rows are distinct. A row identifier is valid only for the current layout. Persist the source, and use an offset plus context for external navigation.

The active row has a tinted background. The caret uses its row's font size. Empty arguments keep a visible slot. The caret has zero advance width, so showing it does not move glyphs. A pointer inside a row selects the nearer side of the immediate atom. Gaps stay in the same row. A hit inside a fraction chooses the numerator or denominator before comparing horizontal positions.

For `\frac{x^2}{4}`, the following actions describe four consecutive stops. The vertical bar denotes the insertion point. It is not part of the stored string.

| Place | Context | Insert `3` |
| --- | --- | --- |
| `x\|^2` | numerator | `x3^2` |
| `x^\|2` | superscript, before 2 | `x^{32}` |
| `x^2\|` | superscript, after 2 | `x^{23}` |
| `x^2\|` | numerator, after the script | `x^{2}3` |

An edit to a one-atom argument adds the braces it needs in the same undo step. Unicode square and cube use this rule too. A cursor-only move never rewrites the source. Raw offsets inside a control word snap to the closest visible boundary on return to structured mode. Ties at one offset choose the outer row unless the host supplies a row identifier. Offsets never split a valid surrogate pair. Combining marks are individual scalars.

## Commands

| Action | Result |
| --- | --- |
| Left / Right | Move one logical stop. Collapse an existing selection toward the chosen side. Endpoints clamp. Opposite moves retrace an unselected path. |
| Shift with Left / Right, drag | Extend from the anchor. Crossing structural boundaries selects the enclosing object so a cut cannot leave half a brace pair. |
| Home / End, Ctrl or Cmd + A | Jump to the first or last root stop, or select the field. |
| Up / Down | Enter an adjacent script, root, fraction or limit when applicable. Move to the corresponding sibling row using the nearest available ordinal. In cases, stay in the same column. An unhandled movement can be routed to the host. |
| Tab / Shift + Tab | Select the next or previous argument outside the current range. Tab at the last nested argument can move to the field end. If no stop remains, allow browser focus navigation. |
| Backspace / Delete | Delete a selection or the adjacent complete atom. Cross a nonempty structural edge before deleting its contents. Empty paired delimiters, empty basic roots, empty scripts and an entirely empty fraction can be deleted together. |
| `/` | Turn the selection or preceding operand into a fraction, or create an empty one. |
| `^`, `_` | Create a script. A selected base is grouped. At the end of a populated exponent, common arithmetic operators return to the baseline. |
| Opening delimiters, closing delimiters, Space | Pair parentheses or brackets. Skip a matching closer. Space at the end of a nested slot exits that slot. |
| Ctrl or Cmd + Z, Shift + Z with modifier, Ctrl or Cmd + Y | Undo, redo, redo. Snapshots include both endpoint owners. The editor retains up to 64 entries per direction and budgets 65,536 UTF-16 units, always retaining the latest snapshot. |
| Enter, Escape | Submit to the host, or exit source mode or the field. LunaGraph routes Enter to another expression. |
| Paste, cut, IME | Use native selection and apply a completed replacement once. Keep provisional IME text in the input until composition ends. |

The reusable component exposes `on_change` for source changes. Navigation alone does not trigger it. A custom host applies `Transform` to its latest field, including events queued between two paints. Raw input can be incomplete. Unknown commands stay editable. The layout reader limits structural descent at depth 64 and preserves further characters as literals.

## Incremental updates

1. Find the changed region without splitting a surrogate pair.
2. Try the smallest enclosing paired row in groups, scripts, roots or fractions. A changed closing boundary forces a retry in its parent. Bare arguments, case separators and limit attachments are reparsed by their owner.
3. Restart after a complete one-character separator or at the row start. Resume sharing only at a matching atom boundary in the unchanged suffix at the same depth. The preceding letter class must agree where the word recognizer looks behind.
4. Reuse untouched nodes at unchanged offsets. Rebase absolute positions, including the end of a large operator, if the suffix moved. Equal-length ASCII digit replacement preserves cursor topology unless it can create or break a named function such as `atan2`. Changes at such a boundary rebuild the position index.

A local rescan can avoid most parsing while the whole edit still costs linear time for prefix comparison, array copies, offset rebasing or index construction. Partial parsing never simplifies algebra. For example, replacing `x/x` by `1` would change its domain.

[Core navigation tests](../src/caret_test.mbt), [equivalence checks](../src/incremental_wbtest.mbt), [format tests](../src/export_test.mbt) and [browser tests](../tests/browser.mjs) cover these rules. The browser tests intercept the clipboard boundary to keep the user's clipboard intact.
