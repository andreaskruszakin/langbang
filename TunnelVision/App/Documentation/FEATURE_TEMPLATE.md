# Feature: <Feature Name>

- Status: Draft | In Progress | Shipped
- Owner: <Person/Team>
- Last Updated: <YYYY-MM-DD>
- Platforms: iOS 18+

## 1. Goal / Purpose
- What user problem does this feature solve?
- Success metrics (e.g., daily active posts, completion rate, latency targets).

## 2. Behavior Overview
- High-level description of what the feature does and when it appears.
- Entry points and exit conditions.
- Permissions or prerequisites.

## 3. User Flow
1. Step one (screen → interaction → expected result)
2. Step two
3. Edge cases (errors, empty states, permission denial)

## 4. Technical Notes (key files, dependencies, architecture)
- Architecture: MVVM, modular (<300 LOC per file), PMR standards.
- Key Types
  - Models: `...`
  - ViewModels: `...`
  - Views: `...`
- Key Files
  - `TunnelVision/<path>/...swift`
  - `TunnelVision/<path>/...swift`
- Services / Networking
  - Supabase tables: `posts`, `comments`, `likes`, `friends`, ...
  - RPC / stored procedures: `...`
  - Storage / CDN: `SupabaseImageURL.transformed(...)`
- Realtime
  - Subscriptions: `startLikesStream`, `stopLikesStream`
- State & Caching
  - `@State`, `@Bindable`, `@Environment(Type.self)`, caches used
- Threading & Performance
  - Background queues, avoiding main-thread stalls, hang-risk mitigation
- Testing
  - Unit tests (target files), mocks, preview data

## 5. Design Notes (HIG alignment)
- Visual style (dark mode, liquid glass, materials)
- Animations and transitions (springs, durations)
- Gestures (drag/swipe regions, conflicts resolved)
- Accessibility (labels, traits, Dynamic Type)
- HIG alignment and rationale

## 6. Open Questions / To-Do
- [ ] Item 1
- [ ] Item 2
- [ ] Nice-to-have improvements

---

### Appendix
- Links: Designs, product notes, related features
- Deep links / routing
- Preview instructions (how to view this feature in isolation)
