---- MODULE DiscussionWithdrawal ----
EXTENDS Naturals, Sequences

CONSTANTS Count, Passes, Policy
ASSUME /\ Count \in 2..3 /\ Passes \in 1..2
       /\ Policy \in {"Mixed", "Eligible"}

Operations == 1..Count
Outboxes == [Operations -> {"Ready", "Refused", "Withdrawn", "Saved"}]
Initial == [i \in Operations |-> IF i = 1 THEN "Ready" ELSE "Refused"]
Capture(q) == {i \in Operations : q[i] = "Ready" \/ (Policy = "Mixed" /\ q[i] = "Refused")}
First(ids, q) ==
    LET eligible == {i \in ids : Policy = "Eligible" \/ q[i] # "Refused"}
    IN IF eligible = {} THEN 0 ELSE CHOOSE i \in eligible : \A j \in eligible : i <= j

(* --algorithm Withdrawal {
variables
    snapshots = <<Initial>>, published = 1, callback = 0,
    pass = 0, remaining = {}, active = 0, phase = "Idle",
    withdrewDuringSend = FALSE, interrupted = FALSE;

define {
    Stored == snapshots[Len(snapshots)]
    Visible == snapshots[published]
    Latest == IF published > callback THEN published ELSE callback
}

\* A pass takes its first send without yielding. After the delivery callback,
\* skipping refused entries and starting the next request also take one turn.
macro Dispatch(ids, q) {
    with (next = First(ids, q)) {
        active := next ||
        remaining := IF next = 0 THEN {} ELSE {j \in ids : j > next} ||
        phase := IF next = 0 THEN "Idle" ELSE "Sending";
    };
}

process (Drain = "drain") {
BeginPass:
    while (TRUE) {
        await pass < Passes;
        pass := pass + 1;
        Dispatch(Capture(Visible), Visible);
        if (active = 0) { goto StopPass; };
    Response:
        either {
            phase := "Saved";
        } or {
            phase := "Refused";
        } or {
            \* A lost request, reply or cancelled wait leaves the operation queued.
            interrupted := TRUE;
            goto StopPass;
        };
    Commit:
        either {
            snapshots := Append(snapshots, [Stored EXCEPT ![active] = phase]) ||
            callback := Len(snapshots) + 1 ||
            phase := "Publishing";
        } or {
            \* Failed local transaction. No receipt or refusal is durable.
            goto StopPass;
        };
    PublishDelivery:
        Dispatch(remaining, snapshots[Latest]);
        published := Latest || callback := 0;
        if (active # 0) { goto Response; };
    StopPass:
        phase := "Idle" || active := 0 || remaining := {};
    }
}

process (Owner = "owner") {
Edit:
    while (TRUE) {
        with (i \in Operations, choice \in {"Ready", "Withdrawn"}) {
            await Visible[i] = "Refused" /\ Stored[i] = "Refused";
            snapshots := Append(snapshots, [Stored EXCEPT ![i] = choice]) ||
            withdrewDuringSend := (withdrewDuringSend \/
                (active = 1 /\ phase = "Sending" /\ i = 2 /\ choice = "Withdrawn"));
        };
    }
}

process (EditorCallbacks = "callbacks") {
PublishEdit:
    while (TRUE) {
        \* A later edit may publish first and supersede earlier callbacks.
        with (index \in (published + 1)..Len(snapshots)) {
            await index # callback;
            published := index;
        };
    }
}

process (Finished = "finished") {
Rest:
    while (TRUE) {
        await phase = "Idle" /\ pass = Passes /\ published = Len(snapshots);
    }
}
} *)

TypeOK ==
    /\ snapshots \in Seq(Outboxes) /\ published \in 1..Len(snapshots)
    /\ callback \in 0..Len(snapshots) /\ pass \in 0..Passes
    /\ remaining \in SUBSET Operations /\ active \in 0..Count
    /\ phase \in {"Idle", "Sending", "Saved", "Refused", "Publishing"}
    /\ withdrewDuringSend \in BOOLEAN /\ interrupted \in BOOLEAN
NoDispatchAfterWithdrawal == phase = "Sending" => Stored[active] # "Withdrawn"
OnlyReadySends == phase = "Sending" => Stored[active] = "Ready"
NoWithdrawalWitness ==
    ~(withdrewDuringSend /\ phase = "Idle" /\ Visible[1] = "Saved" /\ Visible[2] = "Withdrawn")
NoRetryWitness ==
    ~(interrupted /\ phase = "Idle" /\ Visible[1] = "Saved" /\ Visible[2] = "Saved")
====
