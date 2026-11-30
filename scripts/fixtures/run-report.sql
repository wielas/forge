-- Hermes columns used by the whole-run report; WAL and epoch seconds as on host.
PRAGMA journal_mode=wal;
CREATE TABLE tasks(id TEXT PRIMARY KEY, title TEXT NOT NULL, status TEXT NOT NULL,
                   created_at INTEGER NOT NULL, started_at INTEGER, completed_at INTEGER);
CREATE TABLE task_runs(id INTEGER PRIMARY KEY, task_id TEXT NOT NULL, profile TEXT,
                       status TEXT NOT NULL, started_at INTEGER NOT NULL, ended_at INTEGER, metadata TEXT);
CREATE TABLE task_events(id INTEGER PRIMARY KEY, task_id TEXT NOT NULL, kind TEXT NOT NULL,
                         payload TEXT, created_at INTEGER NOT NULL, run_id INTEGER);
INSERT INTO tasks VALUES
 ('a','CHUNK-1: billed','done',90,100,200),
 ('b','CHUNK-2: subscription','done',95,110,260),
 ('c','CHUNK-3: open','running',240,250,NULL);
INSERT INTO task_runs(id,task_id,profile,status,started_at,ended_at) VALUES
 (1,'a','forge-codex-lane','done',100,160),
 (2,'a','forge-verifier','done',180,200),
 (3,'b','forge-codex-lane','done',110,220),
 (4,'b','forge-verifier','done',230,260),
 (5,'c','forge-codex-lane','running',250,NULL);
INSERT INTO task_events VALUES
 (1,'a','changes_requested',NULL,120,2),
 (2,'a','review_reopened',NULL,130,NULL),
 (3,'a','blocked',NULL,135,2),
 (4,'a','blocked',NULL,140,2),
 (5,'a','unblocked',NULL,145,NULL),
 (6,'a','unblocked','{"actor":"forge-verifier"}',146,NULL),
 (7,'a','promoted_manual','{"actor":"alice"}',147,NULL),
 (8,'a','status','{"actor":"bob","status":"ready"}',148,NULL),
 (9,'a','status','{"reason":"ancestor_reopened","status":"todo"}',149,NULL),
 (10,'a','manual_transition',NULL,150,2),
 (11,'a','commented','{"author":"alice"}',151,NULL),
 (12,'a','assigned','{"assignee":"forge-verifier"}',152,NULL),
 (13,'c','changes_requested',NULL,270,NULL);
