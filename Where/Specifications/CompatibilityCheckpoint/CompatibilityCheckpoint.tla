---- MODULE CompatibilityCheckpoint ----
EXTENDS Integers, Sequences

CONSTANTS Implementation, MaxCommits
ASSUME /\ Implementation \in {"pinned", "endCursor", "adjacent", "uncheckedRead", "waitForID"}
       /\ MaxCommits \in 1..2

Minimum(rows, through) == IF \E i \in 1..through : rows[i] = 7 THEN 7 ELSE 6

(* --algorithm Checkpoint {
variables remote = 6, history = <<>>, notified = 0,
          life = "running", identity = "pending", always = TRUE,
          phase = "cold", captured = 0, inspected = 6, failed = FALSE,
          cursor = 0, floor = 6, reviewed = {}, expiry = "valid",
          work = "read", unsafeSave = FALSE, unsafeRead = FALSE;

define {
    HistoryHead == Len(history)
    Alive == life \notin {"dead", "interrupted"}
    NeedsScan == phase = "cold" \/ cursor # HistoryHead \/ expiry = "expired"
    MayInspect == Alive /\ identity # "B"
    CanWork == MayInspect /\ floor = 6 /\
               (Implementation # "waitForID" \/ identity # "pending")
    Current == phase = "idle" /\ ~NeedsScan
}

process (Cloud = "cloud") {
RaiseMinimum:
    while (TRUE) {
        await remote = 6;
        remote := 7;
    }
}

\* One mirrored import and optionally a later compatible sibling save.
\* Neither waits for the app, its actor, or a history notification.
process (OtherWriter = "other") {
PhysicalCommit:
    while (TRUE) {
        await HistoryHead < MaxCommits;
        history := Append(history, IF HistoryHead = 0 THEN remote ELSE 6);
    }
}

process (Observer = "observer") {
Notify:
    while (TRUE) {
        await Alive /\ notified < HistoryHead;
        notified := HistoryHead;
    }
}

process (Network = "network") {
IdentityResult:
    while (TRUE) {
        await Alive /\ identity = "pending";
        with (answer \in {"unavailable", "A", "B"}) {
            identity := answer;
        };
    }
}

process (Authorization = "authorization") {
LosePermission:
    while (TRUE) {
        await always;
        always := FALSE;
    }
}

process (Prune = "prune") {
ExpireToken:
    while (TRUE) {
        await cursor > 0 /\ expiry = "valid";
        expiry := "expired";
    }
}

process (Kill = "kill") {
Terminate:
    while (TRUE) {
        await life = "running";
        life := IF notified = 0 /\ cursor < HistoryHead THEN "interrupted" ELSE "dead" ||
        phase := "cold" || captured := 0 || inspected := 6 ||
        work := "read" || identity := IF identity = "B" THEN "B" ELSE "pending";
    }
}

process (Restart = "restart") {
Relaunch:
    while (TRUE) {
        await ~Alive;
        life := IF life = "dead" THEN "relaunched" ELSE "recovering";
    }
}

\* This is a scheduled local request. Poll durable history even if no push arrives.
fair process (Scanner = "scanner") {
CaptureHead:
    while (TRUE) {
        await MayInspect /\ phase \in {"cold", "idle"} /\ NeedsScan /\
              work \notin {"reading", "saving"};
        captured := HistoryHead || phase := "scanning";
    }
}

fair process (Reader = "reader") {
InspectPrefix:
    while (TRUE) {
        await MayInspect /\ phase = "scanning";
        with (start = IF expiry = "expired" THEN 0 ELSE cursor) {
            inspected := IF floor = 7 \/ (\E i \in (start + 1)..captured : history[i] = 7)
                         THEN 7 ELSE 6;
        };
        phase := "persisting";
    }
}

fair process (Writer = "writer") {
PersistCheckpoint:
    while (TRUE) {
        await MayInspect /\ phase = "persisting";
        either {
            await ~failed;
            failed := TRUE || phase := "cold";
        } or {
            \* Commit a single evidence record. An invalid token needs a complete
            \* rescan even if pruning crossed the preceding inspection.
            if (expiry = "expired") {
                phase := "cold" || expiry := "retry" || cursor := 0;
            } else {
                cursor := IF Implementation = "endCursor" THEN HistoryHead ELSE captured ||
                floor := inspected || reviewed := reviewed \cup (1..captured) ||
                phase := "idle";
                if (expiry = "retry") { expiry := "rebuilt"; };
            };
        };
    }
}

fair process (Request = "request") {
BeginRead:
    while (TRUE) {
        await CanWork /\ Current /\ work = "read";
        work := "reading";
    }
}

fair process (LocalReader = "localReader") {
ReadDay:
    while (TRUE) {
        await MayInspect /\ work = "reading";
        if (Current \/ Implementation = "uncheckedRead") {
            unsafeRead := Minimum(history, HistoryHead) > 6 || work := "editing";
        } else {
            work := "read";
        };
    }
}

fair process (Editor = "editor") {
FinalHistoryCheck:
    while (TRUE) {
        await CanWork /\ Current /\ work = "editing";
        work := "saving";
    }
}

fair process (Saver = "saver") {
CommitDay:
    while (TRUE) {
        await MayInspect /\ work = "saving";
        if (CanWork /\ (Current \/ Implementation = "adjacent")) {
            unsafeSave := Minimum(history, HistoryHead) > 6 || work := "edited";
        } else {
            work := "read";
        };
    }
}

fair process (Recorder = "recorder") {
RecordSample:
    while (TRUE) {
        await CanWork /\ Current /\ always /\ work = "edited";
        work := "recorded";
    }
}

process (Idle = "idle") {
Park:
    while (TRUE) {
        await ~MayInspect \/ (Current /\ work \notin {"reading", "saving"} /\
              (~CanWork \/ work = "recorded" \/ (work = "edited" /\ ~always)));
        skip;
    }
}
} *)

TypeOK ==
    /\ remote \in 6..7 /\ history \in UNION {[1..n -> 6..7] : n \in 0..MaxCommits}
    /\ notified \in 0..HistoryHead /\ life \in {"running", "dead", "interrupted", "relaunched", "recovering"}
    /\ identity \in {"pending", "unavailable", "A", "B"} /\ always \in BOOLEAN
    /\ phase \in {"cold", "idle", "scanning", "persisting"}
    /\ captured \in 0..HistoryHead /\ inspected \in 6..7 /\ failed \in BOOLEAN
    /\ cursor \in 0..HistoryHead /\ floor \in 6..7 /\ reviewed \subseteq 1..HistoryHead
    /\ expiry \in {"valid", "expired", "retry", "rebuilt"}
    /\ work \in {"read", "reading", "editing", "saving", "edited", "recorded"}
    /\ unsafeSave \in BOOLEAN /\ unsafeRead \in BOOLEAN

NoSkippedImport == 1..cursor \subseteq reviewed /\ floor >= Minimum(history, cursor)
NoStaleRead == ~unsafeRead
NoStaleSave == ~unsafeSave
Eligible == MayInspect /\ Minimum(history, HistoryHead) = 6
LocalProgress ==
    /\ (<>[]Eligible => <>[](work \in {"edited", "recorded"}))
    /\ (<>[](Eligible /\ always) => <>[](work = "recorded"))
CatchUp == (<>[]MayInspect) => <>[](Current /\ floor = Minimum(history, HistoryHead))

NeverRecordedOffline == ~(identity = "pending" /\ work = "recorded" /\ remote = 7 /\ HistoryHead = 0)
NeverRecovered == ~(life = "recovering" /\ failed /\ expiry = "rebuilt" /\ notified = 0 /\
                    cursor = 2 /\ floor = 7)
====
