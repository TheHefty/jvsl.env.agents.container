# The one definition of a debt the ceremonies share, included with
#   jq -L <this folder> 'include "work"; …'
# (task refinement-plans-a-debts-fix-as-tasks-under-it). A debt is a bug labelled
# with one of the kinds the board already knows; it is like a story, and its fix
# is planned at refinement as tasks under it. A bug with none of these labels is
# not a debt by the rules' definition, and the ceremonies do not treat it as one.
def debt_kinds: ["defect", "hotfix", "shortcut"];
def is_debt: .issue_type == "bug" and ((.labels // []) | any(. as $l | debt_kinds | index($l)));

# A task closed by refine-reject, from the reason it writes: rejected, not done.
# refine-candidates.test.sh feeds it the real script's reason, so the two cannot
# drift apart (debt ay8).
def rejected: (.close_reason // "") | startswith("Rejected in refinement:");

# The epic and story a task is cut under, as {epic, story} titles, or null when
# it is not a task under a story under an epic (story
# the-ceremonies-work-on-the-epics-branches). $byid maps id to item. Titles are
# made slugs here, because real ones are not all slugs (one has spaces, another a
# comma): lowercase, every run of anything but a-z and 0-9 one dash. The brief
# and planning-branches both name branches through this, so they cannot differ.
# The branches are epic/<epic> and story/<epic>/<story>.
def slug: ascii_downcase | gsub("[^a-z0-9]+"; "-") | sub("^-+"; "") | sub("-+$"; "");
def parent_of($byid): ((.dependencies // []) | map(select(.type == "parent-child")) | first | .depends_on_id) as $p
    | if $p == null then null else $byid[$p] end;
def epic_story($byid): parent_of($byid) as $s
    | if $s == null or $s.issue_type != "feature" then null
      else ($s | parent_of($byid)) as $e
      | if $e == null or $e.issue_type != "epic" then null else {epic: ($e.title | slug), story: ($s.title | slug), titles: [$e.title, $s.title]} end end;
