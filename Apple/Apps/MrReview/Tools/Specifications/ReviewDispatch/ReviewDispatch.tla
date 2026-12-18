---- MODULE ReviewDispatch ----
EXTENDS Naturals, FiniteSets

CONSTANTS Attempts, SaveFirst, ReplayUnknown
ASSUME /\ Attempts \in 1..3
       /\ SaveFirst \in BOOLEAN
       /\ ReplayUnknown \in BOOLEAN

Kinds == {"create", "add", "submit", "thread"}
Resting == {"idle", "cancelled", "failed", "blocked", "done"}
Active == {"targets", "feedback", "prepared", "approved", "saved",
           "committed", "queued", "waiting", "ack"}

(* --algorithm ReviewDispatchAlgorithm {
variables
    \* One logical step. Attempt numbers distinguish calls for that same step.
    kind \in Kinds, attempt = 0, phase = "idle", journal = "eligible", cancelled = FALSE,
    \* History survives a crash only for the checker. The host consults journal.
    previous = "eligible", dispatched = {}, sent = {}, applied = {}, refused = {}, acknowledged = {},
    cancelledInRead = FALSE, retriedCancellation = FALSE,
    lostReply = FALSE, restartedHeld = FALSE;

process (Caller = "caller") {
Admit:
    while (TRUE) {
        await phase \in Resting /\ attempt < Attempts;
        attempt := attempt + 1 || previous := journal ||
        cancelled := FALSE || cancelledInRead := FALSE ||
        retriedCancellation := phase = "cancelled" /\ cancelledInRead;
        if (kind = "thread") {
            if (journal = "eligible") {
                phase := "feedback";
            } else {
                phase := "blocked";
            };
        } else {
            phase := "targets";
        };
    }
}

process (Verification = "verification") {
TargetsReturn:
    while (TRUE) {
        await phase = "targets";
        either { phase := "failed"; } or { phase := "feedback"; };
    }
}

process (Preparation = "preparation") {
FeedbackReturns:
    while (TRUE) {
        await phase = "feedback";
        either {
            phase := "failed";
        } or {
            \* prepare changes a local copy. An outstanding step has no new write.
            if (journal = "eligible" \/
               (ReplayUnknown /\ kind = "add" /\ journal = "held")) {
                phase := "prepared";
            } else {
                phase := "blocked";
            };
        };
    }
}

process (Cancellation = "cancellation") {
Cancel:
    while (TRUE) {
        await phase \in Active /\ ~cancelled;
        cancelled := TRUE || cancelledInRead := phase = "feedback";
    }
}

process (Admission = "admission") {
FinalCheck:
    while (TRUE) {
        await phase = (IF SaveFirst THEN "saved" ELSE "prepared");
        if (cancelled) {
            phase := "cancelled";
        } else {
            phase := IF SaveFirst THEN "committed" ELSE "approved";
        };
    }
}

process (Persistence = "persistence") {
SaveIntent:
    while (TRUE) {
        await phase = (IF SaveFirst THEN "prepared" ELSE "approved");
        either {
            phase := "failed";
        } or {
            journal := "held" || phase := IF SaveFirst THEN "saved" ELSE "committed";
        };
    }
}

process (Handoff = "handoff") {
Enqueue:
    while (TRUE) {
        await phase = "committed";
        dispatched := dispatched \cup {attempt} || phase := "queued";
    }
}

process (Worker = "worker") {
Perform:
    while (TRUE) {
        await phase = "queued";
        either {
            \* A local failure can precede the actual transport call.
            phase := "failed";
        } or {
            sent := sent \cup {attempt} || phase := "waiting";
        };
    }
}

process (GitHub = "github") {
RemoteOutcome:
    while (TRUE) {
        \* A timed-out request can still take effect, even after a restart.
        with (i \in sent \ (applied \cup refused)) {
            either { applied := applied \cup {i}; } or { refused := refused \cup {i}; };
        };
    }
}

process (Transport = "transport") {
Response:
    while (TRUE) {
        await phase = "waiting";
        either {
            lostReply := lostReply \/ attempt \in applied || phase := "failed";
        } or {
            await attempt \in applied;
            acknowledged := acknowledged \cup {attempt} || phase := "ack";
        };
    }
}

process (Library = "library") {
SaveAcknowledgement:
    while (TRUE) {
        await phase = "ack";
        if (kind \in {"create", "add"}) {
            either {
                phase := "failed";
            } or {
                journal := "advanced" || phase := "done";
            };
        } else {
            \* Submit and thread actions await a separate read of the outcome.
            phase := "done";
        };
    }
}

process (Host = "host") {
Crash:
    while (TRUE) {
        await phase \in Active \cup {"failed", "done"};
        phase := "stopped" || cancelled := FALSE;
    }
}

process (Recovery = "recovery") {
Restart:
    while (TRUE) {
        await phase = "stopped";
        phase := "idle" || restartedHeld := restartedHeld \/ journal = "held";
    }
}

process (Quiescence = "quiescence") {
Idle:
    while (TRUE) {
        await phase \in Resting /\ attempt = Attempts /\ sent = applied \cup refused;
    }
}
} *)

TypeOK ==
    /\ kind \in Kinds /\ attempt \in 0..Attempts
    /\ phase \in Resting \cup Active \cup {"stopped"}
    /\ {journal, previous} \subseteq {"eligible", "held", "advanced"}
    /\ dispatched \subseteq 1..attempt /\ sent \subseteq dispatched
    /\ applied \subseteq sent /\ refused \subseteq sent /\ applied \cap refused = {}
    /\ acknowledged \subseteq applied
    /\ \A b \in {cancelled, cancelledInRead, retriedCancellation, lostReply, restartedHeld} :
        b \in BOOLEAN

CancellationKeepsStep == phase = "cancelled" => journal = previous
CreatePreflightSafe ==
    kind = "create" /\ cancelledInRead /\ phase \in Resting
        => journal = previous /\ attempt \notin dispatched
IntentBeforeDispatch == dispatched # {} => journal # "eligible"
NoReplay == Cardinality(dispatched) <= 1
NoDuplicateEffect == Cardinality(applied) <= 1
AdvanceNeedsAck == journal = "advanced" => kind \in {"create", "add"} /\ acknowledged # {}

\* Negated witnesses. These fail only when the corresponding history is reachable.
NoRetryAfterCancel == ~(kind = "create" /\ retriedCancellation /\ attempt = 2 /\
                        dispatched = {2} /\ journal = "advanced")
NoLateCancellation == ~(kind = "add" /\ cancelled /\ phase = "done" /\ journal = "advanced")
HeldOnRetry == restartedHeld /\ phase = "blocked" /\ journal = "held"
NoUnsentHold == ~(kind = "create" /\ HeldOnRetry /\ dispatched = {})
NoLostReplyHold == ~(kind = "create" /\ HeldOnRetry /\ lostReply /\ applied = {1})
====
