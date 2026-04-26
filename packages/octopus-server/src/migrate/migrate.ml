open Lwt.Syntax

let ( let** ) x f =
  let* r = x in
  match r with Ok v -> f v | Error e -> Lwt.return_error e

type error =
  [ `Db_error of string
  | `Io_error of string
  | `Parse_error of string
  | `Checksum_mismatch of string ]

type migration = {
  version : string;
  name : string;
  up_path : string;
  down_path : string;
}

module String_set = Set.Make (String)
module String_map = Map.Make (String)

let take n lst =
  let rec aux n acc = function
    | _ when n <= 0 -> List.rev acc
    | [] -> List.rev acc
    | x :: xs -> aux (n - 1) (x :: acc) xs
  in
  aux n [] lst

(* --------------------------------------------------------------------------- *)
(* Checksums *)

let checksum_of_string s = Digest.to_hex (Digest.string s)

let checksum_of_file path =
  Lwt.catch
    (fun () ->
      let* content = Lwt_io.with_file ~mode:Lwt_io.Input path Lwt_io.read in
      Lwt.return_ok (checksum_of_string content))
    (fun exn -> Lwt.return_error (`Io_error (Printexc.to_string exn)))

(* --------------------------------------------------------------------------- *)
(* DB operations *)

let migration_table_sql =
  {|CREATE TABLE IF NOT EXISTS schema_migrations (
    version VARCHAR(255) PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    checksum VARCHAR(64),
    applied_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
)|}

let add_checksum_column_sql =
  {|ALTER TABLE schema_migrations
    ADD COLUMN IF NOT EXISTS checksum VARCHAR(64)
|}

let ensure_table (module Conn : Caqti_lwt.CONNECTION) =
  let req =
    Caqti_request.Infix.(
      (Caqti_type.unit ->. Caqti_type.unit) ~oneshot:true migration_table_sql)
  in
  let* result = Conn.exec req () in
  match result with
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))
  | Ok () -> (
      let req =
        Caqti_request.Infix.(
          (Caqti_type.unit ->. Caqti_type.unit)
            ~oneshot:true add_checksum_column_sql)
      in
      let* result = Conn.exec req () in
      match result with
      | Ok () -> Lwt.return_ok ()
      | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e)))

let applied_migrations (module Conn : Caqti_lwt.CONNECTION) =
  let req =
    Caqti_request.Infix.(
      (Caqti_type.unit ->* Caqti_type.(t3 string string (option string)))
        ~oneshot:true
        "SELECT version, name, checksum FROM schema_migrations ORDER BY version")
  in
  let* result = Conn.collect_list req () in
  match result with
  | Ok rows -> Lwt.return_ok rows
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))

let exec_sql (module Conn : Caqti_lwt.CONNECTION) sql =
  let req =
    Caqti_request.Infix.(
      (Caqti_type.unit ->. Caqti_type.unit) ~oneshot:true sql)
  in
  let* result = Conn.exec req () in
  match result with
  | Ok () -> Lwt.return_ok ()
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))

let record_migration (module Conn : Caqti_lwt.CONNECTION) migration checksum =
  let req =
    Caqti_request.Infix.(
      (Caqti_type.(t3 string string string) ->. Caqti_type.unit)
        ~oneshot:true
        "INSERT INTO schema_migrations (version, name, checksum) VALUES ($1, \
         $2, $3)")
  in
  let* result = Conn.exec req (migration.version, migration.name, checksum) in
  match result with
  | Ok () -> Lwt.return_ok ()
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))

let remove_migration (module Conn : Caqti_lwt.CONNECTION) version =
  let req =
    Caqti_request.Infix.(
      (Caqti_type.string ->. Caqti_type.unit)
        ~oneshot:true "DELETE FROM schema_migrations WHERE version = $1")
  in
  let* result = Conn.exec req version in
  match result with
  | Ok () -> Lwt.return_ok ()
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))

(* --------------------------------------------------------------------------- *)
(* File operations *)

let read_file path =
  Lwt.catch
    (fun () ->
      let* content = Lwt_io.with_file ~mode:Lwt_io.Input path Lwt_io.read in
      Lwt.return_ok content)
    (fun exn -> Lwt.return_error (`Io_error (Printexc.to_string exn)))

let parse_migration_name filename =
  let base = Filename.basename filename in
  match String.split_on_char '_' base with
  | version :: rest when rest <> [] ->
      let rest_str = String.concat "_" rest in
      let name =
        rest_str |> Filename.remove_extension |> Filename.remove_extension
      in
      if String.for_all (fun c -> c >= '0' && c <= '9') version && name <> ""
      then Some (version, name)
      else None
  | _ -> None

let list_migrations migrations_dir =
  Lwt.catch
    (fun () ->
      let* entries =
        Lwt_unix.files_of_directory migrations_dir |> Lwt_stream.to_list
      in
      let up_files =
        List.filter (fun f -> Filename.check_suffix f ".up.sql") entries
        |> List.sort String.compare
      in
      let migrations =
        List.filter_map
          (fun up_file ->
            match parse_migration_name up_file with
            | Some (version, name) ->
                let up_path = Filename.concat migrations_dir up_file in
                let down_file = version ^ "_" ^ name ^ ".down.sql" in
                let down_path = Filename.concat migrations_dir down_file in
                Some { version; name; up_path; down_path }
            | None -> None)
          up_files
      in
      Lwt.return_ok migrations)
    (fun exn -> Lwt.return_error (`Io_error (Printexc.to_string exn)))

(* --------------------------------------------------------------------------- *)
(* Result-aware iteration *)

let iter_result f xs =
  let rec aux = function
    | [] -> Lwt.return_ok ()
    | x :: rest -> (
        let* result = f x in
        match result with Ok () -> aux rest | Error e -> Lwt.return_error e)
  in
  aux xs

(* --------------------------------------------------------------------------- *)
(* Migration execution *)

let run_migration (module Conn : Caqti_lwt.CONNECTION) ~direction migration =
  let path =
    match direction with
    | `Up -> migration.up_path
    | `Down -> migration.down_path
  in
  let* sql = read_file path in
  match sql with
  | Error e -> Lwt.return_error e
  | Ok sql -> (
      let* result = exec_sql (module Conn) sql in
      match result with
      | Error e -> Lwt.return_error e
      | Ok () -> (
          let* migration_result =
            match direction with
            | `Up -> (
                let* checksum = checksum_of_file migration.up_path in
                match checksum with
                | Error e -> Lwt.return_error e
                | Ok checksum ->
                    record_migration (module Conn) migration checksum)
            | `Down -> remove_migration (module Conn) migration.version
          in
          match migration_result with
          | Ok () -> Lwt.return_ok ()
          | Error e -> Lwt.return_error e))

let with_connection db_uri f =
  let uri = Uri.of_string db_uri in
  let* conn_result = Caqti_lwt_unix.connect uri in
  match conn_result with
  | Error e -> Lwt.return_error (`Db_error (Caqti_error.show e))
  | Ok (module Conn : Caqti_lwt.CONNECTION) ->
      let* result = f (module Conn : Caqti_lwt.CONNECTION) in
      let* () = Conn.disconnect () in
      Lwt.return result

(* --------------------------------------------------------------------------- *)
(* Public API *)

let create ~name ~migrations_dir () =
  let now = Unix.gettimeofday () in
  let tm = Unix.localtime now in
  let version =
    Printf.sprintf "%04d%02d%02d%02d%02d%02d" (tm.tm_year + 1900)
      (tm.tm_mon + 1) tm.tm_mday tm.tm_hour tm.tm_min tm.tm_sec
  in
  let up_path =
    Filename.concat migrations_dir (version ^ "_" ^ name ^ ".up.sql")
  in
  let down_path =
    Filename.concat migrations_dir (version ^ "_" ^ name ^ ".down.sql")
  in
  Lwt.catch
    (fun () ->
      let header_up =
        Printf.sprintf "-- Migration: %s\n-- Created at: %s\n\n" name version
      in
      let header_down =
        Printf.sprintf "-- Rollback: %s\n-- Created at: %s\n\n" name version
      in
      let* () =
        Lwt_io.with_file ~mode:Lwt_io.Output up_path (fun ch ->
            Lwt_io.write ch header_up)
      in
      let* () =
        Lwt_io.with_file ~mode:Lwt_io.Output down_path (fun ch ->
            Lwt_io.write ch header_down)
      in
      Lwt.return_ok version)
    (fun exn -> Lwt.return_error (`Io_error (Printexc.to_string exn)))

let status ~migrations_dir ~db_uri () =
  with_connection db_uri (fun conn ->
      let** () = ensure_table conn in
      let* migrations = list_migrations migrations_dir in
      match migrations with
      | Error e -> Lwt.return_error e
      | Ok migrations -> (
          let* applied_rows = applied_migrations conn in
          match applied_rows with
          | Error e -> Lwt.return_error e
          | Ok applied_rows ->
              let applied_map =
                List.fold_left
                  (fun acc (version, name, _checksum) ->
                    String_map.add version name acc)
                  String_map.empty applied_rows
              in
              let* drifts =
                Lwt_list.fold_left_s
                  (fun acc m ->
                    match
                      List.find_opt
                        (fun (v, _, _) -> v = m.version)
                        applied_rows
                    with
                    | None -> Lwt.return acc
                    | Some (_, _, stored_checksum) -> (
                        let* current = checksum_of_file m.up_path in
                        match current with
                        | Error _ -> Lwt.return acc
                        | Ok current_checksum ->
                            if Some current_checksum <> stored_checksum then
                              Lwt.return ((m.version, m.name) :: acc)
                            else Lwt.return acc))
                  [] migrations
              in
              let drift_set =
                List.fold_left
                  (fun s (v, _) -> String_set.add v s)
                  String_set.empty drifts
              in
              List.iter
                (fun m ->
                  let is_applied = String_map.mem m.version applied_map in
                  let is_drift = String_set.mem m.version drift_set in
                  let status =
                    if is_drift then "⚠️  DRIFT"
                    else if is_applied then "✅ applied"
                    else "⏳ pending"
                  in
                  Printf.printf "%s  %s  %s\n" m.version status m.name)
                migrations;
              if drifts <> [] then (
                Printf.printf
                  "\n\
                   ⚠️  WARNING: %d migration(s) have changed since being applied.\n"
                  (List.length drifts);
                Printf.printf
                  "   Run 'up' to reject, or rollback and re-apply after fixing.\n");
              Lwt.return_ok ()))

let up ~migrations_dir ~db_uri () =
  with_connection db_uri (fun conn ->
      let** () = ensure_table conn in
      let* migrations = list_migrations migrations_dir in
      match migrations with
      | Error e -> Lwt.return_error e
      | Ok migrations -> (
          let* applied_rows = applied_migrations conn in
          match applied_rows with
          | Error e -> Lwt.return_error e
          | Ok applied_rows ->
              let applied_map =
                List.fold_left
                  (fun acc (version, _name, checksum) ->
                    String_map.add version checksum acc)
                  String_map.empty applied_rows
              in
              let* drifts =
                Lwt_list.fold_left_s
                  (fun acc m ->
                    match String_map.find_opt m.version applied_map with
                    | None -> Lwt.return acc
                    | Some stored_checksum -> (
                        let* current = checksum_of_file m.up_path in
                        match current with
                        | Error _ -> Lwt.return acc
                        | Ok current_checksum ->
                            if Some current_checksum <> stored_checksum then
                              Lwt.return ((m.version, m.name) :: acc)
                            else Lwt.return acc))
                  [] migrations
              in
              if drifts <> [] then (
                List.iter
                  (fun (version, name) ->
                    Printf.printf
                      "❌ Drift detected: %s_%s has changed since application.\n"
                      version name)
                  drifts;
                Lwt.return_error
                  (`Checksum_mismatch
                     "Migration files have changed. Rollback and re-apply, or \
                      restore original files."))
              else
                let pending =
                  List.filter
                    (fun m -> not (String_map.mem m.version applied_map))
                    migrations
                in
                if pending = [] then (
                  Printf.printf "✅ No pending migrations.\n";
                  Lwt.return_ok ())
                else
                  iter_result
                    (fun m ->
                      Printf.printf "🗄️  Applying %s_%s...\n%!" m.version m.name;
                      run_migration conn ~direction:`Up m)
                    pending))

let down ~count ~migrations_dir ~db_uri () =
  with_connection db_uri (fun conn ->
      let** () = ensure_table conn in
      let* migrations = list_migrations migrations_dir in
      match migrations with
      | Error e -> Lwt.return_error e
      | Ok migrations -> (
          let* applied_rows = applied_migrations conn in
          match applied_rows with
          | Error e -> Lwt.return_error e
          | Ok applied_rows ->
              let applied_versions =
                List.fold_left
                  (fun acc (v, _, _) -> String_set.add v acc)
                  String_set.empty applied_rows
              in
              let applied_migs =
                List.filter
                  (fun m -> String_set.mem m.version applied_versions)
                  migrations
                |> List.rev
              in
              let to_rollback = take count applied_migs in
              if to_rollback = [] then (
                Printf.printf "✅ No migrations to roll back.\n";
                Lwt.return_ok ())
              else
                iter_result
                  (fun m ->
                    Printf.printf "🗄️  Rolling back %s_%s...\n%!" m.version
                      m.name;
                    run_migration conn ~direction:`Down m)
                  to_rollback))

(* --------------------------------------------------------------------------- *)
(* Seed support *)

let list_seed_files seeds_dir =
  Lwt.catch
    (fun () ->
      let* entries =
        Lwt_unix.files_of_directory seeds_dir |> Lwt_stream.to_list
      in
      let sql_files =
        List.filter (fun f -> Filename.check_suffix f ".sql") entries
        |> List.sort String.compare
      in
      Lwt.return_ok sql_files)
    (fun exn -> Lwt.return_error (`Io_error (Printexc.to_string exn)))

let seed ~seeds_dir ~db_uri () =
  with_connection db_uri (fun conn ->
      let* seed_files = list_seed_files seeds_dir in
      match seed_files with
      | Error e -> Lwt.return_error e
      | Ok [] ->
          Printf.printf "✅ No seed files found in %s.\n" seeds_dir;
          Lwt.return_ok ()
      | Ok files ->
          Printf.printf "🌱 Running %d seed file(s)...\n" (List.length files);
          iter_result
            (fun filename ->
              let path = Filename.concat seeds_dir filename in
              Printf.printf "🌱 Seeding %s...\n%!" filename;
              let* sql = read_file path in
              match sql with
              | Error e -> Lwt.return_error e
              | Ok sql -> (
                  let* result = exec_sql conn sql in
                  match result with
                  | Ok () ->
                      Printf.printf "✅ Seeded %s\n%!" filename;
                      Lwt.return_ok ()
                  | Error e -> Lwt.return_error e))
            files)
