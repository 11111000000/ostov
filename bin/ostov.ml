let () =
  Printf.printf "ostov 0.0.1 — typed relation graph, verdict lattice\n";
  Printf.printf "relations: %s\n"
    (String.concat " " (List.map Ostov.Relation.to_string Ostov.Relation.all))
