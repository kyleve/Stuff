---- MODULE CloudSyncKitCommitVisibility ----
EXTENDS Integers

CONSTANTS Moves, Implementation
ASSUME /\ Moves \in {1, 2}
       /\ Implementation \in {"candidate", "immediate", "earlyAck", "repeat"}

IDs == 1..Moves
Fields == {"departure", "arrival"}
Pair(m) == [f \in Fields |-> m]
Members(m) == {<<m, f>> : f \in Fields}
Attempt(m, n) == {<<edit, n>> : edit \in Members(m)}
Identities(messages) == {msg[1] : msg \in messages}

\* Move 2 observed and supersedes BOTH edits of move 1. Each survivor
\* imposes its own group requirements, even when covering an older edit.
Covered(rows) ==
    \A f \in Fields : \A required \in Members(rows[f]) :
        rows[required[2]] >= required[1]

(* --algorithm CommitVisibility {
variables saved = 0,
          pending = {},
          sent = {},
          wire = {},
          retry = "none",
          inbox = {},
          staged = {},
          supplied = {},
          checkDue = FALSE,
          prepared = Pair(0),
          durable = Pair(0),
          effects = [m \in IDs |-> 0],
          notifyDue = FALSE,
          visible = Pair(0),
          acknowledged = {},
          restart = "none";

define {
    Processed == inbox = {} /\ ~checkDue /\ prepared = Pair(0) /\ ~notifyDue

    \* Keep older staged candidates available. A partial second move need
    \* not prevent the first complete one from being applied.
    Available(rows) ==
        /\ \E f \in Fields : <<rows[f], f>> \in staged
        /\ \A f \in Fields : rows[f] = durable[f] \/ <<rows[f], f>> \in staged

    Ready == {rows \in [Fields -> IDs] : Available(rows) /\ Covered(rows)}
}

process (Save = "Save") {
SaveStep:
    while (TRUE) {
        await saved < Moves;
        saved := saved + 1 ||
        pending := pending \cup {saved + 1};
    }
}

process (Combine = "Combine") {
CombineStep:
    while (TRUE) {
        await pending = {1, 2};
        pending := {2};
    }
}

process (Upload = "Upload") {
UploadStep:
    while (TRUE) {
        with (m \in pending \ sent) {
            sent := sent \cup {m} ||
            wire := wire \cup Attempt(m, 1);
        };
    }
}

process (Retry = "Retry") {
RetryStep:
    while (TRUE) {
        await retry = "none";
        with (m \in pending \cap sent) {
            wire := wire \cup Attempt(m, 2) ||
            retry := IF restart = "awaitingAck" THEN "afterRecovery" ELSE "other";
        };
    }
}

process (Receive = "Receive") {
ReceiveStep:
    while (TRUE) {
        with (msg \in wire) {
            wire := wire \ {msg} ||
            inbox := inbox \cup {msg};
            if (Implementation = "immediate") {
                visible[msg[1][2]] := msg[1][1];
            };
        };
    }
}

process (Stage = "Stage") {
StageStep:
    while (TRUE) {
        with (msg \in inbox, edit = msg[1]) {
            inbox := inbox \ {msg} ||
            supplied := supplied \cup {edit} ||
            checkDue := TRUE ||
            prepared := Pair(0);
            if (edit[1] > durable[edit[2]] \/ Implementation = "repeat") {
                staged := staged \cup {edit};
            };
        };
    }
}

process (CheckCoverage = "CheckCoverage") {
CheckCoverageStep:
    while (TRUE) {
        await checkDue;
        checkDue := FALSE;
        if (Ready # {}) {
            with (rows \in Ready) {
                prepared := rows;
            };
        };
    }
}

process (Apply = "Apply") {
ApplyStep:
    while (TRUE) {
        await prepared # Pair(0);
        durable := prepared ||
        effects[prepared["departure"]] := effects[prepared["departure"]] + 1 ||
        staged := {edit \in staged : edit[1] > prepared[edit[2]]} ||
        checkDue := TRUE ||
        notifyDue := TRUE ||
        prepared := Pair(0);
    }
}

process (Acknowledge = "Acknowledge") {
AcknowledgeStep:
    while (TRUE) {
        with (m \in sent \ acknowledged) {
            await (\A f \in Fields : durable[f] >= m)
                  \/ (Implementation = "earlyAck" /\ Members(m) \subseteq Identities(inbox));
            acknowledged := acknowledged \cup {m} ||
            pending := pending \ {m};
        };
    }
}

process (Notify = "Notify") {
NotifyStep:
    while (TRUE) {
        await notifyDue;
        visible := durable ||
        notifyDue := FALSE;
    }
}

process (Restart = "Restart") {
RestartStep:
    while (TRUE) {
        await restart = "none";
        restart := CASE staged # {} /\ staged \subseteq Members(1) /\
                        staged # Members(1) -> "partialFirst"
                     [] durable = Pair(Moves) /\ Moves \in pending -> "awaitingAck"
                     [] OTHER -> "other" ||
        inbox := {} ||
        checkDue := staged # {} ||
        prepared := Pair(0) ||
        notifyDue := FALSE ||
        visible := durable;
    }
}

process (WaitForNetwork = "WaitForNetwork") {
WaitForNetworkStep:
    while (TRUE) {
        await saved = Moves /\ pending \subseteq sent /\ wire = {} /\ Processed;
        skip;
    }
}
} *)

Rows == [Fields -> 0..Moves]
Edits == IDs \X Fields
Messages == Edits \X {1, 2}
TypeOK ==
    /\ saved \in 0..Moves
    /\ pending \subseteq IDs
    /\ sent \subseteq IDs
    /\ wire \subseteq Messages
    /\ retry \in {"none", "afterRecovery", "other"}
    /\ inbox \subseteq Messages
    /\ staged \subseteq Edits
    /\ supplied \subseteq Edits
    /\ checkDue \in BOOLEAN
    /\ prepared \in Rows
    /\ durable \in Rows
    /\ effects \in [IDs -> Nat]
    /\ notifyDue \in BOOLEAN
    /\ visible \in Rows
    /\ acknowledged \subseteq IDs
    /\ restart \in {"none", "partialFirst", "awaitingAck", "other"}

CompletePairs ==
    /\ visible["departure"] = visible["arrival"]
    /\ durable["departure"] = durable["arrival"]

CommittedPublication ==
    /\ \A f \in Fields : visible[f] <= durable[f] /\ durable[f] <= saved
    /\ \A m \in IDs : effects[m] > 0 => durable["departure"] >= m
    /\ \A m \in IDs : visible = Pair(m) \/ durable = Pair(m) => effects[m] > 0

NoDuplicateEffect == \A m \in IDs : effects[m] <= 1

\* Losing the volatile envelope must not erase the only evidence of an
\* acknowledged edit. The early-ack control first fails at the interruption.
AcknowledgementsSurvive ==
    \A m \in acknowledged : \A f \in Fields :
        durable[f] >= m \/ <<m, f>> \in (staged \cup Identities(inbox))

LatestAccountedFor ==
    saved > 0 => saved \in (pending \cup acknowledged)

LatestWhenProcessed ==
    \A m \in IDs : (Members(m) \subseteq supplied /\ Processed) =>
        \E applied \in m..Moves :
            durable = Pair(applied) /\ visible = durable /\ effects[applied] = 1

NoSkipAfterPartialRestart ==
    ~(restart = "partialFirst" /\ effects[1] = 0 /\ effects[2] = 1 /\
      visible = Pair(2) /\ Processed /\ acknowledged = {1, 2} /\
      Members(1) \cap Identities(wire) # {} /\ retry = "none")

NoSettledRetry ==
    ~(sent = {2} /\ retry = "afterRecovery" /\ pending = {} /\
      acknowledged = {2} /\ visible = Pair(2) /\ Processed /\ wire = {})

NoIntermediatePublication ==
    ~(visible = Pair(1) /\ Processed /\ staged # {} /\
      staged \subseteq Members(2) /\ effects[2] = 0)

NoMixedStaging ==
    ~(restart = "partialFirst" /\ staged = {<<1, "departure">>, <<2, "arrival">>} /\
      Processed /\ visible = Pair(0) /\ durable = Pair(0))

====
