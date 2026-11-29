---
name: frontend-react
description: React + TypeScript + Vite, TanStack Query, Zustand, React Hook Form + Zod, React Testing Library. 추천: 생태계·채용 풀이 가장 크고 대부분의 웹앱에 기본으로 맞다.
---

# Frontend React

`frontend-common`의 규칙을 React로 구현하는 방법이다. 같은 제목 절끼리 함께 읽는다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 프론트 | React, TypeScript(`strict`), Vite, React Router, TanStack Query, Zustand, React Hook Form + Zod |
| 스타일 | CSS Modules + CSS 변수 디자인 토큰 (Tailwind를 쓰면 fe-feature가 0단계에서 설치) |
| 테스트 | Vitest, React Testing Library, `@testing-library/user-event`, MSW, jsdom |

버전은 0단계에서 최신 안정판으로 정해 `docs/rules/stack.md`에 적는다.

## 명령어
```bash
cd frontend && npm run dev        # 개발 서버 (/api는 백엔드로 프록시, mock 꺼짐)
cd frontend && npm run dev:mock   # MSW mock (VITE_API_MOCKING=true vite)
cd frontend && npm run build      # 타입 검사 + 빌드
cd frontend && npm run lint
cd frontend && npm run test       # vitest
cd frontend && npm run preview    # 프로덕션 빌드 미리보기 (build 뒤)
```

## 골격
- fe-feature (0-3): `npm create vite@latest frontend -- --template react-ts`, ESLint, `src/main.tsx` 진입점
  - `app/`: `QueryClientProvider`, React Router(`createBrowserRouter` + `RouterProvider`), 레이아웃 배치 자리
  - 공통 훅 폴더는 `shared/hooks/`
- fe-reviewer (0-4): `vitest.config.ts`는 `mergeConfig(viteConfig, defineConfig({ test: { ... } }))`로 `vite.config.ts`의 플러그인(`@vitejs/plugin-react`)·alias를 이어받는다. `src/test/setup.ts`에 `@testing-library/jest-dom/vitest`와 `cleanup`, `src/test/render.tsx`는 "테스트"의 렌더 헬퍼

## 컴포넌트
- 함수 컴포넌트만 쓴다. 파일은 `PascalCase.tsx`, 훅은 `useCamelCase.ts`.
- 이벤트 핸들러 이름: props는 `onXxx`, 내부 함수는 `handleXxx`.
- 목록 `key`에 index를 쓰지 않는다.
- 합성은 `children`으로 한다.
- 라우트 단위 lazy loading은 `React.lazy` + 라우터 동적 import.
- `memo`, `useMemo`, `useCallback`은 측정된 문제가 있을 때만 쓴다.

## 상태·폼
| 종류 | 도구 |
|---|---|
| 전역 클라이언트 상태 (테마, 사이드바 열림 등) | Zustand |
| 폼 상태와 검증 | React Hook Form + Zod (`zodResolver`) |
| 지역 UI 상태 | `useState` |

- 파생 값은 렌더 중에 계산한다. `useMemo`는 비용이 클 때만.
- 폼은 `<form noValidate onSubmit={form.handleSubmit(...)}>`로 둔다.
- 서버 `fieldErrors`는 `form.setError(field, { message: reason })`로 표시한다.

## 서버 상태·API 호출
- 서버 상태는 TanStack Query(`useQuery`, `useMutation`)로 다룬다. 훅은 `features/{x}/api`에 둔다.
- Query key는 도메인별 팩토리로 관리한다:
  ```ts
  export const postKeys = {
    all: ['post'] as const,
    list: (params: PostListParams) => [...postKeys.all, 'list', params] as const,
    detail: (id: number) => [...postKeys.all, 'detail', id] as const,
  };
  ```
- mutation 성공 시 관련 key를 `queryClient.invalidateQueries`로 무효화한다.
- 로그인 상태는 `useMe()`(`GET /api/auth/me`) 쿼리다. 로그인·로그아웃 성공 뒤 `queryClient.refetchQueries({ queryKey: meKey })`로 다시 불러온다. 로그아웃 뒤에는 그 전에 `queryClient.clear()`로 이전 사용자의 캐시를 모두 비운다 (다음 사용자에게 보이지 않게). 사용자 정보를 Zustand에 복사하지 않는다.
- 검색 쿼리의 취소는 `queryFn: ({ signal }) => http.get(url, { signal })`.

## 중복 요청 방지
`useRef` 동기 잠금. `isPending`은 다음 렌더 이후에 반영되므로 쓰지 않는다:
```ts
export function useSubmitLock() {
  const locked = useRef(false);
  return useCallback(async <T>(run: () => Promise<T>): Promise<T | undefined> => {
    if (locked.current) return undefined;   // 진행 중이면 무시
    locked.current = true;
    try { return await run(); } finally { locked.current = false; }
  }, []);
}
// 사용: const withLock = useSubmitLock();
//       const onSubmit = form.handleSubmit((v) => withLock(() => mutation.mutateAsync(v)));
//       <form noValidate onSubmit={onSubmit}> ... <Button type="submit" loading={mutation.isPending}>
```
- 완료 후 이동은 `navigate(path, { replace: true })`.

## 테스트
- 렌더 헬퍼(`src/test/render.tsx`)는 테스트마다 새 `QueryClient({ defaultOptions: { queries: { retry: false } } })`와 `MemoryRouter`로 감싼다.
- 중복 요청 (폼): 같은 틱에 두 번 보낸다.
  ```ts
  fireEvent.click(submitButton); fireEvent.click(submitButton);   // 폼이면 fireEvent.submit(form) 두 번
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- 중복 요청 (폼이 아닌 버튼: 로그아웃, 토글 등): `fireEvent.click` 두 번으로도 부족하다. 첫 클릭 직후 React가 동기로 다시 그려 버튼이 비활성이 되면 잠금이 없는 구현도 통과한다. 두 클릭을 한 `act` 안에서 보낸다.
  ```ts
  act(() => { button.click(); button.click(); });
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- 훅 단위 테스트는 `renderHook`.

## 리뷰 점검
- Blocker: `dangerouslySetInnerHTML`에 사용자 입력, `href`·`src`에 검증 없는 사용자 URL(`javascript:`), 데이터를 바꾸는 요청을 `isPending`·`disabled`만으로 막음
- Major: 목록 `key={index}`, 서버 데이터를 Zustand에 복사, 컴포넌트에서 `useEffect` + axios/fetch로 직접 조회
- Minor: 측정 없이 넣은 `memo`·`useCallback`, 렌더 중 계산할 수 있는 값을 `useState` + `useEffect`로 동기화
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): props만 넘기는 래퍼 컴포넌트, `shared/ui`에 있는 것을 기능 폴더에 다시 만든 컴포넌트, TanStack Query가 주는 상태(`isPending`, `error`, `data`)를 `useState`로 다시 관리, 한 곳에서만 쓰는 몇 줄을 옮긴 커스텀 훅, 쓰지 않는 props·export

## 배포
- `frontend/Dockerfile`(infra): `npm ci && npm run build`로 만든 `dist/`를 정적 파일로 서빙한다 (Node 서버를 띄우지 않는다). 없는 경로는 `index.html`로 돌려 클라이언트 라우팅이 동작하게 한다
- 프로덕션 빌드에는 mock용 환경변수(`VITE_API_MOCKING` 등)를 넣지 않는다. MSW가 켜지지 않아야 한다 (`frontend-common` 'API 클라이언트·인증·에러')
- CI 명령: `cd frontend && npm ci && npm run lint && npm run build && npm run test`
