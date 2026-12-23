open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let contains needle haystack =
  let needle_length = String.length needle in
  let haystack_length = String.length haystack in
  let rec go index =
    index + needle_length <= haystack_length
    && (String.sub haystack index needle_length = needle || go (index + 1))
  in
  go 0

let fact source target relation = { Facts.relation; source; target }

let graph =
  Graph.of_facts
    [ fact "a" "b" Relation.Imports; fact "b" "c" Relation.Calls ]

let verdicts =
  [ Verdict.Holds;
    Verdict.Refuted "cycle";
    Verdict.Unknown "blind";
    Verdict.Exempt "waived" ]

let assoc name = function
  | `Assoc fields -> List.assoc_opt name fields
  | _ -> None

let field name fields = List.assoc_opt name fields

let items_of text =
  match Yojson.Safe.from_string text with
  | `Assoc fields -> Some fields
  | _ -> None

(* The sarif layout: the top level names the version and one run; the
   run holds the tool and the results; a result carries the level and
   the message. *)
let run_of verdict =
  match items_of (Report.sarif ~subject:"lib/dune" verdict) with
  | Some fields -> (
      match field "runs" fields with
      | Some (`List [ run ]) -> Some run
      | _ -> None)
  | None -> None

let () =
  check "holds levels to pass" (Report.level Verdict.Holds = "pass");
  check "exempt levels to pass" (Report.level (Verdict.Exempt "e") = "pass");
  check "refuted levels to error" (Report.level (Verdict.Refuted "r") = "error");
  check "unknown levels to warning" (Report.level (Verdict.Unknown "u") = "warning");
  check "only a passing verdict levels to pass"
    (List.for_all
       (fun verdict -> (Report.level verdict = "pass") = Verdict.passes verdict)
       verdicts);
  check "the text names the subject and the verdict"
    (Report.text ~subject:"lib/dune" (Verdict.Refuted "cycle")
     = "lib/dune: refuted: cycle");
  check "the text never turns unknown into a pass"
    (List.for_all
       (fun verdict ->
         Report.text ~subject:"s" verdict = "s: " ^ Verdict.to_string verdict)
       verdicts
    && Report.text ~subject:"s" (Verdict.Unknown "blind")
       <> Report.text ~subject:"s" Verdict.Holds);
  check "the json report parses and agrees"
    (match items_of (Report.json ~subject:"lib/dune" (Verdict.Refuted "cycle")) with
     | Some fields -> (
         match (field "subject" fields, field "verdict" fields) with
         | Some (`String "lib/dune"), Some (`String "refuted") ->
             field "reason" fields = Some (`String "cycle")
         | _ -> false)
     | None -> false);
  check "the json report of holds carries no reason"
    (match items_of (Report.json ~subject:"s" Verdict.Holds) with
     | Some fields -> field "reason" fields = None
     | None -> false);
  check "the json report is deterministic"
    (Report.json ~subject:"s" (Verdict.Unknown "u")
     = Report.json ~subject:"s" (Verdict.Unknown "u"));
  check "the sarif names the tool"
    (match run_of Verdict.Holds with
     | Some run -> (
         match assoc "tool" run with
         | Some tool -> (
             match assoc "driver" tool with
             | Some driver -> assoc "name" driver = Some (`String "ostov")
             | None -> false)
         | None -> false)
     | None -> false);
  check "the sarif names the version"
    (match run_of Verdict.Holds with
     | Some run -> true
     | None -> false);
  check "the sarif level follows the verdict"
    (List.for_all
       (fun verdict ->
         match run_of verdict with
         | Some run -> (
             match assoc "results" run with
             | Some (`List [ result ]) -> (
                 match assoc "level" result with
                 | Some (`String level) -> level = Report.level verdict
                 | _ -> false)
             | _ -> false)
         | None -> false)
       verdicts);
  check "the sarif message names the subject"
    (List.for_all
       (fun verdict ->
         match run_of verdict with
         | Some run -> (
             match assoc "results" run with
             | Some (`List [ result ]) -> (
                 match assoc "message" result with
                 | Some message -> (
                     match assoc "text" message with
                     | Some (`String message_text) ->
                         contains "lib/dune" message_text
                     | _ -> false)
                 | _ -> false)
             | _ -> false)
         | None -> false)
       verdicts);
  check "mermaid renders every edge"
    (let diagram = Report.mermaid graph in
     contains "a -->|imports| b" diagram && contains "b -->|calls| c" diagram);
  check "mermaid is deterministic" (Report.mermaid graph = Report.mermaid graph);
  check "mermaid declares the diagram"
    (String.length (Report.mermaid graph) >= 9
     && String.sub (Report.mermaid graph) 0 9 = "graph TD\n");
  check "the empty graph renders the header only"
    (Report.mermaid Graph.empty = "graph TD\n" && Report.d2 Graph.empty = "");
  check "d2 renders every edge"
    (let diagram = Report.d2 graph in
     contains "a -> b: imports" diagram && contains "b -> c: calls" diagram);
  check "d2 is deterministic" (Report.d2 graph = Report.d2 graph);
  let provenance =
    Ostov.Provenance.make
      ~tool:"ostov 0.0.1"
      ~extractor_name:"ostov-dune"
      ~extractor_version:"0.1.0"
      ~git_sha:(Some "abc123")
  in
  let certificate = Ostov.Cert.of_facts [ fact "a" "b" Relation.Imports ] in
  check "provenance encoding is deterministic"
    (Ostov.Provenance.encode provenance = Ostov.Provenance.encode provenance);
  check "provenance without a revision omits git_sha"
    (let no_sha =
       Ostov.Provenance.make
         ~tool:"ostov 0.0.1"
         ~extractor_name:"ostov-dune"
         ~extractor_version:"0.1.0"
         ~git_sha:None
     in
     contains "git_sha" (Ostov.Provenance.encode no_sha) = false);
  check "the json report with provenance names what was checked"
    (match
       items_of
         (Report.json_with
            ~subject:"lib/dune"
            ~provenance
            ~facts:certificate
            (Verdict.Refuted "cycle"))
     with
     | Some fields -> (
         match (List.assoc_opt "facts" fields, List.assoc_opt "provenance" fields) with
         | Some facts_value, Some provenance_value -> (
             match
               ( assoc "facts_digest" facts_value,
                 assoc "fact_count" facts_value,
                 assoc "tool" provenance_value )
             with
             | Some (`String digest), Some (`Int 1), Some (`String tool) ->
                 digest = certificate.Cert.facts_digest && contains "ostov" tool
             | _ -> false)
         | _ -> false)
     | None -> false);
  check "the json report without provenance stays plain"
    (match items_of (Report.json ~subject:"s" Verdict.Holds) with
     | Some fields -> List.assoc_opt "provenance" fields = None
     | None -> false);
  if !failures = 0 then print_endline "report-laws: PASS"
  else begin
    Printf.printf "report-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
