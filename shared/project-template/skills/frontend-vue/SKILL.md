---
name: frontend-vue
description: Vue 3 (Composition API) + TypeScript + Vite, TanStack Query (Vue), Pinia, VeeValidate + Zod, Vue Testing Library. Recommended: simple syntax and quick to learn, suited to small teams or a fast start.
---

# Frontend Vue

How to implement the rules of `frontend-common` in Vue 3. Read same-titled sections together.

## Default decisions
| Item | Default |
|---|---|
| Frontend | Vue 3, TypeScript (`strict`, `vue-tsc`), Vite, Vue Router, TanStack Query (`@tanstack/vue-query`), Pinia, VeeValidate + Zod (`@vee-validate/zod`) |
| Style | CSS Modules (`<style module>`) + CSS variable design tokens (if Tailwind is used, fe-feature installs it in Step 0) |
| Tests | Vitest, Vue Testing Library (`@testing-library/vue`), `@testing-library/user-event`, `@testing-library/jest-dom`, MSW, jsdom |

Pick the latest stable versions in Step 0 and record them in `docs/rules/stack.md`.

## Commands
```bash
cd frontend && npm run dev        # dev server (/api is proxied to the backend, mock off)
cd frontend && npm run dev:mock   # MSW mock (VITE_API_MOCKING=true vite)
cd frontend && npm run build      # vue-tsc type check + build
cd frontend && npm run lint
cd frontend && npm run test       # vitest
cd frontend && npm run preview    # preview the production build (after build)
```

## Skeleton
- fe-feature (0-3): `npm create vite@latest frontend -- --template vue-ts`, ESLint (`eslint-plugin-vue`), `src/main.ts` entry point
  - `app/`: `app.use(VueQueryPlugin)`, Vue Router (`createRouter` + `createWebHistory`), Pinia, place for layout placement
  - The common hooks (composable) folder is `shared/composables/`. Read `frontend-common`'s `shared/hooks/` as this name
- fe-reviewer (0-4): `vitest.config.ts` inherits the Vue plugin (`@vitejs/plugin-vue`) and alias from `vite.config.ts` with `mergeConfig(viteConfig, defineConfig({ test: { ... } }))` (without it `.vue` files cannot be read). `src/test/setup.ts` has `@testing-library/jest-dom/vitest` and `cleanup`; `src/test/render.ts` is the render helper from "Tests"

## Components
- Use only `<script setup lang="ts">` + Composition API. Files are `PascalCase.vue`, composables are `useCamelCase.ts`.
- Props use `defineProps<T>()`, events use `defineEmits<T>()`. Emit names are `update:xxx` or a `xxx` verb form, internal functions are `handleXxx`.
- Do not use index as the `:key` of `v-for`.
- Compose with slots.
- Route-level lazy loading is the route's `component: () => import(...)`; other lazy components use `defineAsyncComponent`.

## State and forms
| Kind | Tool |
|---|---|
| Global client state (theme, sidebar open, etc.) | Pinia |
| Form state and validation | VeeValidate + Zod (`toTypedSchema`) |
| Local UI state | `ref` |

- Keep derived values as `computed`.
- Set up forms as `<form novalidate @submit="onSubmit">` (`onSubmit = handleSubmit(...)`).
- Show server `fieldErrors` with `setFieldError(field, reason)`.

## Server state and API calls
- Handle server state with `@tanstack/vue-query` (`useQuery`, `useMutation`). Put composables in `features/{x}/api`. Pass reactive arguments as a `computed` query key.
- Manage query keys with a per-domain factory:
  ```ts
  export const postKeys = {
    all: ['post'] as const,
    list: (params: PostListParams) => [...postKeys.all, 'list', params] as const,
    detail: (id: number) => [...postKeys.all, 'detail', id] as const,
  };
  ```
- On mutation success, invalidate the related keys with `queryClient.invalidateQueries` (`useQueryClient()`).
- Login state is the `useMe()` (`GET /api/auth/me`) query. After a successful login or logout, reload it with `queryClient.refetchQueries({ queryKey: meKey })`. After logout, first clear the previous user's whole cache with `queryClient.clear()` (so it is not visible to the next user). Do not copy user info into Pinia.
- Cancel search queries with `queryFn: ({ signal }) => http.get(url, { signal })`.

## Duplicate request prevention
Lock synchronously with a plain, non-reactive variable. Each call to the composable creates a new lock; do not put it outside the component (at module top level):
```ts
export function useSubmitLock() {
  let locked = false;
  return async <T>(run: () => Promise<T>): Promise<T | undefined> => {
    if (locked) return undefined;   // ignore while in progress
    locked = true;
    try { return await run(); } finally { locked = false; }
  };
}
// usage: const withLock = useSubmitLock();
//        const onSubmit = handleSubmit((v) => withLock(() => mutation.mutateAsync(v)));
//        <form novalidate @submit="onSubmit"> ... <Button type="submit" :loading="mutation.isPending.value">
```
- Navigate after completion with `router.replace(path)`.

## Tests
- The render helper (`src/test/render.ts`) passes a fresh `QueryClient({ defaultOptions: { queries: { retry: false } } })` through `VueQueryPlugin`, and a memory history (`createMemoryHistory`) router, via `global.plugins` for each test.
- Duplicate requests: send two events back to back without `await`. In Vue the DOM update is on the next tick, so the second event also arrives in the same tick (same for buttons that are not forms).
  ```ts
  fireEvent.click(submitButton); fireEvent.click(submitButton);   // for a form, fireEvent.submit(form) twice
  await waitFor(() => expect(handlerCalls).toBe(1));
  ```
- Composable unit tests call it inside a test component or wrap it with a `withSetup` helper.

## Review checklist
- Blocker: user input in `v-html`, unvalidated user URL in `:href`/`:src` (`javascript:`), a data-changing request guarded only by `isPending`/`disabled`
- Major: `:key="index"` in `v-for`, copying server data into Pinia, fetching directly with `onMounted` + axios/fetch in a component, using the Options API
- Minor: syncing with `watch` a value that should be `computed`, a `deep` watch added without measurement, side effects (state changes, API calls) inside `computed`
- Slop (this stack's form of "Slop check" in `docs/rules/review.md`, Major): wrapper components that only pass props, components rebuilt in a feature folder that already exist in `shared/ui`, re-managing state that TanStack Query gives (`isPending`, `error`, `data`) with `ref`, a composable that just moves a few lines used in one place, unused props, emits and exports

## Deployment
- `frontend/Dockerfile` (infra): serve the `dist/` built with `npm ci && npm run build` as static files (do not run a Node server). Send unknown paths back to `index.html` so client-side routing works
- Do not put mock environment variables (`VITE_API_MOCKING` etc.) in the production build. MSW must not turn on (`frontend-common` 'API client, auth and errors')
- CI command: `cd frontend && npm ci && npm run lint && npm run build && npm run test`
