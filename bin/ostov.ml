(* The CLI of Ostov: thin I/O over the pure domain. The commands keep
   the mathc-compatible exit codes of ADR 0005: 0 holds, 1 refuted,
   2 invocation error, 3 unknown, 5 the tool itself broke. *)

let usage =
  "usage: ostov cert <facts.json>\n\
   \  ostov extract <dune-file>\n\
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

let run () =
  match Sys.argv with
  | [| _; "extract"; dune_path |] -> (
      match read_file dune_path with
      | Error message -> fail_usage message
      | Ok text -> (
          match Ostov.Extractor.facts text with
          | Error message -> fail_usage message
          | Ok facts ->
              print_string (Ostov_format.Codec.encode_facts facts);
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
  | _ -> fail_usage "unknown command or wrong number of arguments"

let () =
  try run () with
  | Sys_error message | Failure message ->
      prerr_endline ("ostov: broken tool: " ^ message);
      exit 5
  | exn ->
      prerr_endline ("ostov: broken tool: " ^ Printexc.to_string exn);
      exit 5
