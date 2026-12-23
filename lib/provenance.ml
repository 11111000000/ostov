type t = {
  tool : string;
  extractor_name : string;
  extractor_version : string;
  git_sha : string option;
}

let make ~tool ~extractor_name ~extractor_version ~git_sha =
  { tool; extractor_name; extractor_version; git_sha }

let to_json t =
  let base =
    [
      ("tool", `String t.tool);
      ( "extractor",
        `Assoc
          [
            ("name", `String t.extractor_name);
            ("version", `String t.extractor_version);
          ] );
    ]
  in
  let fields =
    match t.git_sha with
    | Some sha -> base @ [ ("git_sha", `String sha) ]
    | None -> base
  in
  `Assoc fields

let encode t = Yojson.Safe.to_string (to_json t)
