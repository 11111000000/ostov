(* The CLI of Ostov: thin I/O over the pure domain. The commands keep
   the mathc-compatible exit codes of ADR 0005: 0 holds, 1 refuted,
   2 invocation error, 3 unknown, 5 the tool itself broke. *)

let usage =
 "usage: ostov init\n\
   \  ostov cert <facts.json>\n\
   \  ostov extract <dune-file>...\n\
   \  ostov extract-scip <index.scip.json>\n\
   \  ostov check <policy.json> <dune-file>... [--format F]\n\
   \  ostov certify <policy.json> <dune-file>...\n\
   \  ostov waive <baseline.json> --relation R --source S --target T --by WHO\n\
   \    --reason WHY --valid-for DAYS --recovery ACTION [--now N]\n\
   \  ostov verify-gate <certificate.json> <policy.json> <dune-file>...\n\
   \  ostov verify-cert <certificate.json> <facts.json>\n\
   \  ostov control <manifest.json>"

let fail_usage message =
  prerr_endline ("ostov: " ^ message);
  prerr_endline usage;
  exit 2

let read_file path =
  match open_in_bin path with
  | exception Sys_error message -> Error ("ostov: " ^ message)
  | ic -> (
      match really_input_string ic (in_channel_length ic) with
      | text ->
          close_in ic;
          Ok text
      | exception Sys_error message ->
          close_in_noerr ic;
          Error ("ostov: " ^ message))

let extract_facts dune_paths =
  let rec go paths facts =
    match paths with
    | [] -> Ok facts
    | path :: rest -> (
        match read_file path with
        | Error message -> Error ("ostov: " ^ message)
        | Ok text -> (
            match Ostov.Extractor.facts text with
            | Error error -> Error error
            | Ok new_facts -> go rest (facts @ new_facts)))
  in
  match go dune_paths [] with
  | Ok facts -> Ok (List.sort compare facts)
  | Error error -> Error error

let load_policy policy_path =
  match read_file policy_path with
  | Error message -> Error message
  | Ok policy_text -> (
      match Ostov_format.Codec.decode_policy policy_text with
      | Error message -> Error message
      | Ok (rules, graph_rules) -> (
          let validation =
            List.fold_left
              (fun acc rule ->
                match acc with
                | Error error -> Error error
                | Ok () -> Ostov.Policy.validate rule)
              (Ok ()) rules
          in
          let validation =
            match validation with
            | Error error -> Error error
            | Ok () ->
                List.fold_left
                  (fun acc rule ->
                    match acc with
                    | Error error -> Error error
                    | Ok () -> Ostov.Policy.validate_graph_rule rule)
                  (Ok ()) graph_rules
          in
          match validation with
          | Error error -> Error error
          | Ok () -> Ok (rules, graph_rules)))

let git_sha () =
  match Unix.open_process_in "git rev-parse HEAD" with
  | exception _ -> None
  | ic -> (
      let line = try input_line ic with End_of_file -> "" in
      let status = Unix.close_process_in ic in
      match status with
      | Unix.WEXITED 0 when line <> "" -> Some line
      | _ -> None)

let provenance () =
  let manifest = Ostov.Extractor.manifest in
  Ostov.Provenance.make
    ~tool:"ostov 0.0.1"
    ~extractor_name:manifest.Ostov.Facts.extractor
    ~extractor_version:manifest.Ostov.Facts.version
    ~git_sha:(git_sha ())

let known_formats = ["text"; "json"; "sarif"; "mermaid"; "d2"]

let load_baseline baseline_path =
  match baseline_path with
  | None -> Ok []
  | Some path -> (
      match read_file path with
      | Error message -> Error ("ostov: " ^ message)
      | Ok text -> (
          match Ostov_format.Codec.decode_baseline text with
          | Error message -> Error message
          | Ok entries -> (
              match Ostov.Ratchet.validate entries with
              | Error error -> Error error
              | Ok () -> Ok entries)))

let gate policy_path dune_paths certify format baseline now_opt =
  (match format with
   | Some value when List.mem value known_formats -> ()
   | Some other -> fail_usage ("unknown format: " ^ other)
   | None -> ());
  match load_policy policy_path with
  | Error message -> fail_usage message
  | Ok (fact_rules, graph_rules) -> (
      match extract_facts dune_paths with
      | Error message -> fail_usage message
      | Ok facts ->
          let graph = Ostov.Graph.of_facts facts in
          List.iter
            (fun rule ->
              match Ostov.Policy.validate rule with
              | Error error -> fail_usage error
              | Ok () -> ())
            fact_rules;
          List.iter
            (fun rule ->
              match Ostov.Policy.validate_graph_rule rule with
              | Error error -> fail_usage error
              | Ok () -> ())
            graph_rules;
          if certify then (
            let policy_digest =
              Ostov_format.Codec.policy_digest
                ~fact_rules
                ~graph_rules
            in
            match Ostov.Graph.certificate ~policy_digest graph with
            | Error error ->
                prerr_endline ("ostov: " ^ error);
                exit 3
            | Ok certificate ->
                print_string
                  (Ostov_format.Codec.encode_verdict_certificate certificate);
                print_newline ())
          else
            let graph_verdict =
              Ostov.Policy.judge_graph_rules
                Ostov.Extractor.manifest
                graph_rules
                graph
            in
            let now =
              match now_opt with
              | Some days -> days
              | None -> int_of_float (Unix.time () /. 86400.)
            in
            let blind =
              List.fold_left
                (fun verdict rule ->
                  Ostov.Verdict.join verdict
                    (Ostov.Policy.blindness Ostov.Extractor.manifest rule))
                Ostov.Verdict.Holds fact_rules
            in
            let violations =
              List.concat_map
                (fun rule -> Ostov.Policy.violating_facts rule facts)
                fact_rules
            in
            match load_baseline baseline with
            | Error message -> fail_usage message
            | Ok entries ->
                let verdict =
                  Ostov.Verdict.join graph_verdict
                    (Ostov.Verdict.join blind
                       (Ostov.Ratchet.check ~now entries violations))
                in
                let subject = String.concat " " dune_paths in
                print_string
                  (match format with
                   | Some "text" -> Ostov.Report.text ~subject verdict
                   | Some "sarif" -> Ostov.Report.sarif ~subject verdict
                   | Some "mermaid" -> Ostov.Report.mermaid graph
                   | Some "d2" -> Ostov.Report.d2 graph
                   | _ ->
                       Ostov.Report.json_with
                         ~subject
                         ~provenance:(provenance ())
                         ~facts:(Ostov.Cert.of_facts facts)
                         verdict);
                print_newline ();
                (match (baseline, Ostov.Verdict.passes verdict) with
                 | Some path, true ->
                     let oc = open_out path in
                     output_string oc
                       (Ostov_format.Codec.encode_baseline
                          (Ostov.Ratchet.shrink entries violations));
                     output_char oc '\n';
                     close_out oc
                 | _ -> ());
                exit (Ostov.Evidence.exit_code verdict))

let ( let* ) = Result.bind

let waive_options arguments =
  let known =
    [
      "--relation";
      "--source";
      "--target";
      "--by";
      "--reason";
      "--valid-for";
      "--recovery";
    ]
  in
  let rec go fields options =
    match fields with
    | [] -> Ok options
    | flag :: value :: rest when List.mem flag known ->
        if List.mem_assoc flag options then Error (flag ^ " given twice")
        else go rest (options @ [ (flag, value) ])
    | _ -> Error "waive: malformed options"
  in
  go arguments []

let waive_command baseline_path arguments =
  match waive_options arguments with
  | Error message -> fail_usage message
  | Ok options -> (
      let get name options =
        match List.assoc_opt name options with
        | Some value -> Ok value
        | None -> Error (name ^ " is required")
      in
      let result =
        let* relation_name = get "--relation" options in
        let* source = get "--source" options in
        let* target = get "--target" options in
        let* by = get "--by" options in
        let* reason = get "--reason" options in
        let* recovery = get "--recovery" options in
        let* valid_for =
          match get "--valid-for" options with
          | Ok value -> (
              match int_of_string_opt value with
              | Some days when days > 0 -> Ok days
              | _ -> Error "--valid-for must be a positive number of days")
          | Error error -> Error error
        in
        let* relation = Ostov_format.Codec.relation_of_name relation_name in
        let* entries = load_baseline (Some baseline_path) in
        let violation = { Ostov.Facts.relation; source; target } in
        let now = int_of_float (Unix.time () /. 86400.) in
        let entry =
          {
            Ostov.Ratchet.violation;
            term =
              {
                Ostov.Ratchet.owner = by;
                reason;
                recovery;
                expires = Some (now + valid_for);
              };
          }
        in
        let* () = Ostov.Ratchet.validate (entry :: entries) in
        let oc = open_out baseline_path in
        output_string oc
          (Ostov_format.Codec.encode_baseline
             (List.sort compare (entry :: entries)));
        output_char oc '\n';
        close_out oc;
        Ok ()
      in
      match result with
      | Error message -> fail_usage message
      | Ok () -> ())

let verify_gate certificate_path policy_path dune_paths =
  match read_file certificate_path with
  | Error message -> fail_usage message
  | Ok certificate_text -> (
      match Ostov_format.Codec.decode_verdict_certificate certificate_text with
      | Error message -> fail_usage message
      | Ok certificate -> (
          match load_policy policy_path with
          | Error message -> fail_usage message
          | Ok (rules, graph_rules) -> (
              match extract_facts dune_paths with
              | Error message -> fail_usage message
              | Ok facts ->
                  let graph = Ostov.Graph.of_facts facts in
                  let policy_digest =
                    Ostov_format.Codec.policy_digest ~fact_rules:rules ~graph_rules
                  in
                  let verdict =
                    if Ostov.Graph.verify ~policy_digest certificate graph then
                      Ostov.Verdict.Holds
                    else
                      Ostov.Verdict.Refuted
                        "the certificate does not match the current facts and policy"
                  in
                  print_string
                    (Ostov.Report.json_with
                       ~subject:certificate.Ostov.Graph.graph_digest
                       ~provenance:(provenance ())
                       ~facts:(Ostov.Cert.of_facts facts)
                       verdict);
                  print_newline ();
                  exit (Ostov.Evidence.exit_code verdict))))

let policy_template =
  {|{"schema_version":1,"rules":[{"name":"stable core does not depend on the edges","because":"edit this: say what your architecture actually demands","relations":["imports"],"forbids":{"target_prefix":"EDIT-ME-"}}],"graph_rules":[{"name":"dependencies stay acyclic","because":"cycles make every change global","relations":["imports"],"demand":{"acyclic":true}},{"name":"shallow layers","because":"deep chains concentrate risk","relations":["imports"],"demand":{"levels_at_most":6}}]}|}

let baseline_template = {|{"schema_version":1,"entries":[]}|}

let write_if_absent path contents =
  if Sys.file_exists path then Error (path ^ " already exists")
  else (
    let oc = open_out path in
    output_string oc contents;
    output_char oc '\n';
    close_out oc;
    Ok ())

let init_command () =
  match
    ( write_if_absent "ostov-policy.json" policy_template,
      write_if_absent "ostov-baseline.json" baseline_template )
  with
  | Error message, _ | _, Error message -> (
      prerr_endline ("ostov: init refuses to overwrite: " ^ message);
      exit 2)
  | Ok (), Ok () -> ()

let split_options arguments =
  let rec go remaining files format baseline now =
    match remaining with
    | [] -> Ok (List.rev files, format, baseline, now)
    | "--format" :: value :: rest -> go rest files (Some value) baseline now
    | "--format" :: _ -> Error "--format needs a value"
    | "--baseline" :: file :: rest -> (
        match baseline with
        | Some _ -> Error "--baseline given twice"
        | None -> go rest files format (Some file) now)
    | "--baseline" :: _ -> Error "--baseline needs a file"
    | "--now" :: value :: rest -> (
        match int_of_string_opt value with
        | Some days -> go rest files format baseline (Some days)
        | None -> Error "--now needs an integer")
    | "--now" :: _ -> Error "--now needs an integer"
    | path :: rest -> go rest (path :: files) format baseline now
  in
  go arguments [] None None None

let run () =
  match Sys.argv with
  | [| _; "extract-scip"; index_path |] -> (
      match read_file index_path with
      | Error message -> fail_usage message
      | Ok text -> (
          match Ostov.Scip.of_json text with
          | Error message -> fail_usage message
          | Ok index ->
              print_string (Ostov_format.Codec.encode_facts (Ostov.Scip.facts index));
              print_newline ()))
  | [| _; "cert"; facts_path |] -> (
      match read_file facts_path with
      | Error message -> fail_usage message
      | Ok text -> (
          match Ostov_format.Codec.decode_facts text with
          | Error message -> fail_usage message
          | Ok facts ->
              print_string (Ostov_format.Codec.encode_certificate (Ostov.Cert.of_facts facts))))
  | [| _; "verify-cert"; certificate_path; facts_path |] -> (
      match (read_file certificate_path, read_file facts_path) with
      | Error message, _ | _, Error message -> fail_usage message
      | Ok certificate_text, Ok facts_text -> (
          match
            (Ostov_format.Codec.decode_certificate certificate_text, Ostov_format.Codec.decode_facts facts_text)
          with
          | Error message, _ | _, Error message -> fail_usage message
          | Ok certificate, Ok facts ->
              let verdict =
                if Ostov.Cert.verify certificate facts then
                  Ostov.Verdict.Holds
                else
                  Ostov.Verdict.Refuted "the certificate does not match the facts"
              in
              let record =
                {
                  Ostov.Evidence.command =
                    String.concat " " (Array.to_list Sys.argv);
                  subject = certificate;
                  verdict;
                  at = int_of_float (Unix.time ());
                }
              in
              print_string (Ostov_format.Codec.encode_evidence record);
              print_newline ();
              exit (Ostov.Evidence.exit_code verdict)))
  | [| _; "control"; manifest_path |] -> (
      match read_file manifest_path with
      | Error message -> fail_usage message
      | Ok text -> (
          match Ostov_format.Codec.decode_manifest text with
          | Error message -> fail_usage message
          | Ok manifest -> (
              match Ostov.Facts.validate_manifest manifest with
              | Error message -> fail_usage message
              | Ok () -> (
                  match Ostov.Control.synthesize manifest with
                  | Some violation -> print_string (Ostov_format.Codec.encode_fact violation)
                  | None -> (
                      prerr_endline
                        "ostov: the manifest sees every relation; nothing to \
                         synthesize";
                      exit 3)))))
  | [| _ |] ->
      Printf.printf "ostov 0.0.1 — typed relation graph, verdict lattice\n";
      Printf.printf "relations: %s\n"
        (String.concat " " (List.map Ostov.Relation.to_string Ostov.Relation.all))
  | argv -> (
      match Array.to_list argv with
      | _ :: "extract" :: dune_paths when dune_paths <> [] -> (
          match extract_facts dune_paths with
          | Error message -> fail_usage message
          | Ok facts ->
              print_string (Ostov_format.Codec.encode_facts facts);
              print_newline ())
      | _ :: "check" :: policy_path :: arguments when arguments <> [] -> (
          match split_options arguments with
          | Error message -> fail_usage message
          | Ok (dune_paths, format, baseline, now) -> (
              match dune_paths with
              | [] -> fail_usage "check needs at least one dune file"
              | _ -> gate policy_path dune_paths false format baseline now))
      | _ :: "certify" :: policy_path :: dune_paths when dune_paths <> [] ->
          gate policy_path dune_paths true None None None
      | _ :: "waive" :: baseline_path :: arguments when arguments <> [] ->
          waive_command baseline_path arguments
      | _ :: "waive" :: _ ->
          fail_usage "waive needs a baseline file and its options"
      | _ :: "verify-gate" :: certificate_path :: policy_path :: dune_paths
        when dune_paths <> [] ->
          verify_gate certificate_path policy_path dune_paths
      | _ :: "verify-gate" :: _ ->
          fail_usage
            "verify-gate needs a certificate, a policy and at least one dune file"
      | _ :: "init" :: [] -> init_command ()
      | _ :: "init" :: _ -> fail_usage "init takes no arguments"
      | _ :: ("extract" | "check" | "certify") :: _ ->
          fail_usage "missing arguments"
      | _ -> fail_usage "unknown command or wrong number of arguments")

let () =
  try run () with
  | Sys_error message | Failure message ->
      prerr_endline ("ostov: broken tool: " ^ message);
      exit 5
  | exn ->
      prerr_endline ("ostov: broken tool: " ^ Printexc.to_string exn);
      exit 5
