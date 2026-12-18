---- MODULE CompatibilityPublicationEvidence ----
EXTENDS Integers, FiniteSets

CONSTANTS Design, Installations
Readers == 1..Installations
Publishers == 1..(Installations - 1)
Evidence == Design \in {"conditional", "immutable", "live", "profile", "partial",
                       "guess", "unmarked", "installed"}
Enrollment == Design \in {"restricted", "stalePermission"}
Conflict == Design \in {"revisions", "replace", "replaceDelete", "mixedPayload", "mixedMinimum"}
ASSUME /\ Installations \in {2, 3} /\ (Evidence \/ Enrollment \/ Conflict)

Versions == {0, 6, 7}
Max(a, b) == IF a > b THEN a ELSE b
Token(a, d, v) == [account |-> a, device |-> d, version |-> v]
Legacy == Token("A", 0, 6)
Seed == IF Evidence THEN {Legacy} ELSE {}
Foreign == Token("B", 1, 7)
Tokens == [account : {"A", "B"}, device : 0..Installations, version : {6, 7}]
ForA(s) == {p \in s : p.account = "A"}
Floor(s) == IF \E p \in ForA(s) : p.version = 7 THEN 7
            ELSE IF ForA(s) # {} THEN 6 ELSE 0
Authors(s) == {p.device : p \in {t \in ForA(s) : t.version = Floor(s)}}
Name(s) == IF Floor(s) = 7 /\ Cardinality(Authors(s)) = 1
           THEN CHOOSE d \in Authors(s) : TRUE ELSE 0

Revision(source, field, minimum) == [origin |-> source, value |-> field, version |-> minimum]
New == Revision(2, "future", 7)
Deletion == Revision(1, "delete", 6)
OlderChanges == IF Design = "replaceDelete" THEN {Deletion} ELSE {Revision(1, "edit", 6), Deletion}
Rows == [origin : {1, 2}, value : {"edit", "delete", "future"}, version : {6, 7}]
Merge(before, row) ==
    CASE Design = "revisions" -> before \cup {row}
      [] Design \in {"replace", "replaceDelete"} \/ before = {} -> {row}
      [] Design = "mixedPayload" -> {Revision(2, "future", 6)}
      [] OTHER -> {Revision(1, (CHOOSE r \in before \cup {row} : r.origin = 1).value, 7)}

(* --algorithm CompatibilityPublicationEvidenceAlgorithm {
variables
    writer = [d \in Publishers |-> "idle"], proposal = [d \in Publishers |-> 0],
    committed = Seed, retained = Seed, event = "none",
    received = {}, known = 0, snapshot = {}, atRead = {}, first = 0, named = 0,
    effect = FALSE, use = "none", localWrite = 0, repeatedLower = FALSE,
    applicant \in (IF Enrollment THEN Readers ELSE {1}),
    setup = "start", registered = Evidence, consent = Evidence, always = Evidence,
    removed = FALSE, pending = "none", validRequest = FALSE,
    invalidCommit = FALSE, late = FALSE, lost = FALSE, failed = FALSE,
    edits = {}, uploaded = {}, remote = {}, copies = [d \in Readers |-> {}], observedFuture = {};

\* A and B have separate authorities. Only A is active. New readers have no receipt.
process (Propose \in Publishers) {
ProposeStep:
    while (TRUE) {
        await Evidence /\ writer[self] = "idle" /\ event # "reset"
            /\ (self # 1 \/ (always /\ consent /\ event # "removed"));
        with (v \in (IF self = 1 THEN {7} ELSE {6, 7})) {
            proposal[self] := v || writer[self] := "sent" ||
            validRequest := IF self = 1 THEN registered /\ consent /\ always /\ event # "removed"
                            ELSE validRequest;
        };
    }
}

process (Publish \in {<<"commit", d>> : d \in Publishers}) {
PublishStep:
    while (TRUE) {
        with (d = self[2]) {
            await Evidence /\ writer[d] = "sent";
            if ((Design # "conditional" /\ (event = "reset" \/ (event = "removed" /\ d = 1)))
                    \/ (Design = "conditional" /\ (retained # {Legacy} \/ proposal[d] <= 6))) {
                writer[d] := "rejected";
            } else {
                with (p = Token("A", d, proposal[d])) {
                    committed := committed \cup {p} ||
                    retained := IF Design = "conditional" THEN {Token("A", 0, proposal[d])}
                                ELSE retained \cup {p} ||
                    writer[d] := "saved";
                };
            };
        };
    }
}

process (Reply \in {<<"reply", d>> : d \in Publishers}) {
ReplyStep:
    while (TRUE) {
        with (d = self[2]) {
            await Evidence /\ writer[d] = "saved";
            with (result \in {"ack", "lost"}) { writer[d] := result; };
        };
    }
}

process (ChangeProfile = "profile") {
ChangeProfileStep:
    while (TRUE) {
        await Evidence /\ event = "none";
        with (change \in {"removed", "reset", "rename"}) {
            event := change || named := 0;
            if (Design = "live" /\ change = "reset") { retained := {Legacy}; }
            else if ((Design = "live" /\ change = "removed")
                  \/ (Design = "profile" /\ change = "rename")) {
                \* Drop a retired check-in, or apply a stale whole-profile save from before 7.
                retained := {p \in retained : p.device # 1};
            };
        };
    }
}

process (Import = "delivery") {
ImportStep:
    while (TRUE) {
        await Evidence;
        with (p \in (IF Design = "conditional" THEN retained ELSE committed) \cup {Foreign}) {
            received := received \cup {p} ||
            known := Max(known, Floor({p})) ||
            repeatedLower := repeatedLower \/ (known = 7 /\ p = Token("A", 2, 6) /\ p \in received) ||
            named := IF p.account = "A" /\ p.version = 7 /\ p.device # named THEN 0 ELSE named;
        };
    }
}

process (FirstRead = "read") {
FirstReadStep:
    while (TRUE) {
        await Evidence /\ snapshot = {} /\ (Design # "partial" \/ ForA(received) # {});
        snapshot := IF Design = "partial" THEN ForA(received) ELSE retained ||
        atRead := committed;
    }
}

process (Accept = "accept") {
AcceptStep:
    while (TRUE) {
        await Evidence /\ snapshot # {} /\ first = 0;
        with (basis = snapshot \cup ForA(received)) {
            first := Floor(basis) || known := Max(known, Floor(basis)) ||
            named := IF event # "none" THEN 0
                     ELSE IF Design = "guess" /\ Foreign \in received /\ Floor(snapshot) = 7
                          THEN Foreign.device
                     ELSE IF Name(basis) = Name(snapshot) THEN Name(snapshot) ELSE 0;
        };
    }
}

process (ImportEffect = "effect") {
ImportEffectStep:
    while (TRUE) {
        await Evidence /\ Floor(committed) = 7 /\ ~effect;
        effect := TRUE;
    }
}

process (UseHistory = "use") {
UseHistoryStep:
    while (TRUE) {
        await Evidence /\ first # 0 /\ known = 6 /\ (~effect \/ Design = "unmarked");
        use := IF effect THEN "misread" ELSE "compatible";
    }
}

process (EditOffline = "edit") {
EditOfflineStep:
    while (TRUE) {
        \* After receipt creation the viewer upgrades to 7. Only a 6-compatible edit is authorized.
        await Evidence /\ first = 6 /\ known = 6 /\ ~effect /\ localWrite = 0;
        with (v \in {6, 7}) {
            await v <= known \/ Design = "installed";
            localWrite := v;
        };
    }
}

\* Empty account. Registration survives interruption, in-flight work can outlive the task.
process (Identify = "identify") {
IdentifyStep:
    while (TRUE) {
        await Enrollment /\ setup = "start";
        setup := "identified";
    }
}

process (CheckContents = "check") {
CheckContentsStep:
    while (TRUE) {
        await Enrollment /\ setup = "identified";
        setup := IF retained # {} THEN "allowed" ELSE "empty";
    }
}

process (Register = "register") {
RegisterStep:
    while (TRUE) {
        await Enrollment /\ setup = "empty" /\ ~removed;
        either { registered := TRUE || setup := "registered"; }
        or { setup := "start"; };
    }
}

process (Sample = "sample") {
SampleStep:
    while (TRUE) {
        await Enrollment /\ setup = "registered" /\ applicant = 1 /\ consent /\ always /\ ~removed;
        setup := "sampled";
    }
}

process (Dispatch = "dispatch") {
DispatchStep:
    while (TRUE) {
        await Enrollment /\ setup = "sampled" /\ pending = "none" /\ consent /\ ~removed
            /\ (always \/ Design = "stalePermission");
        validRequest := registered /\ applicant = 1 /\ consent /\ always /\ ~removed ||
        pending := "sent" || setup := "waiting";
    }
}

process (Eligibility = "eligibility") {
EligibilityStep:
    while (TRUE) {
        await Enrollment \/ (Evidence /\ writer[1] \in {"idle", "sent"});
        either { consent := ~consent; }
        or { always := ~always; }
        or { await Enrollment /\ registered /\ ~removed; removed := TRUE; };
    }
}

process (Cancel = "cancel") {
CancelStep:
    while (TRUE) {
        await Enrollment /\ setup \notin {"start", "dead"};
        setup := "start";
    }
}

process (Crash = "crash") {
CrashStep:
    while (TRUE) {
        await Enrollment /\ setup # "dead";
        setup := "dead";
    }
}

process (Restart = "restart") {
RestartStep:
    while (TRUE) {
        await Enrollment /\ setup = "dead";
        setup := "start";
    }
}

process (Finish = "finish") {
FinishStep:
    while (TRUE) {
        await Enrollment /\ pending = "sent";
        either { pending := "failure" || failed := TRUE; }
        or {
            await ~removed;
            committed := committed \cup {Token("A", applicant, 6)} ||
            retained := retained \cup {Token("A", applicant, 6)} ||
            pending := "saved" || invalidCommit := ~validRequest || late := late \/ setup = "dead";
        };
    }
}

process (Result = "result") {
ResultStep:
    while (TRUE) {
        await Enrollment /\ pending \in {"failure", "saved"};
        with (ack \in BOOLEAN) {
            setup := IF setup # "waiting" THEN setup
                     ELSE IF pending = "saved" /\ ack THEN "allowed" ELSE "start" ||
            lost := lost \/ (pending = "saved" /\ ~ack) || pending := "none";
        };
    }
}

\* Two clients edit the same A/day identifier independently. Each sees only the original v6.
process (Disconnect \in {<<"offline", d>> : d \in {1, 2}}) {
DisconnectStep:
    while (TRUE) {
        with (d = self[2]) {
            await Conflict /\ copies[d] = {};
            with (r \in (IF d = 2 THEN {New} ELSE OlderChanges)) {
                copies[d] := {r} || edits := edits \cup {r};
            };
        };
    }
}

process (Reconnect = "upload") {
ReconnectStep:
    while (TRUE) {
        await Conflict /\ Cardinality(edits) = 2;
        with (r \in edits \ uploaded) {
            remote := Merge(remote, r) || uploaded := uploaded \cup {r};
        };
    }
}

process (Deliver \in {<<"receive", d>> : d \in Readers}) {
DeliverStep:
    while (TRUE) {
        with (d = self[2]) {
            await Conflict /\ remote # {};
            with (r \in remote) {
                copies[d] := IF Design = "revisions" THEN copies[d] \cup {r} ELSE {r} ||
                observedFuture := IF r = New THEN observedFuture \cup {d} ELSE observedFuture;
            };
        };
    }
}
} *)

TypeOK ==
    /\ writer \in [Publishers -> {"idle", "sent", "saved", "ack", "lost", "rejected"}]
    /\ proposal \in [Publishers -> Versions] /\ event \in {"none", "removed", "reset", "rename"}
    /\ {committed, retained, received, snapshot, atRead} \subseteq SUBSET Tokens
    /\ {known, first, localWrite} \subseteq Versions /\ named \in 0..Installations
    /\ applicant \in Readers /\ setup \in {"start", "identified", "empty", "registered",
                                            "sampled", "waiting", "allowed", "dead"}
    /\ pending \in {"none", "sent", "saved", "failure"}
    /\ use \in {"none", "compatible", "misread"}
    /\ {effect, repeatedLower, registered, consent, always, removed, validRequest,
         invalidCommit, late, lost, failed} \subseteq BOOLEAN
    /\ {edits, uploaded, remote} \subseteq SUBSET Rows /\ copies \in [Readers -> SUBSET Rows]
    /\ observedFuture \subseteq Readers

OnlyEligiblePublisher ==
    /\ ~invalidCommit /\ (setup = "allowed" => Floor(retained) = 6)
    /\ (Evidence /\ Token("A", 1, 7) \in committed => validRequest)
KnownMinimumNeverFalls ==
    /\ Floor(retained) >= Floor(committed)
    /\ known >= Max(first, Floor(received))
FreshReaderSafe == (first # 0 => first >= Floor(atRead)) /\ use # "misread"
AttributionHasEvidence == named # 0 =>
    /\ event = "none" /\ known = 7 /\ Authors(atRead \cup ForA(received)) = {named}
    /\ Token("A", named, 7) \in snapshot \cup received
NoUnpublishedWrite == localWrite <= first
NewerPayloadSurvives == New \in uploaded =>
    /\ New \in remote
    /\ \A d \in observedFuture : New \in copies[d]

NoRecovery == ~(setup = "allowed" /\ late /\ lost /\ failed)
NoPayloadFirst == ~(effect /\ first = 6 /\ known = 6)
NoPublisherFirst == ~(~effect /\ first = 6 /\ known = 7)
NoDuplicateLower == ~repeatedLower
NoRetiredPublisher == ~(event = "removed" /\ writer[1] = "lost" /\ first = 7 /\ named = 0
                         /\ Authors(atRead) = {1})
NoNamedPublisher == named = 0
NoCompetition == ~(Installations = 3 /\ writer[1] = "ack" /\ writer[2] = "lost"
                   /\ proposal[2] = 7 /\ first = 7 /\ named = 0 /\ Cardinality(Authors(atRead)) = 2)
NoOfflineEdit == ~(use = "compatible" /\ localWrite = 6 /\ Floor(committed) = 7 /\ known = 6)
NoDelivery == ~(Conflict /\ Cardinality(uploaded) = 2 /\ \A d \in Readers : copies[d] = edits)
====
