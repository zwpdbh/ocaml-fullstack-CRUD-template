open Cmdliner

let find_dune () =
  let paths =
    match Sys.getenv_opt "PATH" with
    | Some p -> String.split_on_char ':' p
    | None -> []
  in
  let rec check = function
    | [] -> "opam exec -- dune"
    | dir :: rest ->
        let candidate = Filename.concat dir "dune" in
        if Sys.file_exists candidate then candidate else check rest
  in
  check paths

let dune_cmd =
  let doc = "Path to the dune executable." in
  Arg.(value & opt (some string) None & info [ "dune" ] ~docv:"PATH" ~doc)

let project_packages =
  [
    "octopus-core";
    "octopus-server";
    "octopus-web";
    "octopus-gui";
    "dream-mcp";
    "octopus-dev";
  ]

let exists_dir dir = Sys.file_exists dir && Sys.is_directory dir

let project_mli_dirs =
  List.filter exists_dir
    [
      "packages/octopus-core/src";
      "packages/octopus-server/src";
      "packages/octopus-web/src";
      "packages/octopus-gui/src";
      "packages/dream-mcp/src";
      "packages/octopus-dev/src";
    ]

let project_test_dirs =
  List.filter exists_dir
    [
      "packages/octopus-core/test";
      "packages/octopus-server/test";
      "packages/dream-mcp/test";
      "packages/octopus-dev/test";
    ]

let learn_packages = [ "learn-ocaml" ]
let learn_mli_dirs = List.filter exists_dir [ "packages/learn-ocaml/src" ]
let learn_test_dirs = [ "packages/learn-ocaml/test" ]
let all_packages = project_packages @ learn_packages
let all_mli_dirs = project_mli_dirs @ learn_mli_dirs

let run_checks ~dune_opt ~packages ~mli_dirs ?(test_dirs = []) label =
  let dune = match dune_opt with Some d -> d | None -> find_dune () in
  Printf.printf "🔍 Running %s quality checks (dune: %s)...\n\n" label dune;
  let build_result = Quality.run_step ~packages ~dune Quality.Build in
  let test_result = Quality.run_step ~packages ~test_dirs ~dune Quality.Test in
  let format_result = Quality.run_step ~packages ~dune Quality.Format_check in
  let mli_result =
    Quality.run_step ~packages:mli_dirs ~dune Quality.Mli_check
  in
  let results = [ build_result; test_result; format_result; mli_result ] in
  List.iter (fun r -> Printf.printf "%s\n" (Quality.format_result r)) results;
  if Quality.has_failures results then (
    Printf.printf "\n💥 %s quality checks failed.\n" label;
    exit 1)
  else Printf.printf "\n✅ %s quality checks passed.\n" label

let check_project_cmd =
  let run dune_opt =
    run_checks ~dune_opt ~packages:project_packages ~mli_dirs:project_mli_dirs
      ~test_dirs:project_test_dirs "project"
  in
  let term = Term.(const run $ dune_cmd) in
  let info =
    Cmd.info "check-project"
      ~doc:"Run quality checks on Octopus project packages only."
  in
  Cmd.v info term

let check_learn_cmd =
  let run dune_opt =
    run_checks ~dune_opt ~packages:learn_packages ~mli_dirs:learn_mli_dirs
      ~test_dirs:learn_test_dirs "learn"
  in
  let term = Term.(const run $ dune_cmd) in
  let info =
    Cmd.info "check-learn"
      ~doc:"Run quality checks on the learn-ocaml package only."
  in
  Cmd.v info term

let check_all_cmd =
  let run dune_opt =
    run_checks ~dune_opt ~packages:all_packages ~mli_dirs:all_mli_dirs "all"
  in
  let term = Term.(const run $ dune_cmd) in
  let info =
    Cmd.info "check-all"
      ~doc:"Run quality checks on all packages (project + learn)."
  in
  Cmd.v info term

(* Legacy "check" alias that checks all packages *)
let check_legacy_cmd =
  let run dune_opt =
    run_checks ~dune_opt ~packages:all_packages ~mli_dirs:all_mli_dirs "all"
  in
  let term = Term.(const run $ dune_cmd) in
  let info = Cmd.info "check" ~doc:"Alias for check-all." in
  Cmd.v info term

let check_mli_cmd =
  let run dirs =
    let dirs = if dirs = [] then project_mli_dirs else dirs in
    Printf.printf "🔍 Checking for missing .mli files...\n\n";
    let missing = Check_mli.run_recursive dirs in
    if missing = [] then Printf.printf "✅ All modules have .mli files.\n"
    else (
      List.iter
        (fun { Check_mli.ml_path; mli_path } ->
          Printf.printf "❌ Missing: %s\n" ml_path)
        missing;
      Printf.printf "\n💥 %d missing .mli file(s).\n" (List.length missing);
      exit 1)
  in
  let dirs =
    Arg.(
      value & pos_all string []
      & info [] ~docv:"DIR" ~doc:"Directories to scan.")
  in
  let term = Term.(const run $ dirs) in
  let info =
    Cmd.info "check-mli"
      ~doc:"Check that every .ml file has a corresponding .mli."
  in
  Cmd.v info term

let check_build_cmd =
  let run dune_opt =
    let dune = match dune_opt with Some d -> d | None -> find_dune () in
    let r = Quality.run_step ~packages:project_packages ~dune Quality.Build in
    Printf.printf "%s\n" (Quality.format_result r);
    if r.status = `Fail then exit 1
  in
  let term = Term.(const run $ dune_cmd) in
  let info = Cmd.info "check-build" ~doc:"Build project packages." in
  Cmd.v info term

let check_test_cmd =
  let run dune_opt =
    let dune = match dune_opt with Some d -> d | None -> find_dune () in
    let r = Quality.run_step ~packages:project_packages ~dune Quality.Test in
    Printf.printf "%s\n" (Quality.format_result r);
    if r.status = `Fail then exit 1
  in
  let term = Term.(const run $ dune_cmd) in
  let info = Cmd.info "check-test" ~doc:"Run project tests." in
  Cmd.v info term

let check_format_cmd =
  let run dune_opt =
    let dune = match dune_opt with Some d -> d | None -> find_dune () in
    let r =
      Quality.run_step ~packages:project_packages ~dune Quality.Format_check
    in
    Printf.printf "%s\n" (Quality.format_result r);
    if r.status = `Fail then exit 1
  in
  let term = Term.(const run $ dune_cmd) in
  let info = Cmd.info "check-format" ~doc:"Check project code formatting." in
  Cmd.v info term

let () =
  let doc = "Development tooling for the Octopus project." in
  let sdocs = Manpage.s_common_options in
  let man =
    [
      `S Manpage.s_description;
      `P
        "Runs quality checks, enforces conventions, and provides developer \
         utilities.";
      `S Manpage.s_commands;
      `S Manpage.s_examples;
      `Pre
        "octopus-dev check-project\n\
         octopus-dev check-learn\n\
         octopus-dev check-all";
    ]
  in
  let info = Cmd.info "octopus-dev" ~version:"0.1.0" ~doc ~sdocs ~man in
  let default =
    Term.(ret (const (fun () -> `Help (`Pager, None)) $ const ()))
  in
  Cmd.group ~default info
    [
      check_project_cmd;
      check_learn_cmd;
      check_all_cmd;
      check_legacy_cmd;
      check_mli_cmd;
      check_build_cmd;
      check_test_cmd;
      check_format_cmd;
    ]
  |> Cmd.eval |> exit
