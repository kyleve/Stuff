---- MODULE CompatibilityLocalInspection ----
EXTENDS Integers

CONSTANTS Implementation, MaxOpenings
ASSUME /\ Implementation \in {"guarded", "acceptRetired", "openingOnly",
                              "latestOnly", "trustSession", "waitForID"}
       /\ MaxOpenings \in 1..2

\* A newer-format day can be outside the visible dates. The later save is v6.
Histories == {<<6, 6>>, <<7, 6>>}
Minimum(rows) == IF 7 \in {rows[1], rows[2]} THEN 7 ELSE 6
Waiting == [owner |-> 0, ticket |-> 0, minimum |-> 0]
Results == [owner : 1..MaxOpenings, ticket : 1..(MaxOpenings + 1), minimum : 6..7]

(* --algorithm LocalInspection {
variables opening = 1, attempt = 1, history \in Histories, delivery = "none",
          identity = "pending", pending = {}, decision = Waiting,
          session = 0, used = 0, refused = FALSE, late = "none";

define {
    Current(r) == r.owner = opening /\ r.ticket = attempt
    CanStart == decision = Waiting /\ delivery # "applying" /\
                ~(\E r \in pending : Current(r))
    Ready == Current(decision) /\ decision.minimum = 6
    Settled == used = attempt \/ (decision.minimum = 7 /\ session = 0)
}

\* One identity request may never finish. Neither outcome enables transfers.
process (Network = "network") {
TemporaryFailure:
    while (TRUE) {
        await identity = "pending";
        identity := "unavailable";
    }
}

\* Same account, two independently verified fixture stores. Results already
\* computed by the retired opening may outlive it.
process (Replacement = "replacement") {
ReplaceOpening:
    while (TRUE) {
        await opening < MaxOpenings /\ session = 0;
        with (rows \in Histories) {
            opening := opening + 1 || attempt := attempt + 1 ||
            history := rows || decision := Waiting ||
            delivery := IF delivery = "none" THEN "none" ELSE "done";
        };
    }
}

process (Invalidation = "invalidation") {
SuspendAccess:
    while (TRUE) {
        await delivery = "none" /\ decision.minimum # 7;
        delivery := "applying" || decision := Waiting || attempt := attempt + 1;
    }
}

fair process (Importer = "importer") {
FinishImport:
    while (TRUE) {
        await delivery = "applying";
        with (incoming \in 6..7) {
            history := IF incoming = 7 THEN <<7, 6>> ELSE history ||
            delivery := "done";
        };
    }
}

\* A stable snapshot has finished. Its return to the coordinator can be delayed.
fair process (Scanner = "scanner") {
Inspect:
    while (TRUE) {
        await CanStart;
        with (found = IF Implementation = "latestOnly" THEN history[2] ELSE Minimum(history)) {
            pending := pending \cup {[owner |-> opening, ticket |-> attempt, minimum |-> found]};
        };
    }
}

fair process (Coordinator = "coordinator") {
PublishDecision:
    while (TRUE) {
        with (r \in {p \in pending : Current(p)}) {
            decision := r || pending := pending \ {r};
        };
    }
}

\* A cancelled callback is allowed to arrive but is never obliged to return.
process (LateCallback = "late") {
ReturnRetired:
    while (TRUE) {
        with (r \in {p \in pending : ~Current(p)}) {
            pending := pending \ {r};
            if ((Implementation = "acceptRetired" /\ r.owner # opening) \/
                (Implementation = "openingOnly" /\ r.owner = opening)) {
                decision := r;
            } else {
                if (r.owner # opening /\ decision # Waiting /\ r.minimum # decision.minimum) {
                    late := IF r.minimum = 6 THEN "success" ELSE "failure";
                };
            };
        };
    }
}

fair process (Launcher = "launcher") {
StartSession:
    while (TRUE) {
        await Ready /\ session = 0;
        await Implementation # "waitForID" \/ identity # "pending";
        session := opening;
    }
}

fair process (Caller = "caller") {
UseSession:
    while (TRUE) {
        await session = opening /\ used # attempt;
        if (Ready \/ Implementation = "trustSession") {
            used := attempt;
        } else {
            \* Count a rejected call specifically between scan and delivery.
            await ~refused /\ (\E r \in pending : Current(r));
            refused := TRUE;
        };
    }
}

fair process (Shutdown = "shutdown") {
RetireSession:
    while (TRUE) {
        await session # 0 /\ decision.minimum = 7;
        session := 0;
    }
}

process (Idle = "idle") {
Park:
    while (TRUE) {
        await Settled \/ (Implementation = "waitForID" /\ identity = "pending" /\ Ready);
        skip;
    }
}
} *)

TypeOK ==
    /\ opening \in 1..MaxOpenings /\ attempt \in 1..(MaxOpenings + 1)
    /\ history \in Histories /\ delivery \in {"none", "applying", "done"}
    /\ identity \in {"pending", "unavailable"}
    /\ pending \subseteq Results /\ decision \in Results \cup {Waiting}
    /\ session \in 0..opening /\ used \in 0..attempt /\ refused \in BOOLEAN
    /\ late \in {"none", "success", "failure"}

OnlyCurrentDecision == decision = Waiting \/ (decision.owner = opening /\ decision.ticket = attempt)
FullHistory == decision # Waiting => ((decision.minimum = 6) <=> (\A i \in 1..2 : history[i] = 6))
NoUseWhileSuspended == used = attempt => decision.minimum = 6 /\ session = opening
LocalProgress ==
    <>[](IF \A i \in 1..2 : history[i] = 6 THEN used = attempt ELSE decision.minimum = 7 /\ session = 0)

NeverDiscardedSuccess == ~(late = "success" /\ decision.minimum = 7 /\ identity = "pending")
NeverDiscardedFailure == ~(late = "failure" /\ used = attempt /\ identity = "pending")
NeverResumed == ~(refused /\ used = attempt /\ identity = "pending")
NeverRetired == ~(refused /\ decision.minimum = 7 /\ session = 0 /\ identity = "pending")
====
