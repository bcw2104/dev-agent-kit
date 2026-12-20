---
name: db-mysql
description: MySQL 8.4 LTS (InnoDB, utf8mb4) DB rules. Recommended: general web services where many teams are familiar and hosting and managed-service options are wide, and for business systems that are mostly simple CRUD.
---

# MySQL DB rules

These are the rules that differ per DB engine: DDL, indexes, execution plans and locking. Migration file location, naming and tool, and the code-side connection settings follow 'Migrations' and 'DB connection' in the backend rule skill. Confirmed values in `docs/rules/stack.md` take precedence.

## Default decisions
| Item | Default |
|---|---|
| Engine and version | **MySQL 8.4 LTS**, InnoDB (if you use MariaDB, record the version and syntax differences in an ADR) |
| Charset and collation | `utf8mb4` / `utf8mb4_0900_ai_ci` (`utf8mb4_unicode_ci` for MariaDB) |
| Time | `DATETIME(6)`, store everything in UTC. Server time zone is also UTC (`default-time-zone='+00:00'`) |
| Local development image | `image: mysql:8.4` (if you pin down to the minor tag, write it in an ADR) |

## DDL rules
- Tables and columns in snake_case. PK is `id BIGINT AUTO_INCREMENT`
- Time: every timestamp such as `created_at` and `updated_at` is `DATETIME(6)` (UTC). If a DB default is needed, `DEFAULT CURRENT_TIMESTAMP(6)` (assumes session time zone UTC). Do not use `TIMESTAMP` (2038 limit, session time zone conversion)
- Money is `DECIMAL(p, s)` (state the precision). Do not store money in `FLOAT` or `DOUBLE`
- Enum-like values are `VARCHAR`. Do not use the MySQL `ENUM` type (adding a value becomes a table change)
- Use the `JSON` type only for semi-structured data that is not searched or filtered, with a stated reason. Pull values used as query conditions out into columns
- State `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE={confirmed collation}` on every table
- For a schema provided by a library (e.g. a session table), follow that schema. Do not add this section's rules on top of it
- If the decision records a possible switch to MariaDB, use only syntax that works on both
- Names: regular indexes `idx_{table}_{columns...}`, unique `uk_{table}_{columns...}`

## Indexes
- InnoDB stores rows in PK order (clustered). Secondary indexes carry the PK value, so keep the PK short, and if all queried columns are in the index (covering) the table is not read
- A composite index is used from the leftmost column. Put equality-condition columns first and range and sort columns last
- Patterns that cannot use an index: applying a function or operation to an indexed column (if needed, a functional index `((expr))`), a leading `%` in LIKE, implicit type conversion such as comparing a character column with a number, join columns with different charset or collation
- Before dropping an index, you can first hide it with `ALTER TABLE ... ALTER INDEX ... INVISIBLE` to see the impact

## Execution plan
- Check with `EXPLAIN` on the local DB. Metrics to look at: `type: ALL` (full scan), `key` (index used), `rows`, and `Using filesort` and `Using temporary` (temporary table) in `Extra`
- If you need actual elapsed time, use `EXPLAIN ANALYZE` (it actually runs the query. Do not use it on write queries)

## Concurrency and locking
- The default isolation level is REPEATABLE READ. A plain SELECT only reads a snapshot and does not lock. If you base a write decision on a value you read, you need one of the approaches in the backend rule skill 'Transactions and concurrency'
- `SELECT ... FOR UPDATE` and range-condition UPDATE and DELETE lock the gaps between rows too (gap and next-key locks). A condition without an index effectively locks the whole table, so put an index on lock-condition columns. Gap locks can deadlock with each other, so keep the lock order consistent, and a deadlock error (1213) is a target for retrying the whole transaction
- Set the lock wait time with `innodb_lock_wait_timeout` (default 50 seconds)
- Named locks (advisory locks) are `GET_LOCK(name, timeout)` / `RELEASE_LOCK(name)`. They are per connection, so release them on the same connection
- Changing a large table: first check whether `ALTER TABLE ... ALGORITHM=INSTANT` (or `INPLACE`) with `LOCK=NONE` works, and if not, estimate and write down the table copy and write-blocking time. If a long transaction exists, the DDL waits for the metadata lock and blocks later requests too

## Local and test environment
- docker-compose service (infra)
  - `image: mysql:8.4`, port `3306`, volume `/var/lib/mysql`
  - The environment variables `MYSQL_DATABASE`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_ROOT_PASSWORD` are read from `.env`
  - `command: --character-set-server=utf8mb4 --collation-server={confirmed collation} --default-time-zone=+00:00`
  - Health check: `mysqladmin ping -h 127.0.0.1` (check over TCP. `localhost` is a socket and also answers from the temporary server during initialization) + `start_period` (e.g. 30s). Start the backend after it becomes healthy
- Test containers use the same image tag as docker-compose (module name in the backend rule skill 'DB connection')
