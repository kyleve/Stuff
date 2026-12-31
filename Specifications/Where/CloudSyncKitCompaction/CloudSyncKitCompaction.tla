---- MODULE CloudSyncKitCompaction ----
EXTENDS Integers

CONSTANTS Builders, Writers, Design
ASSUME /\ Builders \in 1..2 /\ Writers \in 1..2
       /\ Design \in {"candidate", "earlyDelete", "rowsOnly", "baseOnly",
                      "staleWriter", "forgetQueue", "collectInFlight",
                      "collectAfterReply", "sweep", "preflight", "selfCheck"}

Attempts == 1..Builders
Uploads == 1..Writers
Commits == 0..Writers
Slots == 0..Builders
Parts == {"data", "evidence"}
Facts(ids) == ids \X Parts
\* Required is a logical coverage manifest, separate from the actual payloads.
Initial == [base |-> 0, tail |-> {0}, required |-> {0}]
Heads == [base : Slots, tail : SUBSET Commits, required : SUBSET Commits]
Phases == {"idle", "captured", "read", "copied", "staged", "sent", "detached",
           "committed", "unknown", "confirmed", "denied", "done", "deferred"}

(* --algorithm CheckpointHandoff {
variables head = Initial,
          live = {0},
          images = [c \in Slots |-> {}],
          phase = [c \in Attempts |-> "idle"],
          cut = [c \in Attempts |-> Initial],
          source = [c \in Attempts |-> {}],
          pending = Uploads,
          ticket = [w \in Uploads |-> Initial],
          accepted = {0},
          recovered = {},
          refreshed = {};

define {
    \* Read only what an independent client can still reach. The checker-only
    \* ledger accepted is never consulted by a writer, builder or collector.
    Available(h) == images[h.base] \cup Facts(h.tail \cap live)
    Reachable == Available(head)
    Installed(c) == [base |-> c, tail |-> {}, required |-> cut[c].required]
    Covered(w) == Facts({w}) \subseteq Reachable
    Matches(c) == Design = "preflight" \/ cut[c] = head \/
                   (Design = "baseOnly" /\ cut[c].base = head.base)
    OldGone(c) == cut[c].tail \cap live = {} /\ images[cut[c].base] = {}
}

\* Each writer starts with one durable offline commit and an upload prepared
\* against Initial. Only a successful conditional write changes the ledger.
process (Append = "append") {
AppendStep:
    while (TRUE) {
        with (w \in pending) {
            await ~Covered(w);
            await ticket[w] = head \/ Design = "staleWriter";
            head := [ticket[w] EXCEPT !.tail = @ \cup {w}, !.required = @ \cup {w}] ||
            live := live \cup {w} ||
            accepted := accepted \cup {w};
        };
    }
}

process (Refresh = "refresh") {
RefreshStep:
    while (TRUE) {
        with (w \in pending) {
            await ticket[w] # head /\ ~Covered(w);
            ticket[w] := head ||
            refreshed := IF 0 \notin live THEN refreshed \cup {w} ELSE refreshed ||
            pending := IF Design = "forgetQueue" /\ ticket[w].base = 0 /\ head.base # 0
                       THEN pending \ {w} ELSE pending;
        };
    }
}

process (Receipt = "receipt") {
ReceiptStep:
    while (TRUE) {
        with (w \in pending) {
            await Covered(w);
            pending := pending \ {w};
        };
    }
}

\* The authoritative manifest and the client's local copy can disagree.
process (Capture = "capture") {
CaptureStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "idle" /\ head.tail # {};
            cut[c] := head ||
            phase[c] := "captured";
        };
    }
}

process (ReadInputs = "readInputs") {
ReadInputsStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "captured";
            with (missing \in {{}, {<<0, "evidence">>}}) {
                source[c] := Available(cut[c]) \ missing ||
                phase[c] := "read";
            };
        };
    }
}

process (CopyRows = "copyRows") {
CopyRowsStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "read";
            images[c] := source[c] \cap (Commits \X {"data"}) ||
            phase[c] := "copied";
        };
    }
}

process (CopyEvidence = "copyEvidence") {
CopyEvidenceStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "copied";
            images[c] := images[c] \cup (source[c] \cap (Commits \X {"evidence"})) ||
            phase[c] := "staged";
        };
    }
}

process (Submit = "submit") {
SubmitStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "staged" \/
                  (Design = "rowsOnly" /\ phase[c] = "copied");
            if ((Design = "preflight" /\ cut[c] # head) \/
                (Design = "selfCheck" /\ images[c] # source[c]) \/
                (Design \notin {"selfCheck", "rowsOnly"} /\
                    images[c] # Facts(cut[c].required))) {
                phase[c] := "deferred";
            } else {
                phase[c] := "sent";
                if (Design = "earlyDelete") {
                    live := live \ cut[c].tail;
                };
            };
        };
    }
}

\* Server-side conditional replacement. A request can arrive even after
\* its submitter has restarted and lost the transport handle.
process (Install = "install") {
InstallStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] \in {"sent", "detached"};
            if (Matches(c)) {
                head := Installed(c) ||
                phase[c] := IF phase[c] = "sent" THEN "committed" ELSE "unknown";
            } else {
                phase[c] := "denied";
            };
        };
    }
}

process (Interrupt = "interrupt") {
InterruptStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] \in {"sent", "committed"};
            phase[c] := IF phase[c] = "sent" THEN "detached" ELSE "unknown";
        };
    }
}

\* Do not infer that a timed-out request lost from either an unchanged
\* head before delivery or a later edit that extended the published image.
process (UnsafeCollection = "unsafeCollection") {
UnsafeCollectionStep:
    while (TRUE) {
        with (c \in Attempts) {
            await images[c] # {};
            await (Design = "collectInFlight" /\ phase[c] = "detached" /\ head = cut[c])
               \/ (Design = "collectAfterReply" /\ phase[c] = "unknown" /\
                   head.base = c /\ head.tail # {});
            images[c] := {};
        };
    }
}

process (Confirm = "confirm") {
ConfirmStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] \in {"committed", "unknown"};
            if (phase[c] = "committed" \/ head.base = c) {
                phase[c] := "confirmed" ||
                recovered := IF phase[c] = "unknown" THEN recovered \cup {c} ELSE recovered;
            } else {
                phase[c] := "deferred";
            };
        };
    }
}

\* Retire physical inputs by immutable id, in any order, after confirmation.
process (RetireRecord = "retireRecord") {
RetireRecordStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "confirmed";
            with (m \in live) {
                await m \in cut[c].tail \/ Design = "sweep";
                live := live \ {m};
            };
        };
    }
}

process (RetireBase = "retireBase") {
RetireBaseStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "confirmed" /\ images[cut[c].base] # {};
            images[cut[c].base] := {};
        };
    }
}

process (Finish = "finish") {
FinishStep:
    while (TRUE) {
        with (c \in Attempts) {
            await phase[c] = "confirmed" /\ OldGone(c);
            phase[c] := "done";
        };
    }
}

process (Rest = "rest") {
RestStep:
    while (TRUE) {
        await pending = {} /\ \A c \in Attempts :
            phase[c] \in {"denied", "done", "deferred"} \/
            (phase[c] = "idle" /\ head.tail = {});
        skip;
    }
}
} *)

TypeOK ==
    /\ head \in Heads
    /\ live \subseteq Commits
    /\ images \in [Slots -> SUBSET Facts(Commits)]
    /\ phase \in [Attempts -> Phases]
    /\ cut \in [Attempts -> Heads]
    /\ source \in [Attempts -> SUBSET Facts(Commits)]
    /\ pending \subseteq Uploads
    /\ ticket \in [Uploads -> Heads]
    /\ accepted \subseteq Commits
    /\ recovered \subseteq Attempts
    /\ refreshed \subseteq Uploads

PublishedSurvives == Reachable = Facts(accepted)
OfflineWorkSurvives == \A w \in Uploads : w \in pending \/ Covered(w)
NoRetiredReference == head.tail \subseteq live

\* Deliberately falsify each negation to exercise the intended order.
NoIncomplete == ~(\E c \in Attempts : phase[c] = "deferred" /\ head = cut[c] /\
                  images[c] # Facts(head.required))
NoContest == ~(\E a,b \in Attempts :
    phase[a] = "done" /\ phase[b] = "denied" /\ cut[b] = cut[a])
NoReturn == ~(refreshed = Uploads /\ pending = {} /\ head.base # 0 /\
             live = Uploads /\ head.tail = Uploads /\ 0 \notin live /\
             head.base \in recovered)
NoSecondCut == ~(pending = {} /\ live = {} /\ head.tail = {} /\
                 \A c \in Attempts : phase[c] = "done")
NoLateRequest == ~(\E c \in Attempts : phase[c] = "detached" /\ head = cut[c])
NoLostReply == ~(\E c \in Attempts :
    phase[c] = "unknown" /\ head.base = c /\ head.tail # {})

====
