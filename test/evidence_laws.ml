open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let samples =
  [ Verdict.Holds;
    Verdict.Refuted "a";
    Verdict.Unknown "u";
    Verdict.Exempt "e" ]

let subject = Ostov.Cert.of_facts []

let record =
  {
    Evidence.command = "ostov verify-cert certificate.json facts.json";
    subject;
    verdict = Verdict.Holds;
    at = 100;
  }

let () =
  check "holds exits 0" (Evidence.exit_code Verdict.Holds = 0);
  check "exempt exits 0" (Evidence.exit_code (Verdict.Exempt "e") = 0);
  check "refuted exits 1" (Evidence.exit_code (Verdict.Refuted "a") = 1);
  check "unknown exits 3" (Evidence.exit_code (Verdict.Unknown "u") = 3);
  check "the exit code is one of the mathc codes"
    (List.for_all
       (fun verdict -> List.mem (Evidence.exit_code verdict) [ 0; 1; 3 ])
       samples);
  check "only a passing verdict exits 0"
    (List.for_all
       (fun verdict ->
         (Evidence.exit_code verdict = 0) = Verdict.passes verdict)
       samples);
  check "a valid record validates" (Evidence.validate record = Ok ());
  check "an empty command is rejected"
    (Evidence.validate { record with Evidence.command = "" }
     = Error "command is empty");
  check "a negative clock is rejected"
    (Evidence.validate { record with Evidence.at = -1 }
     = Error "at is negative");
  if !failures = 0 then print_endline "evidence-laws: PASS"
  else begin
    Printf.printf "evidence-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
