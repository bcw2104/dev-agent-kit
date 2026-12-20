---
name: db-none
description: Storage rules for keeping data in files (JSON) and process memory without a DB (single process, atomic replacement via temp file + `rename`). Recommended: single-user local tools, and when the data is small enough that running a DB is a burden.
---

# No-DB (file storage) rules

No DB engine is used. Data lives in JSON files in the data folder and is read into memory at startup. Store code (`common/store.js` etc.), migration file location and tool follow 'DB connection' and 'Migrations' in the backend rule skill. Confirmed values in `docs/rules/stack.md` take precedence.

## Default decisions
| Item | Default |
|---|---|
| Engine | None. JSON files in the data folder (`DATA_DIR`, default `backend/data/`, in `.gitignore`) |
| Format | UTF-8 JSON, one file = one domain (`{domain}.json`), or a single `db.json` for a small app. Top level is `{ "schemaVersion": N, ... }` |
| Size limit | Around 10MB per file (because the whole file is serialized and written on every request). If it looks like it will be exceeded, switch to a DB skill |
| Process | Only 1 process uses a data folder |
| Backup | Automatic `.v{N}.bak` before migration, copy the whole data folder before deployment (infra) |
| Local development image | None |

## DDL rules
Not applicable (there are no tables or DDL). Instead, write the following in `docs/db/{feature}.md`:
- File name, top-level structure, and a field table per collection (array or ID → object map): name (camelCase), type, required, unique
- IDs are UUID strings, times are ISO 8601 UTC strings (`Z`), money is an integer in the smallest unit, enum-like values are strings
- When it changes, raise `schemaVersion` and write a migration function. Fill defaults for fields missing on read in the migration (do not scatter `?? default` in every reading code)

## Indexes
Not applicable (there are no DB indexes). Instead, the store builds in-memory indexes (`Map`) at startup:
- One `Map` per ID, owner ID, and business-unique value (email, etc.). The `Map` of a unique value replaces the unique constraint (check before writing)
- Indexes are not saved to the file and are rebuilt at startup. Update them together with the data in one write path
- Record them in a "memory index" column in the document's field table

## Execution plan
Not applicable (there is no query engine). Instead, for each query the dba checks whether it is an "index `Map` lookup / full iteration", and if a full iteration on a request path exceeds an expected count of a few thousand, requests adding an index.

## Concurrency and locking
- Assumes a single process and a single thread. Finish memory state changes inside a synchronous function (if there is an `await` in the middle, other requests slip in).
- Writing: write to a temp file in the same folder (`{file}.{pid}.{random}.tmp`), `fsync`, then replace atomically with `rename`. Do not overwrite the original directly (a crash midway breaks the file).
- Serialize writes to the same file with a per-file promise queue (after the earlier write finishes, write with the latest memory state). Do not `rename` twice at the same time.
- At startup, delete leftover `.tmp` files, and refuse to start if a file cannot be read as JSON (do not overwrite it with empty data).
- If a requirement appears for multiple processes, multiple servers or another program to write the same file, this skill is not enough. Raise switching to a DB skill as "Decisions needed".

## Local and test environment
- There is no docker-compose DB service. If run in a container, mount the data folder as a volume (infra).
- Set the data folder path only through the environment variable `DATA_DIR` (`.env`). Do not hardcode the path in code.
- Tests create an empty folder per test file with `fs.mkdtemp(path.join(os.tmpdir(), '{app}-'))` and delete it afterwards. Do not use the local `DATA_DIR` in tests.
- The health check is replaced by the backend `/api/health` (200 only after the store loads successfully).
