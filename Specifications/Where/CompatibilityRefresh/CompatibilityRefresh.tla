---- MODULE CompatibilityRefresh ----
EXTENDS Integers

CONSTANTS Implementation, MaxInputs

ASSUME /\ Implementation \in {"current", "alwaysRead", "trustOldGrant", "ignoreExpiry",
                              "reuseOnReturn", "trustStamp", "eagerPoll",
                              "reuseOnPush", "keepLongWait", "matchInterval", "skipPoll"}
       /\ MaxInputs \in Nat \ {0}

Decisions == {"checking", "verified", "offline", "waiting", "blocked"}
Grants == {"verified", "offline"}
Intervals == {30, 60, 600}
Period(d) == CASE d = "verified" -> 600
               [] d = "waiting" -> 30
               [] OTHER -> 60

(* --algorithm CompatibilityRefreshAlgorithm {
variables inputs = 0, active = FALSE, activation = "none", promoted = FALSE,
          decision = "checking", stamp = "none", handle = "idle",
          interval = 0, poll = "off", obsolete = 0,
          fault = "none", joinedPending = FALSE, witness = "none";

define {
    MayReuse(origin) ==
        /\ (origin = "launch"
            \/ (Implementation = "reuseOnReturn" /\ origin = "warm")
            \/ (Implementation = "reuseOnPush" /\ origin = "direct"))
        /\ decision = "verified" \/ Implementation = "trustStamp"
        /\ stamp = "fresh" \/ Implementation = "ignoreExpiry"
        /\ Implementation # "alwaysRead"

    \* The installed handle wins even when its owner has yet to clear a finished task.
    Route(origin) ==
        IF handle # "idle" THEN
            IF Implementation = "trustOldGrant" /\ origin = "launch" /\
               decision = "verified" /\ handle = "reading" THEN "reuse" ELSE "join"
        ELSE IF MayReuse(origin) THEN "reuse" ELSE "start"

    \* Judge the dispatch at entry. Later success cannot repair a bad choice.
    Violation(origin, route) ==
        CASE origin = "obsolete" -> "obsolete"
          [] origin = "poll" /\ poll # "awake" -> "eager"
          [] OTHER -> IF handle # "idle" THEN
                          IF route # "join" THEN "bypassed" ELSE "none"
                      ELSE IF origin = "launch" /\ decision = "verified" /\ stamp = "fresh" THEN
                          IF route # "reuse" THEN "duplicate" ELSE "none"
                      ELSE IF route # "start" THEN "unsafeReuse" ELSE "none"
}

macro Request(origin) {
    with (route = Route(origin)) {
        fault := Violation(origin, route);
        if (route = "join") {
            if (origin = "launch" /\ handle = "reading" /\ decision = "verified") {
                joinedPending := TRUE;
            };
            if (origin = "poll") {
                poll := IF handle = "finished" THEN "returning" ELSE "joined";
            };
        } else {
            if (route = "start") {
                handle := "reading" || stamp := "none" || joinedPending := FALSE;
                if (origin = "poll") {
                    poll := "created";
                };
            };
        };
    };
}

\* Keep one representative wake that already returned from sleep. Its
\* cancellation guard may run after a new owner has taken the same interval.
macro ReplaceTimer(seconds) {
    if (poll = "awake" /\ obsolete = 0) {
        obsolete := interval;
    };
    interval := seconds || poll := IF seconds = 0 THEN "off" ELSE "scheduled";
}

\* Publication and the synchronous onStateChange callback cannot interleave.
\* Revocation detaches the handle. A poll awaiting it still has to unwind.
macro Publish(result, revoke) {
    if (active /\ interval # Period(result) /\
        ~(Implementation = "keepLongWait" /\ decision = "verified" /\ result = "offline")) {
        ReplaceTimer(Period(result));
    } else {
        if (revoke /\ poll \in {"created", "joined"}) {
            poll := "draining";
        };
    };
    decision := result ||
    handle := IF revoke THEN "idle" ELSE "published";
}

process (Scene = "scene") {
SceneChange:
    while (TRUE) {
        await inputs < MaxInputs;
        inputs := inputs + 1;
        if (active) {
            active := FALSE || activation := "none";
            ReplaceTimer(0);
        } else {
            active := TRUE || activation := "queued";
            ReplaceTimer(Period(decision));
        };
    }
}

process (Enter = "enter") {
EnterForeground:
    while (TRUE) {
        await activation = "queued";
        if (promoted) {
            \* enterForeground returns immediately for a foreground drive.
            Request("warm");
            activation := "none";
        } else {
            activation := "launch" || promoted := TRUE;
        };
    }
}

\* The promotion can remain parked in setup. Its eventual refresh is optional.
process (Activate = "activate") {
AfterPromotion:
    while (TRUE) {
        await activation = "launch" /\ decision # "checking";
        Request("launch");
        activation := "none";
    }
}

process (Caller = "caller") {
ExternalRequest:
    while (TRUE) {
        await inputs < MaxInputs;
        inputs := inputs + 1;
        either {
            Request("launch");
        } or {
            Request("direct");
        } or {
            Publish("blocked", TRUE);
            joinedPending := FALSE;
        };
    }
}

process (Clock = "clock") {
LeaveReuseWindow:
    while (TRUE) {
        await stamp = "fresh";
        stamp := "expired";
    }
}

fair process (Verifier = "verifier") {
PublishResult:
    while (TRUE) {
        await handle = "reading";
        \* A durable grant can predate launch or survive a failed receipt write.
        \* Leave its eligibility to the separate publication model.
        with (result \in {"verified", "waiting", "blocked", "offline", "cancelled"}) {
            if (result = "cancelled") {
                handle := "published";
            } else {
                if (joinedPending /\ result = "blocked") {
                    witness := "joinedRevocation";
                } else {
                    if (poll = "created" /\ decision = "waiting" /\ result = "verified") {
                        witness := "pollRecovery";
                    };
                };
                stamp := IF result = "verified" THEN "fresh" ELSE "none";
                Publish(result, decision \in Grants /\ result \notin Grants);
            };
            joinedPending := FALSE;
        };
    }
}

fair process (Worker = "worker") {
FinishTask:
    while (TRUE) {
        await handle = "published";
        handle := "finished" || poll := IF poll = "joined" THEN "returning" ELSE poll;
    }
}

fair process (Creator = "creator") {
ClearHandle:
    while (TRUE) {
        await handle = "finished";
        handle := "idle" || poll := IF poll = "created" THEN "returning" ELSE poll;
    }
}

fair process (Start = "start") {
FirstWait:
    while (TRUE) {
        await poll = "scheduled";
        if (Implementation = "eagerPoll") {
            Request("poll");
        } else {
            poll := "sleeping";
        };
    }
}

fair process (Timer = "timer") {
Wake:
    while (TRUE) {
        await poll = "sleeping";
        poll := "awake";
    }
}

fair process (Resume = "resume") {
CheckCancellation:
    while (TRUE) {
        await poll = "awake";
        if (Implementation = "skipPoll") {
            poll := "sleeping";
        } else {
            Request("poll");
        };
    }
}

process (Cancelled = "cancelled") {
LateWake:
    while (TRUE) {
        await obsolete # 0;
        if (Implementation = "matchInterval" /\ interval = obsolete) {
            Request("obsolete");
        };
        obsolete := 0;
    }
}

fair process (Loop = "loop") {
NextWait:
    while (TRUE) {
        await poll \in {"returning", "draining"};
        poll := "sleeping";
    }
}

process (Idle = "idle") {
Quiescent:
    while (TRUE) {
        await ~active /\ handle = "idle";
        skip;
    }
}
} *)

TypeOK ==
    /\ inputs \in 0..MaxInputs /\ active \in BOOLEAN /\ promoted \in BOOLEAN
    /\ activation \in {"none", "queued", "launch"}
    /\ decision \in Decisions /\ stamp \in {"none", "fresh", "expired"}
    /\ handle \in {"idle", "reading", "published", "finished"}
    /\ interval \in Intervals \cup {0} /\ obsolete \in Intervals \cup {0}
    /\ poll \in {"off", "scheduled", "sleeping", "awake", "created", "joined", "draining", "returning"}
    /\ joinedPending \in BOOLEAN /\ witness \in {"none", "joinedRevocation", "pollRecovery"}
    /\ fault \in {"none", "bypassed", "unsafeReuse", "duplicate", "obsolete", "eager"}

OneForegroundTimer ==
    /\ (active <=> poll # "off")
    /\ (~active => interval = 0 /\ activation = "none")
    /\ (poll = "created" => handle # "idle")
    /\ (poll = "joined" => handle \in {"reading", "published"})

RecoveryCadence ==
    active => CASE decision = "verified" -> interval = 600
                [] decision = "waiting" -> interval = 30
                [] OTHER -> interval = 60

JoinBeforeReuse == fault # "bypassed"
OnlyFreshLaunchReuse == fault # "unsafeReuse"
NoRepeatLaunchRead == fault # "duplicate"
NoCancelledPoll == fault # "obsolete"
WaitBeforePolling == fault # "eager"

\* Once external requests stop, a continuously active timer starts new reads
\* and returns to sleep repeatedly, even if no push ever arrives.
FallbackContinues == (<>[]active) => ([]<>(poll = "created") /\ []<>(poll = "sleeping"))

NoJoinedRevocation == witness # "joinedRevocation"
NoPollRecovery == witness # "pollRecovery"
NoDrainingPoll == poll # "draining"
====
