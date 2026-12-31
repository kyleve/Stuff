---- MODULE ArchiveHandoff ----
EXTENDS Naturals

CONSTANTS Design, Count
ASSUME /\ Count \in Nat \ {0}
       /\ Design \in {"early", "unbound", "matched"}

Items == 1..Count

(* --algorithm Transfer {
variables phone = Items, active = {}, staged = {}, durable = {},
          replies = {}, accepted = {}, lost = {};

define {
    CanReply == IF Design = "early" THEN staged \cup durable ELSE durable
}

process (Protocol = 1) {
Event:
    while (TRUE) {
        either {
            \* Start or retry an item whose receipt has not been recorded.
            with (i \in phone \ (active \cup accepted)) {
                active := active \cup {i};
            };
        } or {
            \* Bytes passed the content check in temporary storage.
            with (i \in active \ (staged \cup durable)) {
                staged := staged \cup {i};
            };
        } or {
            with (i \in staged) {
                staged := staged \ {i} || durable := durable \cup {i};
            };
        } or {
            with (i \in (active \cap CanReply) \ replies) {
                replies := replies \cup {i};
            };
        } or {
            \* Timeout or phone restart can retire the attempt before a late reply.
            await active # {};
            active := {};
        } or {
            \* A Mac restart can lose all uncommitted writes.
            await staged # {};
            staged := {};
        } or {
            with (i \in replies) {
                replies := replies \ {i} || active := active \ {i} ||
                lost := lost \cup {i};
            };
        } or {
            with (i \in replies) {
                with (j \in active) {
                    await Design = "unbound" \/ i = j;
                    accepted := accepted \cup {j} || active := active \ {j} ||
                    replies := replies \ {i};
                };
            };
        } or {
            with (i \in phone \cap accepted) {
                phone := phone \ {i};
            };
        } or {
            await phone = {};
            skip;
        };
    };
}
} *)

TypeOK == /\ phone \subseteq Items /\ active \subseteq Items
          /\ staged \subseteq Items /\ durable \subseteq Items
          /\ replies \subseteq Items /\ accepted \subseteq Items /\ lost \subseteq Items

CopySurvives == Items = (phone \cup staged \cup durable)
ReceiptIsDurable == /\ (Items \ phone) \subseteq accepted
                     /\ accepted \subseteq durable
ClearedAfterLoss == phone = {} /\ lost # {}

====
