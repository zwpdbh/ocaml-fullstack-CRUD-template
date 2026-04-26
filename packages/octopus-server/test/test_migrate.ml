open Lwt.Syntax
open Migrate

let tmp_dir () =
  let dir = Filename.temp_file "migrate_test_" "" in
  Sys.remove dir;
  Unix.mkdir dir 0o755;
  dir

let write_file path content =
  let oc = open_out path in
  output_string oc content;
  close_out oc

let test_checksum () =
  Lwt_main.run
    (let dir = tmp_dir () in
     let path = Filename.concat dir "test.sql" in
     write_file path "CREATE TABLE test (id INT);";
     let* checksum = Migrate.checksum_of_file path in
     (match checksum with
     | Ok cs ->
         Alcotest.(check bool)
           "checksum is 32 hex chars" true
           (String.length cs = 32);
         Alcotest.(check bool)
           "checksum matches recomputed" true
           (cs = Digest.to_hex (Digest.string "CREATE TABLE test (id INT);"))
     | Error e ->
         Alcotest.fail
           (Printf.sprintf "checksum failed: %s"
              (match e with `Io_error m -> m | _ -> "unknown")));
     Sys.remove path;
     Unix.rmdir dir;
     Lwt.return_unit)

let test_list_migrations () =
  Lwt_main.run
    (let dir = tmp_dir () in
     write_file
       (Filename.concat dir "20240101000001_first.up.sql")
       "CREATE TABLE a;";
     write_file
       (Filename.concat dir "20240101000001_first.down.sql")
       "DROP TABLE a;";
     write_file
       (Filename.concat dir "20240101000002_second.up.sql")
       "CREATE TABLE b;";
     write_file
       (Filename.concat dir "20240101000002_second.down.sql")
       "DROP TABLE b;";
     let* migrations = Migrate.list_migrations dir in
     (match migrations with
     | Ok ms ->
         Alcotest.(check int) "found 2 migrations" 2 (List.length ms);
         Alcotest.(check string)
           "first version" "20240101000001" (List.hd ms).version;
         Alcotest.(check string)
           "second version" "20240101000002" (List.nth ms 1).version
     | Error e ->
         Alcotest.fail
           (Printf.sprintf "list failed: %s"
              (match e with `Io_error m -> m | _ -> "unknown")));
     Array.iter (fun f -> Sys.remove (Filename.concat dir f)) (Sys.readdir dir);
     Unix.rmdir dir;
     Lwt.return_unit)

let test_parse_migration_name () =
  let test_cases =
    [
      ( "20240101000001_create_users.up.sql",
        Some ("20240101000001", "create_users") );
      ( "20240101000002_add_email_index.down.sql",
        Some ("20240101000002", "add_email_index") );
      ("badname.sql", None);
    ]
  in
  List.iter
    (fun (input, expected) ->
      let result = Migrate.parse_migration_name input in
      Alcotest.(check (option (pair string string)))
        (Printf.sprintf "parse %s" input)
        expected result)
    test_cases

let test_create_migration () =
  Lwt_main.run
    (let dir = tmp_dir () in
     let* result = Migrate.create ~name:"test_table" ~migrations_dir:dir () in
     (match result with
     | Ok version ->
         Alcotest.(check bool)
           "version is 14 chars" true
           (String.length version = 14);
         let up = Filename.concat dir (version ^ "_test_table.up.sql") in
         let down = Filename.concat dir (version ^ "_test_table.down.sql") in
         Alcotest.(check bool) "up file exists" true (Sys.file_exists up);
         Alcotest.(check bool) "down file exists" true (Sys.file_exists down)
     | Error e ->
         Alcotest.fail
           (Printf.sprintf "create failed: %s"
              (match e with `Io_error m -> m | _ -> "unknown")));
     Array.iter (fun f -> Sys.remove (Filename.concat dir f)) (Sys.readdir dir);
     Unix.rmdir dir;
     Lwt.return_unit)

let test_drift_detection () =
  Lwt_main.run
    (let dir = tmp_dir () in
     let up = Filename.concat dir "20240101000001_test.up.sql" in
     let down = Filename.concat dir "20240101000001_test.down.sql" in
     write_file up "CREATE TABLE test (id INT);";
     write_file down "DROP TABLE test;";
     let* checksum1 = Migrate.checksum_of_file up in
     let* () =
       match checksum1 with
       | Ok cs1 -> (
           write_file up "CREATE TABLE test (id INT PRIMARY KEY);";
           let* checksum2 = Migrate.checksum_of_file up in
           match checksum2 with
           | Ok cs2 ->
               Alcotest.(check bool)
                 "checksums differ after edit" true (cs1 <> cs2);
               Lwt.return_unit
           | Error _ -> Alcotest.fail "checksum2 failed")
       | Error _ -> Alcotest.fail "checksum1 failed"
     in
     Sys.remove up;
     Sys.remove down;
     Unix.rmdir dir;
     Lwt.return_unit)

let () =
  Alcotest.run "migrate"
    [
      ( "basics",
        [
          Alcotest.test_case "checksum" `Quick test_checksum;
          Alcotest.test_case "list_migrations" `Quick test_list_migrations;
          Alcotest.test_case "parse_name" `Quick test_parse_migration_name;
          Alcotest.test_case "create" `Quick test_create_migration;
          Alcotest.test_case "drift" `Quick test_drift_detection;
        ] );
    ]
