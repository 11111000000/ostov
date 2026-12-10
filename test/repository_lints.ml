(* The shape of the repository: every module of the core declares its
   interface, so its contract is reviewable without its implementation,
   and the relation vocabulary stays the closed set the axioms name. *)

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let root =
  let rec up dir =
    if Sys.file_exists (Filename.concat dir "dune-project") then dir
    else
      let parent = Filename.dirname dir in
      if parent = dir then
        failwith "dune-project not found above the executable"
      else up parent
  in
  up (Filename.dirname (Filename.dirname Sys.executable_name))

let () =
  let lib = Filename.concat root "lib" in
  let entries = Array.to_list (Sys.readdir lib) in
  let sources =
    List.filter (fun name -> Filename.check_suffix name ".ml") entries
  in
  List.iter
    (fun name ->
      let interface = name ^ "i" in
      check (name ^ " has " ^ interface)
        (Sys.file_exists (Filename.concat lib interface)))
    sources;
  check "the core has modules" (List.length sources >= 2);
  check "the relation vocabulary is closed"
    (List.length Ostov.Relation.all = 5);
  if !failures = 0 then print_endline "repository-lints: PASS"
  else begin
    Printf.printf "repository-lints: %d failure(s)\n%!" !failures;
    exit 1
  end
