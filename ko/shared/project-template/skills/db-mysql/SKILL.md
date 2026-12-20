---
name: db-mysql
description: MySQL 8.4 LTS (InnoDB, utf8mb4) DB 규칙. 추천: 익숙한 팀이 많고 호스팅·관리형 서비스 선택지가 넓은 일반 웹 서비스, 단순한 CRUD 위주의 업무 시스템.
---

# MySQL DB 규칙

DDL, 인덱스, 실행 계획, 잠금처럼 DB 엔진마다 다른 규칙이다. 마이그레이션 파일 위치·이름·도구와 코드 쪽 연결 설정은 백엔드 규칙 스킬의 '마이그레이션'·'DB 연결'을 따른다. 확정값은 `docs/rules/stack.md`가 우선한다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 엔진·버전 | **MySQL 8.4 LTS**, InnoDB (MariaDB를 쓰면 버전과 문법 차이를 ADR에 기록) |
| 문자셋·정렬 | `utf8mb4` / `utf8mb4_0900_ai_ci` (MariaDB는 `utf8mb4_unicode_ci`) |
| 시간 | `DATETIME(6)`, 모두 UTC로 저장. 서버 타임존도 UTC(`default-time-zone='+00:00'`) |
| 로컬 개발용 이미지 | `image: mysql:8.4` (마이너 태그까지 고정하면 ADR에 적는다) |

## DDL 규칙
- 테이블·컬럼 snake_case. PK는 `id BIGINT AUTO_INCREMENT`
- 시간: `created_at`, `updated_at` 등 모든 시각은 `DATETIME(6)`(UTC). DB 기본값이 필요하면 `DEFAULT CURRENT_TIMESTAMP(6)`(세션 타임존 UTC 전제). `TIMESTAMP`는 쓰지 않는다 (2038년 한계, 세션 타임존 변환)
- 금액은 `DECIMAL(p, s)`(정밀도 명시). `FLOAT`·`DOUBLE`에 금액을 담지 않는다
- enum 성격의 값은 `VARCHAR`. MySQL `ENUM` 타입은 쓰지 않는다 (값 추가가 테이블 변경이 된다)
- 검색·필터 대상이 아닌 반구조 데이터만 `JSON` 타입 + 근거. 조회 조건이 되는 값은 컬럼으로 뺀다
- 테이블마다 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE={확정된 collation}`을 명시한다
- 라이브러리가 주는 스키마(예: 세션 테이블)는 그 스키마를 따른다. 이 절의 규칙을 덧붙이지 않는다
- MariaDB 전환 가능성이 결정에 적혀 있으면 양쪽에서 동작하는 문법만 쓴다
- 이름: 일반 인덱스 `idx_{테이블}_{컬럼...}`, 유니크 `uk_{테이블}_{컬럼...}`

## 인덱스
- InnoDB는 PK 순서로 행을 저장한다(클러스터드). 보조 인덱스는 PK 값을 함께 가지므로 PK를 짧게 유지하고, 조회 컬럼이 모두 인덱스에 있으면(커버링) 테이블을 읽지 않는다
- 복합 인덱스는 왼쪽 컬럼부터 쓰인다. 등호 조건 컬럼을 앞에, 범위·정렬 컬럼을 뒤에 둔다
- 인덱스를 못 타는 패턴: 인덱스 컬럼에 함수·연산 적용(필요하면 함수 인덱스 `((expr))`), 앞 `%` LIKE, 문자 컬럼과 숫자 비교 같은 묵시적 형변환, 조인 컬럼끼리 문자셋·collation이 다름
- 인덱스 삭제 전에는 `ALTER TABLE ... ALTER INDEX ... INVISIBLE`로 먼저 숨겨 영향을 볼 수 있다

## 실행 계획
- 로컬 DB에서 `EXPLAIN`으로 본다. 볼 지표: `type: ALL`(풀스캔), `key`(쓴 인덱스), `rows`, `Extra`의 `Using filesort`·`Using temporary`(임시 테이블)
- 실제 소요 시간이 필요하면 `EXPLAIN ANALYZE`(쿼리를 실제로 실행한다. 쓰기 쿼리에는 쓰지 않는다)

## 동시성·잠금
- 기본 격리 수준은 REPEATABLE READ다. 일반 SELECT는 스냅샷을 읽을 뿐 잠그지 않는다. 읽은 값으로 쓰기 판단을 하면 백엔드 규칙 스킬 '트랜잭션·동시성'의 방식 중 하나가 필요하다
- `SELECT ... FOR UPDATE`와 범위 조건 UPDATE·DELETE는 행 사이 간격까지 잠근다(gap·next-key lock). 인덱스가 없는 조건은 사실상 테이블 전체를 잠그므로 잠금 조건 컬럼에는 인덱스를 둔다. 간격 잠금끼리 데드락이 날 수 있으니 잠금 순서를 일정하게 하고, 데드락 오류(1213)는 트랜잭션 전체 재시도 대상이다
- 잠금 대기 시간은 `innodb_lock_wait_timeout`(기본 50초)으로 정한다
- 이름 잠금(advisory lock)은 `GET_LOCK(name, timeout)` / `RELEASE_LOCK(name)`. 연결 단위라 같은 연결에서 풀어야 한다
- 대용량 테이블 변경: `ALTER TABLE ... ALGORITHM=INSTANT`(또는 `INPLACE`), `LOCK=NONE`이 되는지 먼저 확인하고, 안 되면 테이블 복사·쓰기 차단 시간을 예상해 적는다. 긴 트랜잭션이 있으면 DDL이 메타데이터 잠금을 기다리며 뒤 요청까지 막는다

## 로컬·테스트 환경
- docker-compose 서비스 (infra)
  - `image: mysql:8.4`, 포트 `3306`, 볼륨 `/var/lib/mysql`
  - 환경변수 `MYSQL_DATABASE`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_ROOT_PASSWORD`는 `.env`에서 읽는다
  - `command: --character-set-server=utf8mb4 --collation-server={확정된 collation} --default-time-zone=+00:00`
  - 헬스체크: `mysqladmin ping -h 127.0.0.1`(TCP로 확인한다. `localhost`는 소켓이라 초기화 중 임시 서버에도 응답한다) + `start_period`(예: 30s). healthy가 된 뒤 백엔드를 띄운다
- 테스트 컨테이너는 docker-compose와 같은 이미지 태그를 쓴다 (모듈 이름은 백엔드 규칙 스킬 'DB 연결')
