type outcome =
  | Invalid_subject
  | Subject_unchanged
  | Proven
  | Not_sensitive

let apply subject violation = violation :: subject

let carries subject violation = List.mem violation subject

let synthesize manifest =
  match
    List.find_opt (fun relation -> not (Facts.supports manifest relation))
      Relation.all
  with
  | None -> None
  | Some relation ->
      Some
        {
          Facts.relation;
          source = "ostov-control://synthesized";
          target = manifest.extractor;
        }

let prove checker subject violation =
  if not (Verdict.passes (checker subject)) then Invalid_subject
  else if carries subject violation then Subject_unchanged
  else if Verdict.passes (checker (apply subject violation)) then Not_sensitive
  else Proven
