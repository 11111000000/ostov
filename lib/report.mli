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

val json_with :
  subject:string ->
  provenance:Provenance.t ->
  facts:Cert.t ->
  Verdict.t ->
  string
(** The json report with the run's provenance and the subject
    digest: [schema_version] (1), [subject], [verdict] (+ [reason]),
    [facts] — [facts_digest] and [fact_count] — and [provenance]
    ([tool], [extractor], [git_sha] when a revision exists). The
    report of check and verify-gate: a green names what was checked,
    by what and at which revision. *)

val sarif : subject:string -> Verdict.t -> string
(** A SARIF 2.1.0 run with one result: the level follows the
    verdict, the message names the subject. *)

val mermaid : Graph.t -> string
(** The graph as a mermaid diagram: one labelled edge per fact. *)

val d2 : Graph.t -> string
(** The graph as a d2 diagram: one labelled edge per fact. *)
