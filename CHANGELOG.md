# Changelog

## 0.3.11 — 2026-12-04

- Recheck the actual public 0.3.10 archive with its registry checksum and
  current RC1 SDK; full native/portable tests and independent SQLite regressions
  pass. No further runtime defect was reproduced in this recheck.
- Add a combined regression for composite WITHOUT ROWID keys, mixed storage
  classes, JSON/JSONL, compaction, filtered projections, acknowledgement repair,
  three consumers, retention and subsequent synchronization.
- Add a CI gate to package the source, extract it to a fresh directory, resolve
  declared dependencies and actually build and run the native CLI. Check public
  interface drift after the existing full verification.
- Keep the 0.3.10 runtime behavior, dependency versions and wire formats.

## 0.3.10 — 2026-12-04

- Fix native adapter and CLI compilation on MoonBit 1.0.0-rc1 by upgrading
  moonbit-community/sqlite3 from 0.2.4 to 0.2.5. The old statement parser
  constructed core/lexbuf.StringScanner directly, which RC1 makes read-only;
  the new binding removes that dependency without changing the SQLite API.
- Pin the compatibility baseline to moonc v1.0.0-rc1+3c0520448 and
  moon/moonrun 0.1.20261126 (ccd306a). Keep async 0.22.7 and x 0.5.7;
  preserve the SQLite 3.49.1 engine, REAL encoding and capture/wire formats.
- Remove the CLI manifest's redundant async-root import, which RC1 reports as
  unused under --deny-warn. Keep the actual async fs/io/stdio dependencies and
  strict warning checks.
- Run native adapter/CLI and full regressions in fresh Windows/Linux CI;
  add an official-latest Linux build to expose future compiler changes.

## 0.3.9 — 2026-11-09

- Validate with MoonBit v0.10.20+65efd5b93 and moon/moonrun
  0.1.20261104 (940aa18); pin the CI installation to that compiler build.
- Upgrade sqlite3 to 0.2.4, async to 0.22.7 and x to 0.5.7. The SQLite
  amalgamation remains 3.49.1.
- Migrate derive attributes and deprecated string views. Scanner offsets remain
  bounded by their input; raw UTF-16 fragments are retained without clamping.
  Regenerate public interfaces for explicit Int32 and core/json type names.
- Pass the full Windows verification gate again, including 90 native tests,
  20 JS tests, 20 wasm-gc tests, 5,134 independent REAL bit comparisons,
  concurrent synchronization/pruning, crash recovery and large-BLOB JSONL.
- Preserve the synchronization state machine, public business API and capture/wire
  formats. Update CLI version output and record the reacceptance checks and
  old-capture initialization requirements in docs/REVIEW-20261109.md.

## 0.3.8 — 2026-11-07

- Run the crash-recovery PENDING-lock probe in a separate Python process. Unix
  SQLite can reuse SHARED locks inside the blocker process, hiding an external
  writer's PENDING lock and causing a false CI failure. The independent probe
  keeps both tested commit boundaries observable on Windows and Linux.
- Preserve the 0.3.7 runtime behavior, public API and capture/wire formats.

## 0.3.7 — 2026-11-07

- Increase the default JSONL line budget to 16,777,472 UTF-16 code units,
  allowing the record envelope around an event accepted by the default source
  budget. The total budget remains 67,108,864 units. Clamp only the implicit
  line limit to a caller's total budget; explicit limits remain strict.
- Add native coverage for a near-16-Mi-unit event and compatibility with older
  total-only decoder settings, plus a real SQLite/CLI large-BLOB round trip
  through export, apply, acknowledgement, replay and audit.
- Add process-termination regressions before the target commit and between the
  target commit and source acknowledgement. Restart must recover all 700 changes
  with matching durable cursors and data. Both scripts run in the CI gate.
- Preserve public API signatures, wire formats and capture trigger format.

## 0.3.6 — 2026-11-07

- Read target before-images through the same strict raw UTF-8 decoder as snapshots
  and audits. Invalid TEXT bytes can no longer be transcoded into an apparently
  equal string, bypassing the conflict check and advancing the projection cursor.
- Make DML and WITH `Database.query` calls atomic on row-budget and statement
  errors, using an owned transaction or a nested savepoint. Finalize RETURNING
  statements before committing or rolling back; preserve caller writes for normal
  query failures and clean up an owned transaction after COMMIT BUSY.
- Retain native semantics for PRAGMA settings, explicit transaction commands and
  SQLite OR ROLLBACK. `execute` keeps its direct statement semantics, including
  the possible successful prefix of OR FAIL. Unbound parameters still mean NULL.
- Add regressions for invalid target UTF-8, filtered projections and Unicode keys,
  RETURNING budgets, caller transactions/savepoints and a real target reader lock.
- Capture trigger format and public API signatures remain unchanged.
## 0.3.5 — 2026-11-07

- Reject foreign-key DELETE action paths that return to a captured table with a
  primary-key update. SQLite can move another row into a just-deleted key before
  the outer AFTER DELETE event is recorded, causing a target uniqueness conflict.
  The check follows DELETE CASCADE and SET NULL/DEFAULT, then subsequent UPDATE
  actions, including uncaptured intermediate tables. Pure DELETE CASCADE and safe
  non-key actions remain supported alongside the existing UPDATE cycle check.
- Add persistent regression coverage for COMMIT lock failure, atomic initialization
  failure, late-event rollback, corrected retries and already-applied replay.
- Preserve the capture trigger format used by intact 0.3.2–0.3.4 sources.

## 0.3.4 — 2026-11-07

- Detect and reject foreign-key ON UPDATE action cycles involving captured tables,
  including self-reference and paths through uncaptured tables. Reentrant actions
  can emit before-images ahead of the outer update, making the journal unreplayable.
  Installation, plans, validation and diagnostics now state this conservative
  schema boundary. Acyclic cascades and nonmutating update actions remain supported.
- Report every unsupported business trigger in diagnostics, alongside missing or
  changed capture triggers, instead of incorrectly reporting a healthy source.
- List legal `sqliteX`-style table names and match the reserved MoonCDC namespace
  without case sensitivity when checking installation and initialization conflicts.
- Capture trigger format remains compatible with intact 0.3.2/0.3.3 sources.

## 0.3.3 — 2026-11-07

- Read source watermarks from both the retained journal and main.sqlite_sequence:
  SQLite OR FAIL can commit earlier trigger events without completing the statement's
  AUTOINCREMENT bookkeeping. Seal the observed watermark before either pruning
  operation so deleting the journal tail cannot reuse an acknowledged sequence.
- Explicitly qualify main.sqlite_sequence so unrelated TEMP AUTOINCREMENT staging
  tables cannot reset the reported source watermark through name resolution.
- Make incremental JSONL decoding scan each chunk once and buffer partial lines,
  eliminating repeated concatenation and rescanning for small input chunks.
- Document trusted_schema=ON as a source-writer requirement and include required
  PRAGMAs in capture plans; untrusted schema mode rejects the capture guard safely.
- Preserve the 0.3.2 trigger format. An intact 0.3.2 capture needs no additional
  trigger upgrade for this patch.

## 0.3.2 — 2026-11-07

- Reject TEMP tables/views that shadow capture/projection objects, preventing
  writes or reads from silently addressing a connection-local object while
  durable cursors advance for the main database.
- Use function-call syntax for the recursive-triggers PRAGMA so an ordinary
  table cannot spoof its value and bypass implicit-delete protection for REPLACE.
- Keep 128-column capture JSON expressions within the historical SQLite function
  argument cap of 127. Add an external-writer regression that explicitly enforces
  this cap, including quoted/Unicode identifiers and extreme Int64 values.
- Extend atomic `upgrade-capture` to known 0.3.0/0.3.1 triggers, preserving
  retained events, source identity and consumer cursors. All older captures need
  this upgrade for the revised recursive-triggers guard.
- Reject empty, oversized and duplicate persisted schema manifests rather than
  reporting invalid empty projections as healthy.

## 0.3.1 — 2026-11-07

- Preserve SQLite parameter comparison semantics while retaining UTF-8/BOM-safe
  binding. The internal CAST now has no expression affinity, preventing false
  comparisons and unintended updates for numeric-looking TEXT parameters.
- Inspect actual SQLite table kinds instead of searching CREATE TABLE text, so
  ordinary identifiers and defaults containing `VIRTUAL TABLE` remain supported.
- Verify failed capture upgrades leave definitions, journals and consumer state
  intact on insufficient budgets, invalid events and unknown trigger definitions.
- Clarify that connection-local TEMP business triggers are unsupported and cannot
  be completely inspected by persistent main-schema capture triggers.
- Capture trigger definitions are unchanged from 0.3.0; no additional upgrade is
  required for an intact 0.3.0 source.

## 0.3.0 — 2026-11-07

- Reject ordinary sync against a filtered target before any acknowledgement repair.
- Preserve valid TEXT bytes, including leading BOM, using strict raw UTF-8 capture
  decoding and UTF-8 parameter binding. Reject invalid TEXT rather than silently
  transcoding it. Capture/projection databases now explicitly require UTF-8.
- Abort source writes containing non-finite REALs or additional same-table business
  triggers; refuse installing capture on tables with such triggers.
- Add atomic, audited `upgrade-capture` for intact 0.2.0 trigger definitions.
- Normalize database REAL zeros to positive zero in both snapshots and events;
  explicitly limit database bit fidelity to nonzero finite REALs. Core wire retains -0.
- Bound direct predicate encoding, including cyclic inputs, and preserve actual
  diagnostic messages in CLI errors and operation reports.
- Add concurrent writer/sync/pruning tests and protection/Unicode/upgrade regressions.

## 0.2.0 — 2026-11-06

- Fix the acceptance-reported REAL fidelity failure: SQLite decimal formatting
  changed values such as `1e300` and could make ordinary post-snapshot updates fail
  strict before-image comparison.
- Encode REAL as a signed integer significand and binary exponent. Core wire
  encoding/decoding constructs IEEE-754 bits directly; persistent SQLite triggers
  use eleven stages of exact power-of-two scaling, with factors derived by squaring.
  Neither new path uses floating decimal formatting/parsing.
- Retain read compatibility for legacy two-element decimal REAL values. Existing
  capture triggers fail the new verifier and require a fresh capture generation,
  snapshot, consumer and target. Already lost precision cannot be recovered by
  decoding an old journal; see [the upgrade procedure](docs/OPERATIONS.md#upgrading-from-010-to-020).
- Add bitwise REAL regression coverage for `±1e300`, finite exponent boundaries,
  subnormals, signed zero in the core model, malformed pairs, JSON/JSONL snapshot
  handoff and sustained update/delete/replay. Independent Python SQLite checks
  compare 5,134 finite samples using their full binary64 bits and storage classes.
- Keep the verified compiler baseline at MoonBit `v0.10.15+943464bfa` (2026-10-12).

## 0.1.0 — 2026-10-14

- Persistent SQLite capture, consistent snapshots, retained consumer cursors.
- Atomic projection and restart recovery with lagging acknowledgement repair.
- Typed JSON/JSONL, bounded decoding, rechunking and adjacent-event compaction.
- Immutable filtered targets, audits, diagnostics and maintenance operations.
- Native CLI, independent process tests, reproducible CI and operational documentation.

Initial implementation. Metadata from intermediate development commits is not
compatibility-stable; reinitialize development databases before this version.
