type step = Build | Test | Format_check | Mli_check
type step_result = { step : step; status : [ `Pass | `Fail ]; output : string }

let step_name = function
  | Build -> "build"
  | Test -> "test"
  | Format_check -> "format"
  | Mli_check -> "mli"

let read_all_channels (stdout, stdin, stderr) =
  close_out stdin;
  let buf = Buffer.create 4096 in
  let rec read_fd fd =
    let bytes = Bytes.create 4096 in
    let n = Unix.read fd bytes 0 4096 in
    if n > 0 then (
      Buffer.add_subbytes buf bytes 0 n;
      read_fd fd)
  in
  read_fd (Unix.descr_of_in_channel stdout);
  read_fd (Unix.descr_of_in_channel stderr);
  close_in stdout;
  close_in stderr;
  Buffer.contents buf

let run_cmd cmd args =
  let full_cmd = String.concat " " (cmd :: args) in
  let stdout, stdin, stderr =
    Unix.open_process_full full_cmd (Unix.environment ())
  in
  let output = read_all_channels (stdout, stdin, stderr) in
  let status = Unix.close_process_full (stdout, stdin, stderr) in
  let exit_code =
    match status with
    | Unix.WEXITED n -> n
    | Unix.WSIGNALED _ | Unix.WSTOPPED _ -> 1
  in
  (exit_code, output)

let pkg_arg packages =
  match packages with [] -> [] | pkgs -> [ "-p"; String.concat "," pkgs ]

let run_step ?(packages = []) ?(test_dirs = []) ~dune step =
  let cmd, args, dirs =
    match step with
    | Build -> (dune, "build" :: pkg_arg packages, [])
    | Test ->
        if test_dirs <> [] then (dune, "runtest" :: test_dirs, [])
        else (dune, "test" :: pkg_arg packages, [])
    | Format_check -> (dune, "build" :: "@fmt" :: pkg_arg packages, [])
    | Mli_check -> (dune, [], packages)
  in
  let code, output =
    match step with
    | Mli_check ->
        let missing = Check_mli.run_recursive dirs in
        if missing = [] then (0, "")
        else
          let buf = Buffer.create 256 in
          List.iter
            (fun { Check_mli.ml_path; mli_path } ->
              Buffer.add_string buf (Printf.sprintf "Missing: %s\n" mli_path))
            missing;
          (1, Buffer.contents buf)
    | _ -> run_cmd cmd args
  in
  { step; status = (if code = 0 then `Pass else `Fail); output }

let run_all ~dune =
  let steps = [ Build; Test; Format_check; Mli_check ] in
  List.map (run_step ~dune) steps

let format_result r =
  let icon = match r.status with `Pass -> "✅" | `Fail -> "❌" in
  let name = step_name r.step in
  match r.status with
  | `Pass -> Printf.sprintf "%s  %s passed" icon name
  | `Fail ->
      let out =
        if String.length r.output > 200 then String.sub r.output 0 200 ^ "..."
        else r.output
      in
      Printf.sprintf "%s  %s failed\n   %s" icon name out

let has_failures results = List.exists (fun r -> r.status = `Fail) results
