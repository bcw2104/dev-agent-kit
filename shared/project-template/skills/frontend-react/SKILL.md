---
name: frontend-react
description: React + TypeScript + Vite, TanStack Query, Zustand, React Hook Form + Zod, React Testing Library. Recommended: largest ecosystem and hiring pool, and the default fit for most web apps.
---

# Frontend React

How to implement the rules of `frontend-common` in React. Read same-titled sections together.

## Default decisions
| Item | Default |
|---|---|
| Frontend | React, TypeScript (`strict`), Vite, React Router, TanStack Query, Zustand, React Hook Form + Zod |
| Style | CSS Modules + CSS variable design tokens (if Tailwind is used, fe-feature installs it in Step 0) |
| Tests | Vitest, React Testing Library, `@testing-library/user-event`, MSW, jsdom |

Pick the latest stable versions in Step 0 and record them in `docs/rules/stack.md`.

## Commands
```bash
cd frontend && npm run dev        # dev server (/api is proxied to the backend, mock off)
cd frontend && npm run dev:mock   # MSW mock (VITE_API_MOCKING=true vite)
cd frontend && npm run build      # type check + build
cd frontend && npm run lint
cd frontend && npm run test       # vitest
cd frontend && npm run preview    # preview the production build (after build)
```

## Skeleton
- fe-feature (0-3): `npm create vite@latest frontend -- --template react-ts`, ESLint, `src/main.tsx` entry point
  - `app/`: `QueryClientProvider`, React Router (`createBrowserRouter` + `RouterProvider`), place for layout placement
  - The common hooks folder is `shared/hooks/`
- fe-reviewer (0-4): `vitest.config.ts` inherits the plugin (`@vitejs/plugin-react`) and alias from `vite.config.ts` with `mergeConfig(viteConfig, defineConfig({ test: { ... } }))`. `src/test/setup.ts` has `@testing-library/jest-dom/vitest` and `cleanup`; `src/test/render.tsx` is the render helper from "Tests"

## Components
- Use function components only. Files are `PascalCase.tsx`, hooks are `useCamelCase.ts`.
- Event handler names: `onXxx` for props, `handleXxx` for internal functions.
- Do not use index as a list `key`.
- Compose with `children`.
- Route-level lazy loading uses `React.lazy` + router dynamic import.
- Use `memo`, `useMemo` and `useCallback` only when there is a measured problem.

## State and forms
| Kind | Tool |
|---|---|
| Global client state (theme, sidebar open, etc.) | Zustand |
| Form state and validation | React Hook Form + Zod (`zodResolver`) |
| Local UI state | `useState` |

- Compute derived values during render. `useMemo` only when it is costly.
- Set up forms as `<form noValidate onSubmit={form.handleSubmit(...)}>`.
- Show server `fieldErrors` with `form.setError(field, { message: reason })`.

## Server state and API calls
- Handle server state with TanStack Query (`useQuery`, `useMutation`). Put hooks in `features/{x}/api`.
- Manage query keys with a per-domain factory:
  ```ts
  export const postKeys = {
    all: ['post'] as const,
    list: (params: PostListParams) => [...postKeys.all, 'list', params] as const,
    detail: (id: number) => [...postKeys.all, 'detail', id] as const,
  };
  ```
- On mutation success, invalidate the related keys with `queryClient.invalidateQueries`.
- Login state is the `useMe()` (`GET /api/auth/me`) query. After a successful login or logout, reload it with `queryClient.refetchQueries({ queryKey: meKey })`. After logout, first clear the previous user's whole cache with `queryClient.clear()` (so it is not visible to the next user). Do not copy user info into Zustand.
- Cancel search queries with `queryFn: ({ signal }) => http.get(url, { signal })`.

## Duplicate request prevention
A synchronous lock with `useRef`. Do not use `isPending`, since it is applied after the next render:
```ts
export function useSubmitLock() {
  const locked = useRef(false);
  return useCallback(async <T>(run: () => Promise<T>): Promise<T | undefined> => {
    if (locked.current) return undefined;   // ignore while in progress
    locked.current = true;
    try { return await run(); } finally { locked.current = false; }
  }, []);
}
// usage: const withLock = useSubmitLock();
//        const onSubmit = form.handleSubmit((v) => withLock(() => mutation.mutateAsync(v)));
//        <form noValidate onSubmit={onSubmit}> ... <Button type="submit" loading={mutation.isPending}>
```
- Navigate after completion with `navigate(path, { replace: true })`.

## Tests
- The render helper (`src/test/render.tsx`) wraps each test in a fresh `QueryClient({ defaultOptions: { queries: { retry: false } } })` and a `MemoryRouter`.
- Duplicate requests (forms): send twice in the same tick.
  ```ts
  fireEvent.click(submitButton); fireEvent.click(submitButton);   // for a form, fireEvent.submit(form) twice
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- Duplicate requests (buttons that are not forms: logout, toggles, etc.): two `fireEvent.click` calls are not enough. If React re-renders synchronously right after the first click and the button becomes disabled, an implementation without a lock also passes. Send both clicks inside one `act`.
  ```ts
  act(() => { button.click(); button.click(); });
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- Hook unit tests use `renderHook`.

## Review checklist
- Blocker: user input in `dangerouslySetInnerHTML`, unvalidated user URL in `href`/`src` (`javascript:`), a data-changing request guarded only by `isPending`/`disabled`
- Major: list `key={index}`, copying server data into Zustand, fetching directly with `useEffect` + axios/fetch in a component
- Minor: `memo`/`useCallback` added without measurement, a value that could be computed during render synced with `useState` + `useEffect`
- Slop (this stack's form of "Slop check" in `docs/rules/review.md`, Major): wrapper components that only pass props, components rebuilt in a feature folder that already exist in `shared/ui`, re-managing state that TanStack Query gives (`isPending`, `error`, `data`) with `useState`, a custom hook that just moves a few lines used in one place, unused props and exports

## Deployment
- `frontend/Dockerfile` (infra): serve the `dist/` built with `npm ci && npm run build` as static files (do not run a Node server). Send unknown paths back to `index.html` so client-side routing works
- Do not put mock environment variables (`VITE_API_MOCKING` etc.) in the production build. MSW must not turn on (`frontend-common` 'API client, auth and errors')
- CI command: `cd frontend && npm ci && npm run lint && npm run build && npm run test`
