///|
test "combined composite keys, typed keys, filter transitions and compacted replay" {
  let source = @sqlite.Database::open(":memory:")
  defer source.close()
  let target = @sqlite.Database::open(":memory:")
  defer target.close()
  let compacted = @sqlite.Database::open(":memory:")
  defer compacted.close()
  let filtered = @sqlite.Database::open(":memory:")
  defer filtered.close()
  source.execute(
    "CREATE TABLE ledger(tenant TEXT, seq INTEGER, amount REAL, note TEXT, raw BLOB, PRIMARY KEY(tenant,seq)) WITHOUT ROWID",
    [],
  )
  |> ignore
  source.execute(
    "CREATE TABLE mixed(k PRIMARY KEY NOT NULL, v, active INTEGER NOT NULL)",
    [],
  )
  |> ignore
  let tenant = @cdc.Value::Text("\uFEFF账本\u0000😀")
  source.execute("INSERT INTO ledger VALUES(?,?,?,?,?)", [
    tenant,
    Integer(-9223372036854775807L - 1L),
    Real(1.0e300),
    Text("\uFEFF正文\u0000😀"),
    Blob(b"\x00\xff"),
  ])
  |> ignore
  source.execute("INSERT INTO ledger VALUES(?,?,?,?,?)", [
    tenant,
    Integer(9223372036854775807L),
    Real(-1.0e-300),
    Null,
    Blob(b""),
  ])
  |> ignore
  source.execute(
    "INSERT INTO mixed VALUES(1,'integer',1),('1','text',0),(x'31','blob',1),(2.5,'real',1)",
    [],
  )
  |> ignore
  source.install_capture(["ledger", "mixed"]) |> ignore
  let ordinary = source.snapshot("ordinary")
  target.initialize_projection(
    @cdc.Snapshot::from_wire(@cdc.parse_json(ordinary.to_wire().stringify())),
  )
  let compact_start = source.snapshot("compact")
  compacted.initialize_projection(
    @cdc.Snapshot::from_jsonl(compact_start.to_jsonl()),
  )
  let filter_start = source.snapshot("filtered")
  let plan : @cdc.ProjectionPlan = {
    rules: [
      {
        source: filter_start.tables[1].schema,
        target: "active_items",
        columns: [
          { source: "k", target: "key", },
          { source: "v", target: "value", },
        ],
        filter: Equal("active", Integer(1L)),
      },
    ],
  }
  filtered.initialize_filtered_projection(filter_start, plan)
  assert_true(@sqlite.audit_projection(source, target).consistent())
  assert_true(
    @sqlite.audit_filtered_projection(source, filtered, plan).consistent(),
  )
  // Numeric equality in SQLite does not erase the storage-class change.
  source.execute(
    "UPDATE mixed SET k=1.0,v='numeric REAL key' WHERE typeof(k)='integer'",
    [],
  )
  |> ignore
  source.execute(
    "UPDATE mixed SET v='first update' WHERE typeof(k)='real' AND k=1",
    [],
  )
  |> ignore
  source.execute(
    "UPDATE mixed SET v='second update' WHERE typeof(k)='real' AND k=1",
    [],
  )
  |> ignore
  source.execute("UPDATE mixed SET active=1 WHERE typeof(k)='text'", [])
  |> ignore
  source.execute("UPDATE mixed SET active=0 WHERE typeof(k)='blob'", [])
  |> ignore
  source.execute(
    "UPDATE ledger SET seq=?, amount=?, note=? WHERE tenant=? AND seq=?",
    [
      Integer(0L),
      Real(-1.0e300),
      Text("updated\u0000😀"),
      tenant,
      Integer(-9223372036854775807L - 1L),
    ],
  )
  |> ignore
  source.execute("DELETE FROM ledger WHERE seq=?", [
    Integer(9223372036854775807L),
  ])
  |> ignore
  source.execute("INSERT INTO mixed VALUES(9,'temporary',1)", []) |> ignore
  source.execute("DELETE FROM mixed WHERE k=9", []) |> ignore
  let raw = source.read_batch(compact_start.cursor)
  let json = @cdc.Batch::from_wire(@cdc.parse_json(raw.to_wire().stringify()))
  let jsonl = @cdc.Batch::from_jsonl(raw.to_jsonl())
  assert_eq(json, jsonl)
  let reduced = jsonl.compact_adjacent(compact_start.schemas())
  assert_true(reduced.events.length() < raw.events.length())
  compacted.apply_batch(reduced) |> ignore
  assert_eq(compacted.apply_batch(reduced), 0)
  target.apply_batch(raw.split(max_events=1)[0]) |> ignore
  // Target commit may precede the separate source acknowledgement.
  @sqlite.synchronize(source, target, "ordinary", batch_limit=1) |> ignore
  @sqlite.synchronize_filtered(
    source,
    filtered,
    "filtered",
    plan,
    batch_limit=1,
  )
  |> ignore
  @sqlite.synchronize(source, compacted, "compact") |> ignore
  for copy in [target, compacted] {
    for
      sql in [
        "SELECT * FROM ledger ORDER BY tenant,seq", "SELECT * FROM mixed ORDER BY k",
      ] {
      assert_eq(source.query(sql, []), copy.query(sql, []))
    }
    assert_true(@sqlite.audit_projection(source, copy).consistent())
  }
  assert_true(
    @sqlite.audit_filtered_projection(source, filtered, plan).consistent(),
  )
  for consumer in ["ordinary", "compact", "filtered"] {
    assert_eq(source.consumer_cursor(consumer), source.source_cursor())
  }
  source.prune() |> ignore
  assert_eq(source.retention_floor(), source.source_cursor().sequence)
  source.execute("UPDATE mixed SET active=1 WHERE typeof(k)='blob'", [])
  |> ignore
  @sqlite.synchronize(source, target, "ordinary") |> ignore
  @sqlite.synchronize(source, compacted, "compact") |> ignore
  @sqlite.synchronize_filtered(source, filtered, "filtered", plan) |> ignore
  assert_true(@sqlite.audit_projection(source, target).consistent())
  assert_true(@sqlite.audit_projection(source, compacted).consistent())
  assert_true(
    @sqlite.audit_filtered_projection(source, filtered, plan).consistent(),
  )
}
