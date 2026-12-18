---- MODULE DiscussionOrdering ----
EXTENDS Naturals

CONSTANTS Count, Policy
ASSUME /\ Count \in 2..3 /\ Policy \in {"Arrival", "Issued", "Capture"}
Requests == 1..Count

(* --algorithm Ordering {
variables
    writer \in 0..Count,
    issued = 0,
    pending = {},
    stamp = [i \in Requests |-> 0],
    serial = 0,
    waiting = {},
    saved = 0,
    admitted = 0,
    greatest = 0,
    contents = [i \in Requests |-> FALSE],
    onMini = FALSE,
    queued = TRUE,
    inCache = FALSE,
    acknowledged = FALSE,
    sawLate = FALSE,
    failed = FALSE;

define {
    CanInstall(i) ==
        CASE Policy = "Arrival" -> TRUE
          [] Policy = "Issued" -> i > admitted
          [] Policy = "Capture" -> stamp[i] > saved
}
\* One cache key, two windows. One request saves the queued version.
\* Writer 0 is the read-only plan case.
\* Other requests are independent reads. They can reach the mini first.
process (System = "system") {
Turn:
    while (TRUE) {
        either {
            await issued < Count;
            issued := issued + 1 || pending := pending \cup {issued + 1};
        } or {
            with (i \in pending) {
                \* Final Library turn, after any slow work.
                pending := pending \ {i} ||
                serial := serial + 1 ||
                stamp[i] := serial + 1 ||
                contents[i] := (onMini \/ i = writer) ||
                onMini := (onMini \/ i = writer) ||
                waiting := waiting \cup {i};
            };
        } or {
            with (i \in waiting) {
                \* Successful publication or a superseded callback. The old
                \* response cannot replace the winner if the gate rejects it.
                waiting := waiting \ {i} ||
                greatest := (IF stamp[i] > greatest THEN stamp[i] ELSE greatest) ||
                sawLate := (sawLate \/ stamp[i] < greatest) ||
                admitted := (IF CanInstall(i) THEN i ELSE admitted) ||
                saved := (IF CanInstall(i) THEN stamp[i] ELSE saved) ||
                inCache := (IF CanInstall(i) THEN contents[i] ELSE inCache) ||
                acknowledged := (acknowledged \/ i = writer);
            };
        } or {
            \* Lost response, cancellation or failed store transaction. No ack.
            with (i \in waiting) {
                waiting := waiting \ {i} || failed := TRUE;
            };
        } or {
            \* Removal is a separate transaction after a successful response.
            await queued /\ acknowledged;
            queued := FALSE;
        } or {
            await issued = Count /\ pending = {} /\ waiting = {} /\ (~queued \/ ~acknowledged);
            skip;
        };
    }
}
} *)

TypeOK ==
    /\ writer \in 0..Count /\ issued \in 0..Count /\ serial \in 0..Count
    /\ pending \in SUBSET Requests /\ waiting \in SUBSET Requests
    /\ stamp \in [Requests -> 0..Count] /\ contents \in [Requests -> BOOLEAN]
    /\ saved \in 0..Count /\ admitted \in 0..Count /\ greatest \in 0..Count
    /\ onMini \in BOOLEAN /\ queued \in BOOLEAN /\ inCache \in BOOLEAN
    /\ acknowledged \in BOOLEAN /\ sawLate \in BOOLEAN /\ failed \in BOOLEAN
NeverRollBack == saved = greatest
NoVanishingDraft == queued \/ inCache
NoLateSuccessWithFailure == ~(failed /\ sawLate /\ ~queued /\ inCache)
NoReorderedSave == ~(writer = 1 /\ stamp[2] > 0 /\ stamp[1] > stamp[2] /\ ~queued /\ inCache /\ sawLate)
====
