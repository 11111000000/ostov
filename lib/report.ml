let level = function
  | Verdict.Holds | Verdict.Exempt _ -> "pass"
  | Verdict.Refuted _ -> "error"
  | Verdict.Unknown _ -> "warning"

let text ~subject verdict = subject ^ ": " ^ Verdict.to_string verdict

let verdict_fields subject verdict =
  let kind, reason =
    match verdict with
    | Verdict.Holds -> ("holds", None)
    | Verdict.Refuted reason -> ("refuted", Some reason)
    | Verdict.Unknown reason -> ("unknown", Some reason)
    | Verdict.Exempt reason -> ("exempt", Some reason)
  in
  match reason with
  | Some reason ->
      [
        ("schema_version", `Int 1);
        ("subject", `String subject);
        ("verdict", `String kind);
        ("reason", `String reason);
      ]
  | None ->
      [ ("schema_version", `Int 1); ("subject", `String subject); ("verdict", `String kind) ]

let json ~subject verdict =
  Yojson.Safe.to_string (`Assoc (verdict_fields subject verdict))

let sarif ~subject verdict =
  let message = subject ^ ": " ^ Verdict.to_string verdict in
  let sarif =
    `Assoc
      [
        ("$schema", `String "https://json.schemastore.org/sarif-2.1.0.json");
        ("version", `String "2.1.0");
        ( "runs",
          `List
            [
              `Assoc
                [
                  ( "tool",
                    `Assoc
                      [
                        ( "driver",
                          `Assoc
                            [
                              ("name", `String "ostov");
                              ("version", `String "0.0.1");
                              ( "informationUri",
                                `String "https://github.com/11111000000/ostov" );
                            ] );
                      ] );
                  ( "results",
                    `List
                      [
                        `Assoc
                          [
                            ("ruleId", `String "architecture");
                            ("level", `String (level verdict));
                            ("message", `Assoc [ ("text", `String message) ]);
                          ];
                      ] );
                ];
            ] );
      ]
  in
  Yojson.Safe.to_string sarif

let mermaid graph =
  let edges =
    List.map
      (fun fact ->
        "  " ^ fact.Facts.source ^ " -->|"
        ^ Relation.to_string fact.Facts.relation ^ "| "
        ^ fact.Facts.target ^ "\n")
      (Graph.edges graph)
  in
  String.concat "" ("graph TD\n" :: edges)

let d2 graph =
  List.map
    (fun fact ->
      fact.Facts.source ^ " -> " ^ fact.Facts.target ^ ": "
      ^ Relation.to_string fact.Facts.relation ^ "\n")
    (Graph.edges graph)
  |> String.concat ""
