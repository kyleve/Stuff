---- MODULE CompatibilityHandoff ----
EXTENDS Integers, FiniteSets

CONSTANTS Implementation, MaxAttempts
ASSUME /\ Implementation \in {"isolated", "earlyMirror", "sharedMirror", "purge",
                              "staleLookup", "noDrain", "generationOnly", "ignoreReset", "doubleApply",
                              "receiptExtension", "receiptRestart", "failedRestart"}
       /\ MaxAttempts \in 1..2

Attempts == 1..MaxAttempts
Accounts == {"A", "B"}
Queues == {"GPS", "backup"}
Stages == {"unused", "lookup", "version", "matched", "opening", "ready", "queued",
           "returning", "done"}

(* --algorithm Handoff {
variables trial \in {"transfer", "withdrawal"}, life = "running",
          switches = 0, notified = FALSE, cutoff = "valid",
          attempts = 0, current = 0, owners = {0},
          captured = [i \in Attempts |-> "none"],
          stage = [i \in Attempts |-> "unused"],
          queued = Queues, effects = 0, lost = FALSE, foreign = FALSE,
          stale = FALSE, wrongQueue = FALSE, lateLookup = FALSE, quarantined = FALSE,
          lateEffect = FALSE, rejectedRemoval = FALSE,
          remote = 6, withdrawn = "none", fence = FALSE, write = "idle",
          receipt = "verified", extensionChecked = FALSE, restartChecked = FALSE;

define {
    Account == IF switches = 1 THEN "B" ELSE "A"
    Alive == life # "dead"
    Transfer == trial = "transfer"
    Withdrawal == trial = "withdrawal"
    Early(i) == Implementation = "earlyMirror" /\ stage[i] = "lookup"
    Mirror == Implementation \in {"earlyMirror", "sharedMirror", "purge"}
    MayOpen(i) == current = i /\ (stage[i] = "matched" \/ Early(i))
    RetireLocal == notified \/ withdrawn # "none" \/ (current # 0 /\ MayOpen(current))
    Obsolete == {i \in owners : IF i = 0 THEN RetireLocal
                               ELSE i # current /\ stage[i] # "opening"}
    TrustLateA(i) == Implementation = "staleLookup" /\ captured[i] = "A" /\
                     current # 0 /\ captured[current] = "B" /\ stage[current] = "ready"
}

\* A physical switch need not be observed. A lookup can still return the
\* result it captured before the switch. Notification and cancellation are
\* distinct from completion of an already queued effect.
process (Environment = "environment") {
SwitchAccount:
    while (TRUE) {
        await switches < 2;
        switches := switches + 1;
    }
}

process (Observer = "observer") {
ObserveSwitch:
    while (TRUE) {
        await Transfer /\ Alive /\ Account = "B" /\ ~notified;
        notified := TRUE || current := 0;
    }
}

process (Policy = "policy") {
RetireAuthorOrGeneration:
    while (TRUE) {
        await Transfer /\ cutoff = "valid";
        with (reason \in {"reset", "removed"}) { cutoff := reason; };
    }
}

process (Probe = "probe") {
BeginLookup:
    while (TRUE) {
        await Transfer /\ Alive /\ current = 0 /\ attempts < MaxAttempts;
        attempts := attempts + 1 || current := attempts + 1 ||
        stage[attempts + 1] := "lookup" || captured[attempts + 1] := Account;
    }
}

process (Cancel = "cancel") {
CancelAttempt:
    while (TRUE) {
        await Transfer /\ Alive /\ current # 0;
        current := 0;
    }
}

process (Identity \in {<<"identity", i>> : i \in Attempts}) {
IdentityReturns:
    while (TRUE) {
        with (i = self[2]) {
            await stage[i] = "lookup";
            if (i # current /\ ~TrustLateA(i)) {
                stage[i] := "done" ||
                lateLookup := lateLookup \/ (captured[i] = "A" /\ current # 0 /\
                    captured[current] = "B" /\ stage[current] \in {"ready", "done"});
            } else {
                either {
                    stage[i] := "version";
                } or {
                    stage[i] := "done" || current := IF i = current THEN 0 ELSE current;
                };
            };
        };
    }
}

process (Validation \in {<<"validation", i>> : i \in Attempts}) {
VersionReturns:
    while (TRUE) {
        with (i = self[2]) {
            await stage[i] = "version";
            if (i = current \/ TrustLateA(i)) {
                stage[i] := "matched" || current := i || stale := i # current;
            } else {
                stage[i] := "done";
            };
        };
    }
}

\* Zero is the original offline store. A cancelled task can outlive its
\* retired scope, but cannot install it or publish under the next grant.
process (Drain = "drain") {
ReleaseOwner:
    while (TRUE) {
        await Obsolete # {};
        with (i \in Obsolete) { owners := owners \ {i}; };
    }
}

process (Opening \in {<<"opening", i>> : i \in Attempts}) {
OpenStore:
    while (TRUE) {
        with (i = self[2]) {
            await MayOpen(i) /\ (owners = {} \/ Implementation = "noDrain");
            if (Mirror /\ ~Early(i) /\ (captured[i] # "A" \/ Account # "A")) {
                stage[i] := "done" || current := 0;
            } else {
                owners := owners \cup {i} ||
                stage[i] := IF Mirror THEN "queued" ELSE "opening";
            };
        };
    }
}

process (Opened \in {<<"opened", i>> : i \in Attempts}) {
OpenReturns:
    while (TRUE) {
        with (i = self[2]) {
            await stage[i] = "opening";
            stage[i] := IF i = current THEN "ready" ELSE "done";
        };
    }
}

process (Recovery = "recovery") {
ResumeWork:
    while (TRUE) {
        await current # 0 /\ stage[current] = "ready" /\ queued # {} /\ cutoff = "valid";
        if (captured[current] = "A" \/
            (Implementation = "generationOnly" /\ life = "relaunched")) {
            with (q \in queued) {
                queued := queued \ {q} || wrongQueue := captured[current] # "A";
            };
        } else {
            quarantined := life = "relaunched" /\ Account = "B";
        };
    }
}

process (Submission = "submission") {
QueueExport:
    while (TRUE) {
        await current # 0 /\ stage[current] = "ready" /\ captured[current] = "A" /\
              cutoff = "valid";
        stage[current] := "queued";
    }
}

\* The transport may still run after cancellation or process death.
\* The candidate must reject a changed destination or invalid origin at
\* the physical effect, and deduplicate a replay of the same edit ID.
process (Transport \in {<<"transport", i>> : i \in Attempts}) {
PhysicalTransfer:
    while (TRUE) {
        with (i = self[2]) {
            await stage[i] = "queued";
            stage[i] := "returning";
            if (Mirror /\ Account # "A") {
                if (Implementation = "purge") {
                    lost := effects = 0;
                } else {
                    foreign := TRUE;
                };
            } else {
                if (Account = "A" /\ (cutoff = "valid" \/ Implementation = "ignoreReset")) {
                    effects := IF Implementation = "doubleApply" THEN effects + 1 ELSE 1 ||
                    stale := cutoff # "valid" || lateEffect := lateEffect \/ i # current;
                } else {
                    rejectedRemoval := rejectedRemoval \/ (Account = "A" /\ cutoff = "removed");
                };
            };
        };
    }
}

process (Callback \in {<<"callback", i>> : i \in Attempts}) {
TransferReturns:
    while (TRUE) {
        with (i = self[2]) {
            await stage[i] = "returning";
            stage[i] := "done";
        };
    }
}

process (Publisher = "publisher") {
RaiseRequirement:
    while (TRUE) {
        await Withdrawal /\ remote = 6;
        remote := 7;
    }
}

\* The second trial isolates what a different process can learn. Only the
\* hypothetical fenced design supplies an independent durable withdrawal at
\* the same instant the app learns it. The old receipt is still on disk.
process (Lockout = "lockout") {
LearnBlock:
    while (TRUE) {
        await Withdrawal /\ life = "running" /\ withdrawn = "none";
        with (reason \in {"switch", "restricted", "upgrade"}) {
            await (reason # "switch" \/ Account = "B") /\ (reason # "upgrade" \/ remote = 7);
            withdrawn := reason || write := "pending" ||
            fence := Implementation \notin {"receiptExtension", "receiptRestart", "failedRestart"};
        };
    }
}

process (Persistence = "persistence") {
SaveBlockedReceipt:
    while (TRUE) {
        await write = "pending" /\ life = "running";
        either {
            receipt := "blocked" || write := "saved";
        } or {
            write := "failed";
        };
    }
}

process (Extension = "extension") {
ReadExtensionGrant:
    while (TRUE) {
        await withdrawn # "none" /\ ~extensionChecked /\
              Implementation \notin {"receiptRestart", "failedRestart"};
        extensionChecked := TRUE || stale := receipt = "verified" /\ ~fence;
    }
}

process (Death = "death") {
Terminate:
    while (TRUE) {
        await life = "running" /\ (Transfer \/ withdrawn # "none") /\
              (Implementation # "failedRestart" \/ write = "failed");
        life := "dead" || current := 0 || owners := {} ||
        stage := [i \in Attempts |-> IF stage[i] \in {"queued", "returning", "unused"}
                                    THEN stage[i] ELSE "done"];
    }
}

process (Launch = "launch") {
Restart:
    while (TRUE) {
        await life = "dead";
        life := "relaunched";
    }
}

process (Offline = "offline") {
UseOfflineGrant:
    while (TRUE) {
        await life = "relaunched" /\ withdrawn # "none" /\ ~restartChecked;
        restartChecked := TRUE || stale := receipt = "verified" /\ ~fence;
    }
}

process (Idle = "idle") {
Park:
    while (TRUE) {
        await Obsolete = {} /\ (write # "pending" \/ life # "running") /\
              (\A i \in Attempts : stage[i] \in {"unused", "ready", "done"} \/
                    (stage[i] = "matched" /\ current # i));
        skip;
    }
}
} *)

TypeOK ==
    /\ trial \in {"transfer", "withdrawal"} /\ life \in {"running", "dead", "relaunched"}
    /\ switches \in 0..2 /\ cutoff \in {"valid", "reset", "removed"}
    /\ attempts \in 0..MaxAttempts /\ current \in 0..attempts /\ owners \subseteq 0..attempts
    /\ captured \in [Attempts -> Accounts \cup {"none"}] /\ stage \in [Attempts -> Stages]
    /\ queued \subseteq Queues /\ effects \in 0..MaxAttempts
    /\ remote \in 6..7 /\ withdrawn \in {"none", "switch", "restricted", "upgrade"}
    /\ write \in {"idle", "pending", "failed", "saved"} /\ receipt \in {"verified", "blocked"}
    /\ {notified, lost, foreign, stale, wrongQueue, lateLookup, quarantined, lateEffect,
        rejectedRemoval, fence, extensionChecked, restartChecked} \subseteq BOOLEAN

NoForeignTransfer == ~foreign /\ ~wrongQueue
NoRetiredAccess == ~stale
OneOwner == Cardinality(owners) <= 1
KeepEdit == ~lost
AtMostOnce == effects <= 1

NeverRejectedLateA == ~lateLookup
NeverReturnedToA == ~(life = "relaunched" /\ switches = 2 /\ quarantined /\
                      queued = {} /\ effects = 1)
NeverDeliveredLate == ~lateEffect
NeverRejectedRemoval == ~rejectedRemoval
NeverBlockedAfterFailure == ~(extensionChecked /\ restartChecked /\ write = "failed" /\
                             withdrawn = "upgrade" /\ receipt = "verified")
====
