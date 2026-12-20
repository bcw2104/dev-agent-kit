---
name: frontend-vue
description: Vue 3(Composition API) + TypeScript + Vite, TanStack Query(Vue), Pinia, VeeValidate + Zod, Vue Testing Library. 추천: 문법이 단순하고 배우기 빨라 작은 팀이나 빠른 시작에 맞다.
---

# Frontend Vue

`frontend-common`의 규칙을 Vue 3로 구현하는 방법이다. 같은 제목 절끼리 함께 읽는다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 프론트 | Vue 3, TypeScript(`strict`, `vue-tsc`), Vite, Vue Router, TanStack Query(`@tanstack/vue-query`), Pinia, VeeValidate + Zod(`@vee-validate/zod`) |
| 스타일 | CSS Modules(`<style module>`) + CSS 변수 디자인 토큰 (Tailwind를 쓰면 fe-feature가 0단계에서 설치) |
| 테스트 | Vitest, Vue Testing Library(`@testing-library/vue`), `@testing-library/user-event`, `@testing-library/jest-dom`, MSW, jsdom |

버전은 0단계에서 최신 안정판으로 정해 `docs/rules/stack.md`에 적는다.

## 명령어
```bash
cd frontend && npm run dev        # 개발 서버 (/api는 백엔드로 프록시, mock 꺼짐)
cd frontend && npm run dev:mock   # MSW mock (VITE_API_MOCKING=true vite)
cd frontend && npm run build      # vue-tsc 타입 검사 + 빌드
cd frontend && npm run lint
cd frontend && npm run test       # vitest
cd frontend && npm run preview    # 프로덕션 빌드 미리보기 (build 뒤)
```

## 골격
- fe-feature (0-3): `npm create vite@latest frontend -- --template vue-ts`, ESLint(`eslint-plugin-vue`), `src/main.ts` 진입점
  - `app/`: `app.use(VueQueryPlugin)`, Vue Router(`createRouter` + `createWebHistory`), Pinia, 레이아웃 배치 자리
  - 공통 훅(composable) 폴더는 `shared/composables/`. `frontend-common`의 `shared/hooks/`를 이 이름으로 읽는다
- fe-reviewer (0-4): `vitest.config.ts`는 `mergeConfig(viteConfig, defineConfig({ test: { ... } }))`로 `vite.config.ts`의 Vue 플러그인(`@vitejs/plugin-vue`)·alias를 이어받는다 (빠지면 `.vue` 파일을 읽지 못한다). `src/test/setup.ts`에 `@testing-library/jest-dom/vitest`와 `cleanup`, `src/test/render.ts`는 "테스트"의 렌더 헬퍼

## 컴포넌트
- `<script setup lang="ts">` + Composition API만 쓴다. 파일은 `PascalCase.vue`, composable은 `useCamelCase.ts`.
- props는 `defineProps<T>()`, 이벤트는 `defineEmits<T>()`. emit 이름은 `update:xxx` 또는 `xxx` 동사형, 내부 함수는 `handleXxx`.
- `v-for`의 `:key`에 index를 쓰지 않는다.
- 합성은 slot으로 한다.
- 라우트 단위 lazy loading은 라우트 `component: () => import(...)`, 그 밖의 지연 컴포넌트는 `defineAsyncComponent`.

## 상태·폼
| 종류 | 도구 |
|---|---|
| 전역 클라이언트 상태 (테마, 사이드바 열림 등) | Pinia |
| 폼 상태와 검증 | VeeValidate + Zod (`toTypedSchema`) |
| 지역 UI 상태 | `ref` |

- 파생 값은 `computed`로 둔다.
- 폼은 `<form novalidate @submit="onSubmit">`(`onSubmit = handleSubmit(...)`)로 둔다.
- 서버 `fieldErrors`는 `setFieldError(field, reason)`로 표시한다.

## 서버 상태·API 호출
- 서버 상태는 `@tanstack/vue-query`(`useQuery`, `useMutation`)로 다룬다. composable은 `features/{x}/api`에 둔다. 반응형 인자는 `computed` query key로 넘긴다.
- Query key는 도메인별 팩토리로 관리한다:
  ```ts
  export const postKeys = {
    all: ['post'] as const,
    list: (params: PostListParams) => [...postKeys.all, 'list', params] as const,
    detail: (id: number) => [...postKeys.all, 'detail', id] as const,
  };
  ```
- mutation 성공 시 관련 key를 `queryClient.invalidateQueries`로 무효화한다 (`useQueryClient()`).
- 로그인 상태는 `useMe()`(`GET /api/auth/me`) 쿼리다. 로그인·로그아웃 성공 뒤 `queryClient.refetchQueries({ queryKey: meKey })`로 다시 불러온다. 로그아웃 뒤에는 그 전에 `queryClient.clear()`로 이전 사용자의 캐시를 모두 비운다 (다음 사용자에게 보이지 않게). 사용자 정보를 Pinia에 복사하지 않는다.
- 검색 쿼리의 취소는 `queryFn: ({ signal }) => http.get(url, { signal })`.

## 중복 요청 방지
반응형이 아닌 일반 변수로 동기 잠금한다. composable을 부를 때마다 잠금이 새로 생기고, 컴포넌트 밖(모듈 최상위)에 두지 않는다:
```ts
export function useSubmitLock() {
  let locked = false;
  return async <T>(run: () => Promise<T>): Promise<T | undefined> => {
    if (locked) return undefined;   // 진행 중이면 무시
    locked = true;
    try { return await run(); } finally { locked = false; }
  };
}
// 사용: const withLock = useSubmitLock();
//       const onSubmit = handleSubmit((v) => withLock(() => mutation.mutateAsync(v)));
//       <form novalidate @submit="onSubmit"> ... <Button type="submit" :loading="mutation.isPending.value">
```
- 완료 후 이동은 `router.replace(path)`.

## 테스트
- 렌더 헬퍼(`src/test/render.ts`)는 테스트마다 새 `QueryClient({ defaultOptions: { queries: { retry: false } } })`를 `VueQueryPlugin`으로, 메모리 히스토리(`createMemoryHistory`) 라우터를 `global.plugins`로 넘긴다.
- 중복 요청: 두 이벤트를 `await` 없이 연달아 보낸다. Vue는 DOM 갱신이 다음 틱이라 두 번째 이벤트도 같은 틱에 들어간다 (폼이 아닌 버튼도 같다).
  ```ts
  fireEvent.click(submitButton); fireEvent.click(submitButton);   // 폼이면 fireEvent.submit(form) 두 번
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- composable 단위 테스트는 테스트용 컴포넌트 안에서 호출하거나 `withSetup` 헬퍼로 감싼다.

## 리뷰 점검
- Blocker: `v-html`에 사용자 입력, `:href`·`:src`에 검증 없는 사용자 URL(`javascript:`), 데이터를 바꾸는 요청을 `isPending`·`disabled`만으로 막음
- Major: `v-for`의 `:key="index"`, 서버 데이터를 Pinia에 복사, 컴포넌트에서 `onMounted` + axios/fetch로 직접 조회, Options API 사용
- Minor: `computed`로 둘 값을 `watch`로 동기화, 측정 없이 넣은 `deep` watch, `computed` 안의 부수 효과(상태 변경·API 호출)
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): props만 넘기는 래퍼 컴포넌트, `shared/ui`에 있는 것을 기능 폴더에 다시 만든 컴포넌트, TanStack Query가 주는 상태(`isPending`, `error`, `data`)를 `ref`로 다시 관리, 한 곳에서만 쓰는 몇 줄을 옮긴 composable, 쓰지 않는 props·emit·export

## 배포
- `frontend/Dockerfile`(infra): `npm ci && npm run build`로 만든 `dist/`를 정적 파일로 서빙한다 (Node 서버를 띄우지 않는다). 없는 경로는 `index.html`로 돌려 클라이언트 라우팅이 동작하게 한다
- 프로덕션 빌드에는 mock용 환경변수(`VITE_API_MOCKING` 등)를 넣지 않는다. MSW가 켜지지 않아야 한다 (`frontend-common` 'API 클라이언트·인증·에러')
- CI 명령: `cd frontend && npm ci && npm run lint && npm run build && npm run test`
