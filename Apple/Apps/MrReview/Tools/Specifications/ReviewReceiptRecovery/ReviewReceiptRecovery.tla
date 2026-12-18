---- MODULE ReviewReceiptRecovery ----
EXTENDS Naturals

CONSTANTS Count, Limit, Policy
ASSUME /\ Count \in 1..3 /\ Limit \in 2..4
       /\ Policy \in {"Freeze", "Replace", "Accumulate"}
Versions == 1..Count

(* --algorithm Recovery {
variables
    attempts = 0,
    phase = "idle",
    matching = {},
    submitted = FALSE,
    confirmed = {},
    drafts = Versions,
    \* Independent test oracle and reachability witnesses.
    proved = {},
    allAtOnce = FALSE,
    failedRead = FALSE,
    failedSave = FALSE;

define {
    Held == ~submitted \/ confirmed # Versions
    NextEvidence ==
        IF Policy = "Freeze" /\ submitted THEN confirmed
        ELSE IF Policy = "Replace" THEN matching
        ELSE confirmed \cup matching
}

\* One operation in the serialized PR lane. The external review has
\* finished. Its known comment identities are pinned throughout.
process (Mini = "mini") {
Turn:
    while (TRUE) {
        either {
            \* Begin the first read or a requested recheck.
            await phase = "idle" /\ attempts < Limit;
            attempts := attempts + 1 || phase := "reading";
        } or {
            \* Complete feedback. Any subset can satisfy exact verification.
            await phase = "reading";
            with (matches \in SUBSET Versions) {
                matching := matches || phase := "saving";
            };
        } or {
            \* A failed read or interruption before obtaining feedback.
            await phase = "reading";
            failedRead := failedRead \/ Held || phase := "idle";
        } or {
            \* Failed local save or interruption before the durable commit.
            await phase = "saving";
            failedSave := failedSave \/ Held || matching := {} || phase := "idle";
        } or {
            \* Reconcile the full response and atomically save the journal.
            await phase = "saving";
            submitted := TRUE ||
            confirmed := NextEvidence ||
            drafts := drafts \ NextEvidence ||
            proved := proved \cup matching ||
            allAtOnce := allAtOnce \/ matching = Versions ||
            matching := {} ||
            phase := "idle";
        } or {
            \* No further rechecks are offered within this finite run.
            await phase = "idle" /\ attempts = Limit;
            skip;
        };
    }
}
} *)

TypeOK ==
    /\ attempts \in 0..Limit /\ phase \in {"idle", "reading", "saving"}
    /\ matching \in SUBSET Versions /\ submitted \in BOOLEAN
    /\ confirmed \in SUBSET Versions /\ drafts \in SUBSET Versions
    /\ proved \in SUBSET Versions /\ allAtOnce \in BOOLEAN
    /\ failedRead \in BOOLEAN /\ failedSave \in BOOLEAN

OnlyProvenVersionsRetire == (Versions \ drafts) \subseteq proved
NoInventedReceipts == confirmed \subseteq proved
AllEvidenceKept == proved \subseteq confirmed
CompleteEvidenceReleasesHold == proved = Versions => (~Held /\ drafts = {})
NoSplitRead == ~(Count = 2 /\ attempts = 2 /\ ~allAtOnce /\ proved = Versions)
NoRecoveryAfterFailures == ~(failedRead /\ failedSave /\ ~Held)

====
