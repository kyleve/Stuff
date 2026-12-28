---- MODULE EditorDurability ----
EXTENDS Integers

CONSTANTS WindowCount, Limit, Policy, InitiallyMounted
ASSUME /\ WindowCount \in 1..2 /\ Limit \in 1..3
       /\ InitiallyMounted \in BOOLEAN
       /\ Policy \in {"Legacy", "PanelOnly", "PathOnly", "Guarded", "CloseBypass", "LiveDepth",
                      "WrongAcknowledgment", "ReplaceSiblings", "WrongDiscard"}

Windows == 1..WindowCount
Versions == 0..Limit
\* Two editors can start with the same saved draft. Their children get
\* different UUIDs even if the text or the local edit number is identical.
Token(i, v) == IF v = 0 THEN 0 ELSE (i - 1) * Limit + v
Owners == {"front", "parked", "gone"}
Panels == {"editor", "cover", "absent"}
Workers == {"idle", "queued", "writing", "committed", "rejected", "failed"}
Removing == {"none", "requested", "committed", "rejected", "done"}

(* --algorithm EditorDurabilityAlgorithm {
variables
    owner = [i \in Windows |-> "front"],
    page = [i \in Windows |-> 1],
    toolbar = [i \in Windows |-> 1],
    panel = [i \in Windows |-> IF InitiallyMounted THEN "editor" ELSE "absent"],
    mountedUnder = [i \in Windows |-> IF InitiallyMounted THEN 1 ELSE 0],
    latest = [i \in Windows |-> 0],
    saved = [i \in Windows |-> 0],
    worker = [i \in Windows |-> "idle"],
    captured = [i \in Windows |-> 0],
    tips = {0},
    removal = [i \in Windows |-> "none"],
    requested = [i \in Windows |-> 0],
    abandoned = [i \in Windows |-> 0],
    late = [i \in Windows |-> FALSE],
    recovered = [i \in Windows |-> FALSE];

define {
    Pending(i) == owner[i] # "gone" /\ latest[i] # saved[i]
    Editing(i) == owner[i] = "front" /\ panel[i] = "editor" /\ page[i] = 1
    \* Page 1 holds the draft. A first cover (2) can arrive before it
    \* registers. A later cover (3) has the same depth but its own ID.
    CoverID(i) == IF mountedUnder[i] = 0 THEN 2 ELSE 3
    StackDepth(p) == IF p > 1 THEN 2 ELSE p
    OwnerKey(i) == IF Policy = "LiveDepth" THEN StackDepth(mountedUnder[i]) ELSE 1
    TopKey(i) == IF Policy = "LiveDepth" THEN StackDepth(page[i]) ELSE page[i]
    InPanel(i) == Pending(i) /\ panel[i] = "editor"
    RegisteredHere(i) == Pending(i) /\ OwnerKey(i) = TopKey(i)
    GuardsPath == Policy \notin {"Legacy", "PanelOnly"}
    GuardsOwner == GuardsPath /\ Policy # "PathOnly"
    Quiet(i) == worker[i] \in {"idle", "failed"}
    Removed(i, v) == removal[i] \in {"committed", "done"} /\ requested[i] = v
}

process (Input = "Edit") {
Edit: while (TRUE) {
    with (i \in Windows) {
        await Editing(i) /\ latest[i] < Limit;
        latest[i] := latest[i] + 1 ||
        worker[i] := IF Quiet(i) THEN "queued" ELSE worker[i];
    };
}
}

process (Save = "Capture") {
Capture: while (TRUE) {
    with (i \in Windows) {
        await worker[i] = "queued";
        captured[i] := latest[i] || worker[i] := "writing";
    };
}
}

\* The store actor serializes these transactions with removal. The
\* acknowledged parent cannot change during this editor's own write.
process (Store = "Write") {
Write: while (TRUE) {
    with (i \in Windows) {
        await worker[i] = "writing";
        either {
            tips := (IF Policy = "ReplaceSiblings" THEN {}
                     ELSE tips \ {Token(i, saved[i])}) \cup {Token(i, captured[i])}
            || worker[i] := "committed";
        } or {
            worker[i] := "rejected";
        };
    };
}
}

\* A successful return and capture of a newer edit occur in the same
\* main-actor turn, before the save loop suspends again.
process (ResumeSave = "Return") {
Return: while (TRUE) {
    with (i \in Windows) {
        await worker[i] \in {"committed", "rejected"};
        if (worker[i] = "rejected") {
            worker[i] := "failed";
        } else {
            saved[i] := IF Policy = "WrongAcknowledgment" THEN latest[i] ELSE captured[i]
            || late[i] := late[i] \/ latest[i] # captured[i]
            || worker[i] := IF latest[i] = captured[i] \/ Policy = "WrongAcknowledgment"
                            THEN "idle" ELSE "writing"
            || captured[i] := latest[i];
        };
    };
}
}

process (TryAgain = "Retry") {
Retry: while (TRUE) {
    with (i \in Windows) {
        await Editing(i) /\ worker[i] = "failed";
        worker[i] := "queued";
    };
}
}

process (Hide = "Park") {
Park: while (TRUE) {
    with (i \in Windows) {
        await Editing(i) /\ Pending(i);
        owner[i] := "parked";
    };
}
}

process (RecoverEditor = "Recover") {
Recover: while (TRUE) {
    with (i \in Windows) {
        await InPanel(i) /\ owner[i] = "parked";
        owner[i] := "front";
    };
}
}

process (DiscardFailure = "DiscardFailed") {
DiscardFailed: while (TRUE) {
    with (i \in Windows) {
        await Editing(i) /\ worker[i] = "failed" /\ Policy # "Legacy";
        owner[i] := "gone" || abandoned[i] := latest[i];
    };
}
}

\* One confirmed removal of a saved child per window. Editing can
\* continue before either the physical delete or the completion callback.
process (Confirm = "DiscardSaved") {
DiscardSaved: while (TRUE) {
    with (i \in Windows) {
        await Editing(i) /\ latest[i] = saved[i] /\ latest[i] > 0
              /\ removal[i] = "none";
        removal[i] := "requested" || requested[i] := saved[i];
    };
}
}

process (StoreDelete = "Remove") {
Remove: while (TRUE) {
    with (i \in Windows) {
        await removal[i] = "requested";
        either {
            tips := tips \ {Token(i, requested[i])} || removal[i] := "committed";
        } or {
            removal[i] := "rejected";
        };
    };
}
}

process (ResumeDelete = "RemovedCallback") {
RemovedCallback: while (TRUE) {
    with (i \in Windows) {
        await removal[i] \in {"committed", "rejected"};
        if (removal[i] = "committed") {
            if (latest[i] = requested[i] \/ Policy = "WrongDiscard") {
                owner[i] := "gone";
            };
            removal[i] := "done";
        } else {
            removal[i] := "none";
        };
    };
}
}

\* One clean destination above the editor is enough to separate the
\* navigation path from the panel that last registered with the card.
process (FirstAppearance = "Register") {
Register: while (TRUE) {
    with (i \in Windows) {
        await mountedUnder[i] = 0 /\ page[i] > 0;
        mountedUnder[i] := page[i] ||
        panel[i] := IF page[i] = 1 THEN "editor" ELSE "cover";
    };
}
}

process (Push = "Cover") {
Cover: while (TRUE) {
    with (i \in Windows) {
        await page[i] = 1 /\ owner[i] # "gone"
              /\ (panel[i] = "editor" \/ mountedUnder[i] = 0);
        page[i] := CoverID(i) ||
        toolbar[i] := IF toolbar[i] = 2 THEN 2 ELSE CoverID(i) ||
        panel[i] := "cover";
    };
}
}

\* SwiftUI can rebuild Back independently of the visibility callbacks.
process (Refresh = "Render") {
Render: while (TRUE) {
    with (i \in Windows) {
        await page[i] > 0 /\ toolbar[i] # page[i];
        toolbar[i] := page[i];
    };
}
}

process (Unbind = "Disappear") {
Disappear: while (TRUE) {
    with (i \in Windows) {
        await page[i] = 1 /\ panel[i] = "cover";
        panel[i] := "absent";
    };
}
}

process (Bind = "Appear") {
Appear: while (TRUE) {
    with (i \in Windows) {
        await page[i] = 1 /\ mountedUnder[i] # 0 /\ panel[i] # "editor";
        panel[i] := "editor";
    };
}
}

process (Pop = "Back") {
Back: while (TRUE) {
    with (i \in Windows) {
        await page[i] > 0 /\ (~GuardsPath \/ toolbar[i] = page[i]);
        if (Policy # "Legacy" /\ InPanel(i)) {
            owner[i] := "front";
        } else {
            await ~GuardsOwner \/ ~RegisteredHere(i);
            if (page[i] > 1) {
                page[i] := 1;
            } else {
                owner[i] := "gone" || page[i] := 0 || panel[i] := "absent";
            };
        };
    };
}
}

process (Exit = "Close") {
Close: while (TRUE) {
    with (i \in Windows) {
        await page[i] > 0;
        if (Policy \in {"Legacy", "CloseBypass"} \/ ~Pending(i)) {
            owner[i] := "gone" || page[i] := 0 || panel[i] := "absent";
        } else {
            if (InPanel(i)) {
                owner[i] := "front" ||
                recovered[i] := recovered[i] \/
                    (late[i] /\ worker[i] = "failed" /\ owner[i] = "parked");
            };
        };
    };
}
}

process (Finished = "Rest") {
Rest: while (TRUE) {
    await \A i \in Windows : page[i] = 0 /\ Quiet(i)
                                 /\ removal[i] \in {"none", "done"};
}
}
} *)

TypeOK ==
    /\ owner \in [Windows -> Owners]
    /\ page \in [Windows -> 0..3] /\ toolbar \in [Windows -> 1..3]
    /\ mountedUnder \in [Windows -> 0..2]
    /\ panel \in [Windows -> Panels]
    /\ latest \in [Windows -> Versions] /\ saved \in [Windows -> Versions]
    /\ captured \in [Windows -> Versions] /\ worker \in [Windows -> Workers]
    /\ tips \subseteq 0..(WindowCount * Limit)
    /\ requested \in [Windows -> Versions] /\ removal \in [Windows -> Removing]
    /\ abandoned \in [Windows -> Versions]
    /\ late \in [Windows -> BOOLEAN] /\ recovered \in [Windows -> BOOLEAN]

\* An editor may lose its final in-memory owner only when that exact
\* edit is durable, or the user explicitly discarded it.
NoLostText ==
    \A i \in Windows :
        (owner[i] = "gone" /\ latest[i] > 0 /\ Quiet(i))
        => (Token(i, latest[i]) \in tips \/ abandoned[i] = latest[i] \/ Removed(i, latest[i]))

NoUnfinishedExit == \A i \in Windows : owner[i] = "gone" => Quiet(i)

\* A child replaces only its own parent, including when a sibling writes
\* between a store commit and the editor observing the result.
LastCommit(i) == IF worker[i] = "committed" THEN captured[i] ELSE saved[i]
CommittedChildrenRemain ==
    \A i \in Windows :
        (LastCommit(i) > 0 /\ ~Removed(i, LastCommit(i))) => Token(i, LastCommit(i)) \in tips

\* The owner check must never trap a failed draft behind another page.
FailedBehindCover(i) ==
    /\ page[i] > 1 /\ toolbar[i] = page[i]
    /\ Pending(i) /\ worker[i] = "failed"

BackCanReachEditor ==
    \A i \in Windows : FailedBehindCover(i) => ~(GuardsOwner /\ RegisteredHere(i))

NoLateRegistrationWitness ==
    ~(\E i \in Windows : mountedUnder[i] = 2 /\ page[i] = 3 /\ FailedBehindCover(i))

NoRecoveryWitness ==
    ~(\E i \in Windows : recovered[i] /\ page[i] = 0 /\ latest[i] = Limit
        /\ Token(i, latest[i]) \in tips)

NoDiscardWitness ==
    ~(\A i \in Windows : abandoned[i] = 2 /\ saved[i] = 1
        /\ Token(i, 1) \in tips /\ page[i] = 0)
====
