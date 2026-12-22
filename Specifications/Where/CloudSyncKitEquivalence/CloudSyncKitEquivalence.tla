---- MODULE CloudSyncKitEquivalence ----
EXTENDS Integers

CONSTANTS Size, Design
ASSUME /\ Size \in {"small", "full"}
       /\ Design \in {"candidate", "displayOnly", "oneHidden", "forgetLoss", "byValue",
                       "reauthor", "forgetChoice", "forgetDelete", "forgetClock"}

\* Each token denotes an immutable, complete input. The last letter of
\* a tablet action identifies the one competing arrival in its preview.
Arrivals == {"A", "B", "C"}
Saves == {"EA", "EB", "SA", "SB"}
Keeps == {"KA", "KB"}
Actions == Saves \cup Keeps
Departures == {"T", "U"} \cup Saves
ForA == {"EA", "SA", "KA"}
ForB == Actions \ ForA
Options == IF Size = "small" THEN {"EA"} ELSE Actions
Inputs(choice) ==
    {"A", "T", "U", choice} \cup
    (IF Size = "full" THEN {"B", "C", "G", "D", "R"} ELSE {})

\* Revision symbols are lossless references to the fixed fixture values.
\* A field's companion is the original opposite endpoint used to validate it.
Field(id, who, time, day, companion) ==
    [rev |-> id, author |-> who, at |-> time, value |-> day, checkedWith |-> companion]

Arrival(id) ==
    CASE id = "A" -> Field(id, "phone", 900, 9, "end10")
      [] id = "B" -> Field(id, "mac", 830, 9, "end10")
      [] id = "C" -> Field(id, "phone", 800, 5, "end10")
      [] id = "copy" -> Field(id, "tablet", 1030, 1, "end10")
      [] OTHER -> Field("start1", "seed", 700, 1, "end10")

Departure(id) ==
    CASE id = "T" -> Field(id, "tablet", 1000, 8, "start1")
      [] id = "U" -> Field(id, "other", 1100, 12, "start1")
      [] id \in Saves -> Field(id, "tablet", 1030,
                                IF id \in {"EA","EB"} THEN 12 ELSE 7, "start1")
      [] OTHER -> Field("end10", "seed", 700, 10, "start1")

Decision(id) ==
    [rev |-> id, author |-> "tablet", at |-> 1030,
     reviewed |-> {"T", IF id \in ForA THEN "A" ELSE "B"},
     selected |-> <<"start1", IF id \in Keeps THEN "T" ELSE id>>,
     explicit |-> id \in Keeps]

Latest(ids, Data(_), initial) ==
    IF ids = {} THEN Data(initial)
    ELSE Data(CHOOSE i \in ids : \A j \in ids : Data(i).at >= Data(j).at)

\* All invalid combinations here have a later valid tablet pair.
\* Checking the returned mode separately catches a lost hidden alternative.
Observe(a, d, accepted, origin, flags) ==
    LET start == Latest(a, Arrival, origin)
        finish == Latest(d, Departure, "end10")
        fallback == start.value > finish.value
        shown == IF fallback THEN Arrival(finish.checkedWith) ELSE start
        gone == "D" \in flags
    IN [deletion |-> <<gone, "R" \in flags>>,
        dates |-> IF gone THEN <<>> ELSE <<shown.value, finish.value>>,
        fields |-> IF gone THEN <<>> ELSE <<shown, finish, "G" \in flags>>,
        resolution |-> IF gone THEN {} ELSE {Decision(e) : e \in accepted},
        fallback |-> ~gone /\ fallback,
        preview |-> IF gone \/ ~fallback THEN {} ELSE
                       {[reviewed |-> a \cup {finish.rev},
                         selected |-> <<shown.rev, finish.rev>>,
                         extension |-> <<shown.value, 12>>]}]

\* The reference reader only consults the immutable events delivered so far.
\* C is a causal replacement for A despite its earlier timestamp. A Keep
\* includes T as its selected departure even when delivered ahead of T.
Reference(log) ==
    LET live == {a \in log \cap Arrivals :
                   /\ a = "A" => log \cap (ForA \cup {"C"}) = {}
                   /\ a = "B" => log \cap ForB = {}}
        ends == IF log \cap Saves # {} THEN (log \cap Departures) \ {"T"}
                ELSE IF log \cap Keeps # {} THEN (log \cap Departures) \cup {"T"}
                ELSE log \cap Departures
    IN Observe(live, ends, log \cap Actions, "start1", log)

\* A checkpoint contains no event log. Keep the receipt independently
\* of a winning field. In this finite alphabet U can never be superseded.
Empty == [starts |-> {}, ends |-> {}, receipts |-> {}, blocked |-> {},
          origin |-> "start1", flags |-> {}]
Flags == {"G", "D", "R"}
ImageType == [starts : SUBSET Arrivals, ends : SUBSET Departures,
              receipts : SUBSET Actions, blocked : SUBSET Arrivals,
              origin : {"start1", "copy"}, flags : SUBSET Flags]

Fold(base, batch) ==
    LET flags == base.flags \cup (batch \cap Flags)
        decisions == base.receipts \cup (batch \cap Actions)
        mask == base.blocked
                \cup (IF "C" \in batch \/ batch \cap ForA # {} THEN {"A"} ELSE {})
                \cup (IF batch \cap ForB # {} THEN {"B"} ELSE {})
        ends == base.ends \cup (batch \cap Departures)
                \cup (IF batch \cap Keeps # {} THEN {"T"} ELSE {})
    IN IF "D" \in flags
       THEN [Empty EXCEPT !.flags = flags \cap {"D","R"}]
       ELSE [starts |-> (base.starts \cup (batch \cap Arrivals)) \ mask,
             ends |-> IF "U" \in ends THEN {"U"}
                      ELSE IF ends \cap Saves # {} THEN ends \cap Saves ELSE ends,
             receipts |-> decisions, blocked |-> mask,
             origin |-> base.origin, flags |-> flags]

Read(s) == Observe(s.starts, s.ends, s.receipts, s.origin, s.flags)

\* Faults occur only on checkpoint installation. All subsequent inputs,
\* including retries of already covered records, take the normal read path.
Compact(s) ==
    CASE Design = "displayOnly" /\ Read(s).fallback ->
             [s EXCEPT !.starts = {}]
      [] Design = "oneHidden" /\ s.starts = {"A","B"} /\ Read(s).fallback ->
             [s EXCEPT !.starts = {"A"}]
      [] Design = "forgetLoss" /\ "U" \in s.ends /\ s.receipts \cap {"SA","SB"} # {} ->
             [s EXCEPT !.receipts = {}, !.blocked = {}]
      [] Design = "byValue" /\ s.receipts \cap {"EA","EB"} # {} /\ s.starts = {} ->
             [s EXCEPT !.blocked = {"A","B"}]
      [] Design = "reauthor" /\ s.receipts \cap Saves # {} ->
             [s EXCEPT !.origin = "copy"]
      [] Design = "forgetChoice" /\ s.receipts \cap Keeps # {} ->
             [s EXCEPT !.receipts = {}]
      [] Design = "forgetDelete" ->
             [s EXCEPT !.flags = @ \ {"D"}]
      [] Design = "forgetClock" /\ "C" \in s.starts /\ s.receipts = {} ->
             [s EXCEPT !.blocked = {}]
      [] OTHER -> s

(* --algorithm CompareHistories {
variables choice \in Options,
          history = {},
          image = Empty,
          removedHidden = FALSE,
          tail = {};

process (Input = "input") {
Deliver:
    while (TRUE) {
        with (edit \in Inputs(choice)) {
            history := history \cup {edit} ||
            tail := tail \cup {edit};
        }
    }
}

process (Checkpoint = "checkpoint") {
Install:
    while (TRUE) {
        await tail # {};
        \* Witness only. No reader can consult this bit.
        removedHidden := removedHidden \/
                         (image.starts = {"A"} /\ image.ends = {"T"} /\ "EA" \in tail) ||
        image := Compact(Fold(image, tail)) ||
        tail := {};
    }
}
} *)

TypeOK ==
    /\ choice \in Options
    /\ history \subseteq Inputs(choice)
    /\ tail \subseteq Inputs(choice)
    /\ image \in ImageType
    /\ removedHidden \in BOOLEAN

Expected == Reference(history)
Actual == Read(Fold(image, tail))
SameDeletion == Expected.deletion = Actual.deletion
SameDates == Expected.dates = Actual.dates
SameProvenance == Expected.fields = Actual.fields
SameResolution == Expected.resolution = Actual.resolution /\ Expected.fallback = Actual.fallback
SamePreview == Expected.preview = Actual.preview

\* Independent examples constrain the shared policy, including hidden IDs
\* available to the next local Save before it is authored.
Examples ==
    /\ history = {"A","T"} =>
        /\ Expected.dates = <<1,8>> /\ Expected.fallback
        /\ Expected.preview = {[reviewed |-> {"A","T"}, selected |-> <<"start1","T">>,
                                extension |-> <<1,12>>]}
        /\ Expected.resolution = {}
    /\ history = {"A","T","U","G"} =>
        Expected.dates = <<9,12>> /\ Expected.fields[1].rev = "A"
    /\ history = {"A","T","EA"} =>
        /\ Expected.dates = <<1,12>>
        /\ Expected.fields[1] = [rev |-> "start1", author |-> "seed", at |-> 700,
                                 value |-> 1, checkedWith |-> "end10"]
    /\ history = {"A","B","T"} =>
        Expected.preview = {[reviewed |-> {"A","B","T"}, selected |-> <<"start1","T">>,
                              extension |-> <<1,12>>]}
    /\ history = {"A","B","T","EB"} =>
        /\ Expected.dates = <<9,12>> /\ Expected.fields[1].rev = "A"
        /\ Expected.fields[2].checkedWith = "start1"
        /\ Expected.resolution = {[rev |-> "EB", author |-> "tablet", at |-> 1030,
                                    reviewed |-> {"B","T"}, selected |-> <<"start1","EB">>,
                                    explicit |-> FALSE]}
    /\ history = {"A","T","SA","U"} =>
        /\ Expected.dates = <<1,12>> /\ Expected.fields[2].rev = "U"
        /\ Expected.resolution = {[rev |-> "SA", author |-> "tablet", at |-> 1030,
                                    reviewed |-> {"A","T"}, selected |-> <<"start1","SA">>,
                                    explicit |-> FALSE]}
    /\ history = {"A","T","KA","U"} =>
        /\ Expected.dates = <<1,12>>
        /\ Expected.resolution = {[rev |-> "KA", author |-> "tablet", at |-> 1030,
                                    reviewed |-> {"A","T"}, selected |-> <<"start1","T">>,
                                    explicit |-> TRUE]}
    /\ history = {"A","B","C"} => Expected.fields[1].rev = "B"
    /\ {"D","R"} \subseteq history => Expected.deletion = <<TRUE, TRUE>> /\ Expected.dates = <<>>

\* Negated reachability checks. Each positive witness crosses a checkpoint.
NoRetry == ~(removedHidden /\ history = {"T","A","EA"} /\ image.receipts = {"EA"} /\
             image.starts = {} /\ tail = {"A"} /\ Actual.dates = <<1,12>>)
NoUnseen == ~(history = {"T","B","EB","A"} /\ image.receipts = {"EB"} /\
              image.starts = {} /\ tail = {"A"} /\ Actual.dates = <<9,12>>)
NoReturn == ~(history = {"A","T","G","U"} /\ image.starts = {"A"} /\
              image.ends = {"T"} /\ tail = {"U"} /\ Actual.dates = <<9,12>>)
NoLosingSave == ~(history = {"A","T","SA","U"} /\ image.ends = {"U"} /\
                  image.receipts = {"SA"} /\ tail = {"A"} /\ Actual.dates = <<1,12>>)
NoExplicit == ~(history = {"A","T","KA","U"} /\ image.receipts = {"KA"} /\
                tail = {"U"} /\ Actual.dates = <<1,12>>)
NoLateEdit == ~(history = {"T","D","R"} /\ "D" \in image.flags /\
                tail = {"T"} /\ Actual.deletion = <<TRUE, TRUE>>)
NoRollback == ~(history = {"A","B","C"} /\ image.starts = {"B","C"} /\
                tail = {"A"} /\ Actual.fields[1].rev = "B")
====
