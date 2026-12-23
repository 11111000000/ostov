(** The SCIP extractor: symbol-level facts from a SCIP JSON index.

    SCIP is the industry-standard index format; its encoding is
    protobuf, and Ostov reads the protoc-JSON mapping the official
    [scip] CLI emits with [scip convert --to-json] — the polyglot
    pipeline without a protobuf dependency.

    The reader is strict in what it reads and lenient in what it
    ignores: [documents], [symbol_information], [relative_path] (or
    the camelCase [relativePath]), [symbol], [symbol_roles] and
    [relationships] are typed, and wrong shapes are named errors —
    while unknown fields of the evolving SCIP schema are ignored, and
    empty sections protojson omits read as empty. *)

type index

(** The capability manifest: the extractor sees [uses_symbol] and
    [implements_nominal] over document paths, and names its blindness
    — call semantics, role distinctions beyond definition-vs-use,
    non-implementation relationships, external symbols, positions and
    metadata are not extracted. *)
val manifest : Facts.manifest

(** Reads the protoc-JSON mapping of a SCIP index. *)
val of_json : string -> (index, string) result

(** The facts of an index: [uses_symbol] from a document to the
    document that defines each symbol it references,
    [implements_nominal] between the defining documents of a
    relationship of kind [Implementation]; canonically sorted.
    External symbols without a defining document and
    self-references are skipped. *)
val facts : index -> Facts.fact list
