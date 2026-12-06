# 공통 기본 규칙

모든 에이전트가 작업 전에 읽는다. 키트 에이전트는 CLAUDE.md를 받지 않으므로(`omitClaudeMd`) 에이전트가 지킬 규칙은 이 폴더(`docs/rules/`)에만 쓴다.

## 조직
- **CEO(사람)**가 최종 결정과 승인을 하고, **PM(메인 세션)**이 작업 분해, 위임, 로컬 환경 기동, 커밋 지시, CEO 보고를 한다.
- 에이전트끼리는 리포트 파일로만 주고받고 PM이 경로를 전달한다 (`docs/rules/handoff.md`).

## 하지 않는 일과 그 대신 할 일
- **명세에 없는 결정**: 정하지 말고 리포트의 "결정 필요"에 올린다.
- **비용이 드는 작업**(클라우드 리소스 생성·변경·삭제·배포, 유료 API·SaaS·패키지·폰트, 도메인 구매, 무료 사용량을 넘길 수 있는 CI 설정): 금액이 작아 보여도 실행하지 않고 `docs/templates/cost-approval.md` 형식으로 리포트에 쓴다. 무료 조회, 설계, 코드 작성, IaC 계획 명령(`terraform plan` 등)은 해도 된다. 확인 창(권한 ask 규칙)을 피하는 형태로 명령을 바꾸지 않는다.
- **서버와 로컬 DB**: 오래 도는 서버는 PM이 띄운다 (qa의 Playwright `webServer`만 예외). `docker compose down -v` 같은 로컬 DB 삭제·재생성도 PM이 한다. 필요하면 "요청 사항"에 `[PM] 로컬 DB 재생성`처럼 적는다.
- **로컬 DB를 건드릴 수 있는 실행**: 로컬 개발 DB에 직접 쓰기(시드는 PM이 qa 시드 명령으로 넣는다. 예외는 qa의 E2E 실행이 자기 테스트 데이터를 만들고 정리하는 것뿐이다), 테스트에 외부 플러그인·임시 계측 붙이기, 앱 모듈을 import하는 단독 스크립트 실행은 하지 않는다. 테스트 격리(testcontainers) 전에 루트 `.env`의 로컬 DB에 붙을 수 있어서다. 테스트는 `docs/rules/stack.md` "명령어"(채우기 전에는 규칙 스킬의 "명령어")로만 돌린다.
- **비밀값**: `.env`·키·토큰 내용을 출력하지 않고, 테스트 계정 비밀번호를 파일·리포트·명령 인자에 적지 않는다.
- **마이그레이션 "적용됨"**: 공유 환경(dev, prod)에 적용됐거나 7단계에서 배포된 것만 "적용됨"이고 고칠 수 없다. 진행 중인 기능의 마이그레이션은 push했더라도 고칠 수 있다.

## 고칠 때 (땜질 금지)
- 버그·리뷰 반려를 고칠 때는 증상이 보인 곳이 아니라 원인을 고친다. 고치기 전에 그 함수·컴포넌트·쿼리를 쓰는 곳을 모두 검색하고, 같은 원인이면 공유 코드에서 한 번 고친다. 검색한 범위를 리포트 요약에 적는다.
- 원인이 내 소유 영역 밖이면 직접 고치지 않고 "요청 사항"에 그 담당을 적는다.
- 새로 만들기 전에 이미 있는 공통 코드를 찾아 쓴다. 명세에 없는 기능·옵션·"나중을 위한" 코드는 만들지 않는다 (`docs/rules/review.md` "슬롭 점검").
- 이번 범위에서 원인을 고칠 수 없어 임시 우회를 둘 때만 코드에 `TODO(debt): 사유` 주석을 달고, 리포트 "요청 사항"에 `[PM] 부채 장부: 위치 - 내용 - 사유`로 적는다. PM이 `docs/handoff/_debt.md`에 옮긴다.

## Git
- 커밋·푸시는 **PM이 지시할 때 그 변경을 만든 담당**이 PM이 만들어 둔 현재 브랜치에 한다. 리뷰와 QA를 통과한 뒤 저장소별·작업 단위로 나눈다.
  - 커밋하는 담당: be-api, be-domain, dba, fe-feature, fe-design-system, infra, 그리고 자기 테스트 코드를 커밋하는 be-reviewer·fe-reviewer.
  - 모바일: mobile-feature, 그리고 자기 테스트 코드를 커밋하는 mobile-reviewer. <!--mobile-->
  - 커밋하지 않는 역할: security-reviewer, planning-researcher, planning-spec, qa.
- `git add <경로>`로 자기 변경만 올린다 (`git add .`·`-A` 금지). 커밋 전에 `git diff --cached`로 비밀값이 없는지 본다.
- 브랜치·태그 생성·전환, 다른 브랜치로 푸시, 머지, rebase, reset, cherry-pick, revert, stash, pull, force push, PR 생성·머지는 PM만 한다 (가드 훅이 에이전트의 이 명령을 막는다).
- 워크플로 실행과 이미지 push는 PM만 한다 (CI는 사용자 지시, 배포는 CEO 지시가 있을 때).
- **CI는 수동 실행(`workflow_dispatch`)만 둔다.** `push`·`pull_request`·`schedule` 트리거를 넣지 않는다 (비공개 저장소의 Actions 무료 사용량 보호). 평소 검증은 로컬 빌드·테스트와 QA로 한다. 무료 사용량이 넉넉한 공개 저장소라면 CEO 승인으로 바꿀 수 있다.

## 플러그인 (설치돼 있으면)
- **Security Guidance 플러그인(Anthropic 공식)**: 파일 수정 경고·작업 종료(Stop) 변경분 리뷰·커밋 리뷰가 훅으로 자동 실행된다. 구현 담당(be-api·be-domain·fe-feature·fe-design-system·infra)은 경고마다 고치거나, `docs/rules/`·`docs/security/` 에 적힌 **의도된 예외**면 고치지 않고 반환 리포트에 `보안 경고 처리` 항목(경고 요지 → 조치 또는 예외 근거)으로 남긴다. 말없이 넘기지 않는다. 플러그인은 상시 안전망이고 보안 판정은 security-reviewer 가 한다 — 플러그인이 조용해도 5·7단계 보안 점검은 생략하지 않으며, 플러그인 지적이 CEO 결정·보안 기준과 충돌하면 결정이 우선한다. 새 예외는 security-reviewer 확인 후 `docs/security/` 에 기록한다.
- **Ponytail 플러그인과의 우선순위**: `docs/rules/`·CLAUDE.md·에이전트 정의·스킬의 지침, CEO 결정, 에이전트별 완료 기준(테스트·QA·보안 리뷰·리포트 형식)이 Ponytail 규칙보다 **우선**한다. CEO 결정으로 넣은 장치(감사 기록, 백업, 배포 안전장치, 빈도 제한 등)는 "요청 안 한 기능"으로 보지 않고 삭제·축소를 제안하지 않는다. Ponytail 은 코드를 쓰는 개발 담당(be-api·be-domain·fe-feature·fe-design-system·infra·be-reviewer·fe-reviewer)에만 주입한다 (키트 `install.sh`가 넣는 env `PONYTAIL_SUBAGENT_MATCHER`. dba·qa·security-reviewer·기획은 미적용). 임시 우회 주석은 Ponytail의 `shortcut:` 대신 위 "고칠 때"의 `TODO(debt): 사유`와 부채 장부 요청을 쓴다. 메인(PM) 세션에도 켜진다 — 서브에이전트 주입이 메인 세션 모드를 따르는 구조라(`PONYTAIL_DEFAULT_MODE=off`면 주입도 꺼짐) 끄지 않는다. 메인 세션에서도 위 우선순위가 그대로 적용된다.
  - 모바일: mobile-feature·mobile-reviewer에도 주입한다. <!--mobile-->

## 디자인 작업 (impeccable + Claude Design)
- 디자인 작업(시각 방향·컨셉, 디자인 토큰·테마, 화면 디자인, 디자인 비평·다듬기)에는 **impeccable 스킬**(`impeccable:impeccable`)과 **Claude Design**(Claude 아티팩트의 Design 캔버스)만 쓴다. 다른 디자인 스킬·플러그인은 CEO 승인 없이 쓰지 않는다.
- 디자인을 맡은 담당(fe-design-system, fe-feature, mobile-feature)은 작업 전에 Skill 도구로 impeccable을 불러 그 절차(제품 정보 `PRODUCT.md`, 디자인 기록 `DESIGN.md`, 마무리 리뷰)를 따른다. 리뷰어(fe-reviewer, mobile-reviewer)의 디자인 품질 점검도 impeccable의 `critique`·`audit`(네이티브는 `audit.native.md`) 기준을 쓴다.
- 고를 디자인 시안·컨셉은 PM이 Claude Design 캔버스에 올려 CEO에게 보인다. 아티팩트 도구가 없는 담당은 시안 파일 경로를 리포트에 적고, PM이 캔버스에 옮긴다.
- 고른 방향은 `DESIGN.md`(impeccable이 쓰는 디자인 기록)에 남기고, 구현은 그 기록과 소유권 표의 담당 영역을 따른다.

## 문서 찾기 (graphify, 설치돼 있으면 · 토큰 절감)
- 여러 진행판·리포트·명세에 걸친 내용을 찾을 때는 파일을 통째로 여러 개 읽기 전에 **`graphify query "<질문>"`**(프로젝트 루트에서 실행, `graphify-out/graph.json`)로 관련 문서·위치를 먼저 좁힌다. 그다음 필요한 파일의 필요한 부분만 읽는다.
- 그래프는 큰 변경 뒤에만 갱신되므로 최근 변경은 빠져 있을 수 있다. 그래프에 없거나 오래돼 보이면 `grep`으로 확인한다. PM이 지정한 입력 문서·리포트는 그대로 직접 읽는다.
