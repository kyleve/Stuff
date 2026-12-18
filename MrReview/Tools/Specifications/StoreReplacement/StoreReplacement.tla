---- MODULE StoreReplacement ----
EXTENDS Integers, FiniteSets

CONSTANTS Replacements, CheckUpload, CheckPrevious, ReusePending
ASSUME /\ Replacements \in 1..2
       /\ CheckUpload \in BOOLEAN
       /\ CheckPrevious \in BOOLEAN
       /\ ReusePending \in BOOLEAN

Devices == 1..(Replacements + 1)
Stores == 1..2
Stages == {"empty", "uploading", "busy", "done"}

(* --algorithm StoreReplacementAlgorithm {
variables
    \* The grant is constant. These are the mini's durable identities.
    service = 1, accepted = 1,
    \* The phone can be offline. Its saved identities and pending transition
    \* survive relaunch. Integers stand for fresh UUIDs, never wire counters.
    known = 1, pending = 0, issued = 1, observed = 1, ready = TRUE,
    \* Messages stay available for delayed or duplicate delivery.
    sent = {}, replies = {},
    lost = FALSE, repeated = FALSE, recovered = FALSE,
    stage = "empty", uploadDevice = 1, uploadStore = 1,
    staleEffect = FALSE, rolledBack = FALSE, committed = FALSE;

process (System = "system") {
Turn:
    while (TRUE) {
        either {
            \* Replace local storage, including a second reset with a lost ACK.
            await pending # 0 \/ issued < Replacements + 1;
            if (pending = 0 \/ (~ReusePending /\ issued < Replacements + 1)) {
                pending := issued + 1 || issued := issued + 1;
            };
            repeated := repeated \/ lost || ready := FALSE;
        } or {
            \* Send the exact transition preserved outside disposable storage.
            await pending # 0;
            sent := sent \cup {<<known, pending>>};
        } or {
            \* Mini accepts the predecessor or recognizes an exact retry.
            \* A dispatch in progress holds its generation until it finishes.
            with (m \in sent) {
                await stage # "busy" /\
                    (~CheckPrevious \/ accepted = m[1] \/ accepted = m[2]);
                rolledBack := rolledBack \/ m[2] < accepted ||
                accepted := m[2] || replies := replies \cup {m};
            };
        } or {
            \* An interruption can lose the only acknowledgement.
            await pending # 0 /\ <<known, pending>> \in replies;
            replies := replies \ {<<known, pending>>} || lost := TRUE;
        } or {
            \* A delayed acknowledgement can only finish its own transition.
            await pending # 0 /\ <<known, pending>> \in replies;
            known := pending || pending := 0 || recovered := recovered \/ repeated;
        } or {
            \* Complete a fresh authorized snapshot. The check can fail if
            \* another replacement wins. An ordinary restart changes no IDs.
            await pending = 0 /\ known = accepted;
            observed := service || ready := TRUE;
        } or {
            \* Stopped-service reset. A network upload can arrive after restart.
            await service = 1 /\ stage # "busy";
            service := 2;
        } or {
            \* The original operation keeps its identities across retries.
            await stage = "empty" /\ pending = 0 /\ ready;
            uploadDevice := known || uploadStore := observed || stage := "uploading";
        } or {
            await stage = "uploading";
            if (~CheckUpload \/ (uploadDevice = accepted /\ uploadStore = service)) {
                stage := "busy";
            } else {
                stage := "done";
            };
        } or {
            await stage = "busy";
            staleEffect := uploadDevice # accepted \/ uploadStore # service ||
            committed := TRUE || stage := "done";
        } or {
            \* Terminal or offline wait. No assumption of eventual delivery.
            await stage # "busy" /\ pending = 0 /\ ready;
        };
    }
}
} *)

TypeOK ==
    /\ service \in Stores /\ observed \in Stores /\ uploadStore \in Stores
    /\ accepted \in Devices /\ known \in Devices /\ issued \in Devices
    /\ pending \in Devices \cup {0} /\ uploadDevice \in Devices
    /\ sent \subseteq Devices \X Devices /\ replies \subseteq sent
    /\ stage \in Stages
    /\ \A b \in {ready, lost, repeated, recovered, staleEffect, rolledBack, committed} : b \in BOOLEAN

NoStaleEffect == ~staleEffect
NoRollback == ~rolledBack
CanResume == accepted = known \/ accepted = pending
NoRecoveryWitness == ~(recovered /\ ready /\ known = accepted /\ observed = service
                       /\ service = 2 /\ committed /\ uploadStore = 2)

====
