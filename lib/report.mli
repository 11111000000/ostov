(** The report: rendering strictly from the verdict or the graph.

    A renderer never decorates: an [unknown] is printed as unknown, a
    [refuted] as an error — the report cannot turn what the check
    could not read into a pass. *)

val level : Verdict.t -> string
(** The SARIF level: [pass] exactly for a passing verdict, [error]
    for [refuted], [warning] for [unknown]. *)

val text : subject:string -> Verdict.t -> string
(** One human-readable line: [subject: verdict]. *)

val json : subject:string -> Verdict.t -> string
(** A deterministic JSON report: [schema_version] (1), [subject],
    [verdict] and, for every kind except [holds], [reason]. *)

val sarif : subject:string -> Verdict.t -> string
(** A SARIF 2.1.0 run with one result: the level follows the
    verdict, the message names the subject. *)

val mermaid : Graph.t -> string
(** The graph as a mermaid diagram: one labelled edge per fact. *)

val d2 : Graph.t -> string
(** The graph as a d2 diagram: one labelled edge per fact. *)
