open Cmdliner

let string_of_error = function
  | `Db_error msg -> "DB error: " ^ msg
  | `Io_error msg -> "IO error: " ^ msg
  | `Parse_error msg -> "Parse error: " ^ msg
  | `Checksum_mismatch msg -> "Checksum mismatch: " ^ msg

(* Common arguments *)

let migrations_dir =
  let doc = "Directory containing migration SQL files." in
  Arg.(
    value
    & opt string "packages/octopus-server/priv/migrations"
    & info [ "m"; "migrations-dir" ] ~docv:"DIR" ~doc)

let seeds_dir =
  let doc = "Directory containing seed SQL files." in
  Arg.(
    value
    & opt string "packages/octopus-server/priv/seeds"
    & info [ "s"; "seeds-dir" ] ~docv:"DIR" ~doc)

let db_uri =
  let doc = "Database connection URI." in
  let env = Cmd.Env.info "DATABASE_URL" in
  Arg.(
    value
    & opt string "postgresql://postgres:postgres@localhost:5433/postgres"
    & info [ "d"; "database" ] ~env ~docv:"URI" ~doc)

(* Subcommands *)

let create_cmd =
  let name =
    Arg.(
      required
      & pos 0 (some string) None
      & info [] ~docv:"NAME" ~doc:"Migration name, e.g. create_workflows_table")
  in
  let run name migrations_dir db_uri =
    match Lwt_main.run (Migrate.create ~name ~migrations_dir ()) with
    | Ok version -> Printf.printf "✅ Created migration %s\n" version
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ name $ migrations_dir $ db_uri) in
  let info =
    Cmd.info "create" ~doc:"Create a new timestamped migration file pair."
  in
  Cmd.v info term

let new_cmd =
  let name =
    Arg.(
      required
      & pos 0 (some string) None
      & info [] ~docv:"NAME" ~doc:"Migration name, e.g. create_workflows_table")
  in
  let run name migrations_dir db_uri =
    match Lwt_main.run (Migrate.create ~name ~migrations_dir ()) with
    | Ok version -> Printf.printf "✅ Created migration %s\n" version
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ name $ migrations_dir $ db_uri) in
  let info =
    Cmd.info "new" ~doc:"Alias for create. Generate a new migration file pair."
  in
  Cmd.v info term

let status_cmd =
  let run migrations_dir db_uri =
    match Lwt_main.run (Migrate.status ~migrations_dir ~db_uri ()) with
    | Ok () -> ()
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ migrations_dir $ db_uri) in
  let info = Cmd.info "status" ~doc:"Show applied and pending migrations." in
  Cmd.v info term

let up_cmd =
  let run migrations_dir db_uri =
    match Lwt_main.run (Migrate.up ~migrations_dir ~db_uri ()) with
    | Ok () -> ()
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ migrations_dir $ db_uri) in
  let info = Cmd.info "up" ~doc:"Apply all pending migrations." in
  Cmd.v info term

let down_cmd =
  let count =
    let doc = "Number of migrations to roll back." in
    Arg.(value & opt int 1 & info [ "c"; "count" ] ~docv:"N" ~doc)
  in
  let run count migrations_dir db_uri =
    match Lwt_main.run (Migrate.down ~count ~migrations_dir ~db_uri ()) with
    | Ok () -> ()
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ count $ migrations_dir $ db_uri) in
  let info = Cmd.info "down" ~doc:"Roll back migrations." in
  Cmd.v info term

let seed_cmd =
  let run seeds_dir db_uri =
    match Lwt_main.run (Migrate.seed ~seeds_dir ~db_uri ()) with
    | Ok () -> ()
    | Error e ->
        Printf.eprintf "❌ %s\n" (string_of_error e);
        exit 1
  in
  let term = Term.(const run $ seeds_dir $ db_uri) in
  let info =
    Cmd.info "seed" ~doc:"Execute all seed SQL files in alphabetical order."
  in
  Cmd.v info term

(* Main entry point *)

let () =
  let doc = "Database migration tool for Octopus." in
  let sdocs = Manpage.s_common_options in
  let man =
    [
      `S Manpage.s_description;
      `P "Manages schema evolution through timestamped SQL migration files.";
      `P
        "Migration files live in priv/migrations/ as .up.sql and .down.sql \
         pairs.";
      `S Manpage.s_commands;
      `S Manpage.s_environment;
      `P
        "$(b,DATABASE_URL) — Database connection URI (default: \
         postgresql://postgres:postgres@localhost:5433/postgres)";
      `S Manpage.s_examples;
      `Pre
        "octopus-migrate new add_workflows_table\n\
         octopus-migrate status\n\
         octopus-migrate up\n\
         octopus-migrate down --count 1\n\
         octopus-migrate seed";
    ]
  in
  let info = Cmd.info "octopus-migrate" ~version:"0.1.0" ~doc ~sdocs ~man in
  let default =
    Term.(ret (const (fun () -> `Help (`Pager, None)) $ const ()))
  in
  Cmd.group ~default info
    [ create_cmd; new_cmd; status_cmd; up_cmd; down_cmd; seed_cmd ]
  |> Cmd.eval |> exit
