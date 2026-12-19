---- MODULE InboxPublication ----
EXTENDS Integers

CONSTANTS Limit, RecheckAfterSave, ResetStore, InvalidateRead
ASSUME /\ Limit \in 1..3
       /\ RecheckAfterSave \in BOOLEAN
       /\ ResetStore \in BOOLEAN /\ InvalidateRead \in BOOLEAN

Reads == 1..Limit
Slots == 0..Limit
Generations == 1..3
Enabled(g) == g # 2
Stages == {"unused", "reading", "saving", "done", "failed"}

(* --algorithm InboxPublicationAlgorithm {
variables pairing = 1,
          store = 1,
          capturedStore = [i \in Reads |-> 1],
          source = 1,
          planRemoved = FALSE,
          issued = 0,
          current = 0,
          visible = 0,
          stage = [i \in Reads |-> "unused"],
          capturedPair = [i \in Reads |-> 1],
          capturedSource = [i \in Reads |-> 1],
          staleWrite = FALSE,
          lateAfterReplacement = FALSE;

define {
    Allowed(i) ==
        /\ store = capturedStore[i]
        /\ Enabled(pairing) /\ pairing = capturedPair[i]
        /\ Enabled(source) /\ source = capturedSource[i]
    \* Source loss clears the read ticket. There is no extra registration
    \* comparison at publication that could hide a missed invalidation.
    Owns(i) == i = current /\ pairing = capturedPair[i]
    Busy == {i \in Reads : stage[i] \in {"reading", "saving"}}
}

\* One main-actor turn selects one event. Awaited work remains in Busy
\* across invalidation and may report success despite cancellation.
process (App = "app") {
Turn:
    while (TRUE) {
        either {
            \* Repeated callers join the current task without a new ticket.
            await current = 0 /\ issued < Limit /\ Enabled(pairing) /\ Enabled(source);
            with (i = issued + 1) {
                issued := i ||
                current := i ||
                capturedPair[i] := pairing ||
                capturedStore[i] := store ||
                capturedSource[i] := source ||
                stage[i] := "reading";
            };
        } or {
            \* Success before calling the store. A superseded task stops here.
            with (i \in Reads) {
                await stage[i] = "reading";
                if (Owns(i)) {
                    stage[i] := "saving";
                } else {
                    stage[i] := "done";
                };
            };
        } or {
            \* Main actor resumes after the store callback. This is the
            \* publication point. The control omits only this final guard.
            with (i \in Reads) {
                await stage[i] = "saving";
                if (~RecheckAfterSave \/ Owns(i)) {
                    visible := i ||
                    staleWrite := staleWrite \/ ~Owns(i);
                } else {
                    if (visible > i /\ pairing = 3 /\ source = 3
                        /\ capturedPair[i] = 1 /\ capturedSource[i] = 1
                        /\ \E j \in Reads : j < visible /\ stage[j] = "failed") {
                        lateAfterReplacement := TRUE;
                    };
                };
                stage[i] := "done" ||
                current := IF current = i THEN 0 ELSE current;
            };
        } or {
            \* Failure in either await preserves the last authorized page.
            with (i \in Busy) {
                stage[i] := "failed" ||
                current := IF current = i THEN 0 ELSE current;
            };
        } or {
            \* The client learns that its review data was replaced. Its grant and
            \* repository registration still work. Forget the outstanding read.
            await ResetStore /\ store = 1;
            store := 2 || visible := 0 ||
            current := IF InvalidateRead THEN 0 ELSE current;
        } or {
            await pairing = 1;
            pairing := 2 || current := 0 || visible := 0;
        } or {
            await pairing = 2;
            pairing := 3;
        } or {
            await source = 1;
            source := 2 || current := 0 || visible := 0;
        } or {
            await source = 2;
            source := 3;
        } or {
            \* Removing a standalone plan invalidates the entire inbox
            \* while the pairing and repository registration stay the same.
            await ~planRemoved;
            planRemoved := TRUE || current := 0 || visible := 0;
        } or {
            \* No further requests or lifecycle changes in this finite run.
            await issued = Limit /\ Busy = {} /\ pairing = 3 /\ source = 3 /\ planRemoved;
        };
    }
}
} *)

TypeOK ==
    /\ pairing \in Generations /\ source \in Generations
    /\ store \in 1..2 /\ capturedStore \in [Reads -> 1..2]
    /\ planRemoved \in BOOLEAN
    /\ issued \in Slots /\ current \in Slots /\ visible \in Slots
    /\ stage \in [Reads -> Stages]
    /\ capturedPair \in [Reads -> Generations]
    /\ capturedSource \in [Reads -> Generations]
    /\ staleWrite \in BOOLEAN /\ lateAfterReplacement \in BOOLEAN

VisibleIsAuthorized == IF visible = 0 THEN TRUE ELSE Allowed(visible)
OnlyCurrentPublishes == ~staleWrite
NoLateCompletionAfterRetry ==
    ~(lateAfterReplacement /\ Busy = {})

====
