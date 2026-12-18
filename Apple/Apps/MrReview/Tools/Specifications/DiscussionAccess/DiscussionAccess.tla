---- MODULE DiscussionAccess ----
EXTENDS Integers

CONSTANTS Fixed, Limit
ASSUME /\ Fixed \in BOOLEAN /\ Limit \in 1..3

Repos == {"A", "B"}
Epochs == 1..2
Outcomes == {"fresh", "outage", "repoDenied", "viewerChanged"}
Completed == Outcomes \cup {"obsoleteViewer"}
Replies == {"blocked", "empty", "cached", "fresh"}
Witnesses == {"ordinary", "stopped", "replaced", "peer", "isolated"}

(* --algorithm DiscussionAccessAlgorithm {
variables issued = 0,
          registration = [r \in Repos |-> 1],
          captured = [r \in Repos |-> 0],
          lane = [r \in Repos |-> "idle"],
          observed = {},
          hidden = {},
          persisted = {},
          journal = Repos \X {1},
          stopped = FALSE,
          reply = <<"blocked", "blocked", "ordinary">>;

define {
    Denied == hidden \cup persisted
    Current(r) == captured[r] = registration[r]
    Available(r) == ~stopped /\ r \notin Denied

    \* The policy records what the actor has learned about these registrations.
    \* Both repositories belong to the same viewer. An old UUID no longer speaks
    \* for anyone. Replacing a registration clears only its own observation.
    Evidence(r, outcome) ==
        IF captured[r] # registration[r] THEN {}
        ELSE CASE outcome = "viewerChanged" -> Repos
               [] outcome = "repoDenied" -> {r}
               [] OTHER -> {}

    \* The original discussion path handled Access.denied alone. Other
    \* service callers already used the catalog's account-wide handler.
    Withdraw(r, outcome) ==
        IF ~Current(r) THEN {}
        ELSE IF outcome = "repoDenied" THEN {r}
        ELSE IF Fixed /\ outcome = "viewerChanged" THEN Repos
        ELSE {}

    \* Compare the emitted workspace to the policy at that exact turn.
    \* A response already handed back does not become a leak retroactively.
    Response(r, generation, outcome) ==
        LET valid == Available(r) /\ registration[r] = generation
            expected == ~stopped /\ r \notin observed /\ registration[r] = generation
            saved == <<r, generation>> \in journal
            actual == IF ~valid THEN "blocked"
                      ELSE IF outcome = "fresh" THEN "fresh"
                      ELSE IF saved THEN "cached" ELSE "empty"
            wanted == IF ~expected THEN "blocked"
                      ELSE IF outcome = "fresh" THEN "fresh"
                      ELSE IF <<r, registration[r]>> \in journal THEN "cached" ELSE "empty"
            witness == CASE stopped -> "stopped"
                         [] outcome = "obsoleteViewer" /\ observed = {} -> "replaced"
                         [] outcome = "fresh" /\ observed = Repos -> "peer"
                         [] outcome = "outage" /\ expected /\ observed # {}
                            /\ persisted = {} -> "isolated"
                         [] OTHER -> "ordinary"
        IN <<actual, wanted, witness>>
}

\* The caller resumes after awaiting feedback. Scope is rechecked before
\* exposing anything, even on the fallback path. Saves are UUID-keyed.
process (Responder = "responder") {
ReturnWorkspace:
    while (TRUE) {
        with (r \in Repos) {
            await lane[r] \in Completed;
            reply := Response(r, captured[r], lane[r]) ||
            journal := IF lane[r] = "fresh" /\ Available(r) /\ Current(r)
                       THEN journal \cup {<<r, captured[r]>>} ELSE journal ||
            lane[r] := "idle" || captured[r] := 0;
        };
    }
}

\* The pin and short access lease have already passed. A second call on the
\* same lane can see the local journal while the first waits on GitHub.
process (Caller = "caller") {
Admit:
    while (TRUE) {
        with (r \in Repos) {
            await issued < Limit /\ Available(r);
            issued := issued + 1;
            if (lane[r] = "idle") {
                captured[r] := registration[r] || lane[r] := "reading";
            } else {
                reply := Response(r, registration[r], "busy");
            };
        };
    }
}

\* A queued callback can outlive cancellation or replacement. Access changes
\* become authoritative here, when the library actor consumes the result.
process (Worker = "worker") {
Observe:
    while (TRUE) {
        with (r \in Repos, outcome \in Outcomes) {
            await lane[r] = "reading";
            with (targets = Withdraw(r, outcome)) {
                with (written \in SUBSET targets) {
                    observed := observed \cup Evidence(r, outcome) ||
                    hidden := hidden \cup targets ||
                    persisted := IF stopped THEN persisted ELSE persisted \cup written ||
                    lane[r] := IF ~Current(r) /\ outcome = "viewerChanged"
                               THEN "obsoleteViewer" ELSE outcome;
                };
            };
        };
    }
}

\* Another API request or discovery pass can learn of a repository denial.
process (Discovery = "discovery") {
DenyRepository:
    while (TRUE) {
        with (r \in Repos) {
            await Available(r);
            with (written \in SUBSET {r}) {
                observed := observed \cup {r} || hidden := hidden \cup {r} ||
                persisted := persisted \cup written;
            };
        };
    }
}

\* Owner verification succeeded for the same account and repository.
process (Owner = "owner") {
Reenable:
    while (TRUE) {
        with (r \in Repos) {
            await ~stopped /\ r \in Denied /\ registration[r] = 1;
            registration[r] := 2 ||
            observed := observed \ {r} || hidden := hidden \ {r} ||
            persisted := persisted \ {r};
        };
    }
}

process (Service = "service") {
Shutdown:
    while (TRUE) {
        await ~stopped;
        stopped := TRUE || hidden := {};
    }
}

process (Idle = "idle") {
Quiescent:
    while (TRUE) {
        await (\A r \in Repos : lane[r] = "idle")
              /\ (stopped \/ issued = Limit \/ Denied = Repos);
    }
}
} *)

TypeOK ==
    /\ issued \in 0..Limit
    /\ registration \in [Repos -> Epochs]
    /\ captured \in [Repos -> Epochs \cup {0}]
    /\ lane \in [Repos -> Completed \cup {"idle", "reading"}]
    /\ observed \subseteq Repos /\ hidden \subseteq Repos /\ persisted \subseteq Repos
    /\ journal \subseteq (Repos \X Epochs)
    /\ stopped \in BOOLEAN
    /\ reply \in Replies \X Replies \X Witnesses

NoUnauthorizedReply == reply[2] = "blocked" => reply[1] = "blocked"
AuthorizedRepliesPreserved == reply[2] # "blocked" => reply[1] = reply[2]
ExactDenialScope == stopped \/ Denied = observed

\* Deliberately false in witness configurations.
NoIsolatedFallback == reply # <<"cached", "cached", "isolated">>
NoLateViewerChange == reply # <<"blocked", "blocked", "replaced">>
NoLatePeerReply == reply # <<"blocked", "blocked", "peer">>
NoLateShutdownReply == reply[3] # "stopped"
NoFreshJournal == reply[1] # "empty"
====
