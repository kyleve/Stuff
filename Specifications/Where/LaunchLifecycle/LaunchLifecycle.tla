---- MODULE LaunchLifecycle ----
EXTENDS Integers

CONSTANTS Implementation, MaxTeardowns

ASSUME /\ Implementation \in {"current", "before", "broken"}
       /\ MaxTeardowns \in 1..2

\* The first launch step and the first teardown step legally share an ID.
EmptyMemo == [i \in 1..2 |-> "empty"]

(* --algorithm LaunchLifecycleAlgorithm {
variables foreground = FALSE,
          promotedFrom = "none",
          drive = "launch",
          pending = "none",
          memo = EmptyMemo,
          runs = [i \in 1..2 |-> 0],
          teardowns = 0,
          failed = FALSE,
          capture = "none",
          result = "none";

process (Activation = "Activation") {
EnterForeground:
    while (TRUE) {
        await ~foreground;
        foreground := TRUE ||
        promotedFrom := IF pending = "gate" THEN "gate" ELSE drive;
        if (Implementation = "before" \/ drive \in {"launch", "ready"}) {
            drive := IF pending = "none" THEN "launch" ELSE "draining" ||
            result := "none";
            if (Implementation = "broken") { memo := EmptyMemo; };
        };
    }
}

fair process (Runner = "Runner") {
Walk:
    while (TRUE) {
        await drive = "launch" /\ pending = "none";
        if (memo[1] = "empty") { pending := "first"; }
        else {
            if (memo[2] = "empty") { pending := "second"; }
            else {
                drive := "ready" ||
                result := memo[1] ||
                capture := IF foreground THEN "scheduled" ELSE "none";
            };
        };
    }
}

fair process (LaunchStep = "LaunchStep") {
CompleteLaunchStep:
    while (TRUE) {
        await pending \in {"first", "second"};
        with (i = IF pending = "first" THEN 1 ELSE 2) {
            either {
                \* Even a superseded step may finish successfully during the drain.
                memo[i] := "launch" || runs[i] := runs[i] + 1 ||
                drive := "launch" || pending := "none";
            } or {
                \* Only the current drive can publish a throw.
                failed := drive # "draining" ||
                drive := IF drive = "draining" THEN "launch" ELSE "failed" ||
                pending := "none";
            };
        };
    }
}

fair process (Detached = "Detached") {
FinishCapture:
    while (TRUE) {
        await capture = "scheduled";
        capture := "finished";
    }
}

process (Reset = "Reset") {
BeginTeardown:
    while (TRUE) {
        await drive = "ready" /\ capture # "scheduled" /\ teardowns < MaxTeardowns;
        drive := "teardown" || pending := "erase" || result := "none" ||
        memo := EmptyMemo || capture := "none" || teardowns := teardowns + 1;
    }
}

fair process (Teardown = "Teardown") {
CompleteTeardownWork:
    while (TRUE) {
        await pending \in {"erase", "gate", "children"};
        if (drive = "draining") {
            \* The old promotion path can cancel a gate or drain a late erase.
            if (pending = "erase") {
                either { memo[1] := "teardown"; } or { skip; };
            };
            drive := "launch" || pending := "none";
        } else {
            if (pending = "children") {
                \* Only a successful teardown starts a fresh attempt.
                drive := "launch" || pending := "none" ||
                memo := EmptyMemo || runs := [i \in 1..2 |-> 0];
            } else {
                either {
                    if (pending = "erase" /\ Implementation = "before") {
                        memo[1] := "teardown";
                    };
                    pending := IF pending = "erase" THEN "gate" ELSE "children";
                } or {
                    drive := "failed" || pending := "none" || failed := TRUE;
                };
            };
        };
    }
}

process (Settled = "Settled") {
Idle:
    while (TRUE) {
        await drive \in {"ready", "failed"};
        skip;
    }
}
} *)

TypeOK ==
    /\ foreground \in BOOLEAN
    /\ promotedFrom \in {"none", "launch", "ready", "teardown", "gate", "failed"}
    /\ drive \in {"launch", "draining", "ready", "teardown", "failed"}
    /\ pending \in {"none", "first", "second", "erase", "gate", "children"}
    /\ memo \in [1..2 -> {"empty", "launch", "teardown"}]
    /\ runs \in [1..2 -> 0..2]
    /\ teardowns \in 0..MaxTeardowns
    /\ failed \in BOOLEAN
    /\ capture \in {"none", "scheduled", "finished"}
    /\ result \in {"none", "launch", "teardown"}

SingleDrive ==
    /\ (pending \in {"first", "second"} => drive \in {"launch", "draining"})
    /\ (pending \in {"erase", "gate", "children"} => drive \in {"teardown", "draining"})
MemoNoDoubleRun == \A i \in 1..2 : runs[i] <= 1
UndeterminedNoCaptureToday == ~foreground => capture = "none"
ForegroundSchedulesCapture == foreground /\ drive = "ready" => capture # "none"
FailureIsTerminal == failed => drive = "failed"
LaunchOwnsResult == drive = "ready" => result = "launch"
PromotionPreservesTeardown == drive = "draining" => pending \in {"first", "second"}
EventuallySettled == <>[](drive \in {"ready", "failed"})

\* Deliberately false in reachability controls.
NoVisibleFailure == ~(promotedFrom = "failed" /\ drive = "failed")
NoVisibleTeardownGate == ~(promotedFrom = "gate" /\ pending = "gate" /\ drive = "teardown")
NoRelaunchWithPendingCapture ==
    ~(promotedFrom = "gate" /\ teardowns = MaxTeardowns /\ drive = "ready" /\ capture = "scheduled")

====
