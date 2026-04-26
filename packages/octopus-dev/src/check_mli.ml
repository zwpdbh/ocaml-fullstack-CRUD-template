type missing = { ml_path : string; mli_path : string }

let check_file ml_path =
  let dir = Filename.dirname ml_path in
  let base = Filename.basename ml_path in
  if Filename.check_suffix base ".ml" then
    let mli_name = Filename.chop_suffix base ".ml" ^ ".mli" in
    let mli_path = Filename.concat dir mli_name in
    if Sys.file_exists mli_path then None else Some { ml_path; mli_path }
  else None

let scan_dir dir =
  if not (Sys.file_exists dir && Sys.is_directory dir) then []
  else
    let entries = Sys.readdir dir in
    Array.fold_left
      (fun acc entry ->
        let path = Filename.concat dir entry in
        match check_file path with Some m -> m :: acc | None -> acc)
      [] entries
    |> List.rev

let rec scan_dir_recursive dir =
  if not (Sys.file_exists dir && Sys.is_directory dir) then []
  else
    let entries = Sys.readdir dir in
    Array.fold_left
      (fun acc entry ->
        let path = Filename.concat dir entry in
        if
          Sys.file_exists path && Sys.is_directory path
          && not (String.starts_with ~prefix:"." entry)
        then scan_dir_recursive path @ acc
        else match check_file path with Some m -> m :: acc | None -> acc)
      [] entries

let run dirs = List.concat_map scan_dir dirs
let run_recursive dirs = List.concat_map scan_dir_recursive dirs
