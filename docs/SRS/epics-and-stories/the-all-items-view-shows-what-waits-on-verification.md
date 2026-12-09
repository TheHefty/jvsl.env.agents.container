# Epic: the All items view shows what waits on verification

**In the board's All items view, a story or a debt whose work is done and that waits only on its
live verification has its own column, after In progress.**

Proposed for the SRS gate on 2026-12-09, from the developer's request that day.

### The problem

The All items view sorts every item by its stored state: Proposals, Open, In progress, Blocked,
Deferred, Closed. A story or a debt whose tasks have all merged and been accepted is still stored as
open, because it closes only once verified live. So in All items it sits in Open beside work nobody
has started, and the developer cannot tell from that view what is finished and waiting on
verification from what has not begun. The Stories by epic view already draws that state as its own
column, through the same definition `refine-candidates` uses for its "Awaiting verification"
agenda; All items does not.

**Decided by João Lima before any story** (2026-12-09):

- **All items only.** The column goes after In progress in All items. The Tasks and By story views
  keep their columns: a task is not verified live, so it has no such state.
- **Stories and debts only, by the definition the board already has.** An item is awaiting
  verification when the Stories by epic view would put it there: a story or a debt, agreed, not
  closed, whose agreed tasks are all done and none is open. No second definition is written.
- **Done work wins over a blocker.** A story or a debt awaiting verification that also waits on an
  open blocker is shown in Awaiting verification: its work is done, and what it waits on is the
  live check.

**Out of scope, and said so:** the board still only reads; nothing here verifies or closes an item,
which stays `refine-verify`'s. The Tasks, By story, Epics and Stories by epic views do not change.

**Deadline and hours:** none — the charter sets no deadline or hours budget.

Threat model: unchanged — it regroups items the board already reads from the same export; no new
data, surface or role. The developer's answer on 2026-12-09.

| # | Story | Why in that order |
|---|---|---|
| 1 | the All items view has an Awaiting verification column | the whole of the request |

## Story 1: the All items view has an Awaiting verification column

What it adds:
- All items shows Proposals, Open, In progress, Awaiting verification, Blocked, Deferred, Closed, in
  that order.
- A story or a debt whose agreed tasks are all done, and that is not closed, is in Awaiting
  verification, not in Open, even when an open blocker would otherwise put it in Blocked.
- An epic, a task, and a story or debt with work still open, stay where they were.

Threat model: unchanged.

```gherkin
Scenario: a story whose tasks are done waits in its own column
  Given a story whose agreed tasks have all closed, and which is not verified
  When the developer opens the All items view
  Then the story is in Awaiting verification, after In progress
  And it is not in Open

Scenario: a story with work left stays in Open
  Given a story with an agreed task still open
  When the developer opens the All items view
  Then the story is in Open

Scenario: a blocked story whose work is done waits on its verification
  Given a story whose agreed tasks have all closed, and which waits on an open blocker
  When the developer opens the All items view
  Then the story is in Awaiting verification
```
