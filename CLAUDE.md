# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Job Swipe (display name: "Hirely") is a Tinder-style job discovery iOS app built with SwiftUI. It integrates with the SuperJob API for job search, featuring swipe-based interactions, OAuth authentication, existing resume selection, and vacancy applications.

## Build & Test Commands

```bash
# Build for simulator
xcodebuild -scheme "Job Swipe" -configuration Debug build

# Run tests (uses Swift Testing framework)
xcodebuild -scheme "Job Swipe" test

# Build for device
xcodebuild -scheme "Job Swipe" -configuration Release -sdk iphoneos
```

## Architecture

**MVVM with Combine** - ViewModels use `@MainActor` and `@Published` properties for reactive UI binding.

### Key Data Flow

1. **Authentication**: `OAuthService` (singleton) manages OAuth 2.0 flow with SuperJob, stores tokens in Keychain via `TokenStorage`
2. **Resume Selection**: User selects resume → `ResumeViewModel` posts notification → `JobViewModel` triggers job load
3. **Job Fetching**: `APIService.loadJobsForResume()` sends selected SuperJob resume ID to `/2.0/vacancies/` → `JobDataAdapter` transforms SuperJob format to local `Job` model
4. **Swipe Deck**: `SwipeDeckViewModel` manages card stack, observes `JobViewModel.jobs`, triggers auto-load when ≤8 cards remain
5. **Persistence**: `DataPersistence` saves swipe history to UserDefaults, tracks swiped job IDs for deduplication

### SuperJob Search Flow

The first migration phase intentionally uses existing SuperJob resumes only. Resume creation/editing opens SuperJob on the web.

- Vacancies: `/2.0/vacancies/` with `page`, `count`, `town=4`, optional `keyword`, optional `id_resume`
- Resumes: `/2.0/user_cvs/`, selected `id_cv` is stored in existing `selectedResumeId`
- Applications: `/2.0/send_cv_on_vacancy/` with `id_cv`, `id_vacancy`, optional `comment`
- Activity: `/2.0/messages/history/all/`, with best-effort merge from `/2.0/messages/`

## Key Services

| Service | Purpose |
|---------|---------|
| `OAuthService` | Singleton for OAuth flow, token refresh (5-min expiry check), auth state |
| `APIService` | SuperJob API client with automatic 401/410 refresh retry |
| `TokenStorage` | Keychain wrapper for secure token storage |
| `DataPersistence` | UserDefaults storage for swipe history (limit: 1000 records) |
| `JobDataAdapter` | Transforms SuperJob vacancy format → local `Job` model, parses HTML to Markdown |

## Project Rules

Detailed feature specs are in `/Project rules/`:
- `Architecture.md` - MVVM structure blueprint
- `filtration_rules.md` - Complete cascade filtering algorithm with pseudocode
- `animation_card.md` - Card expansion gesture specs
- `menu.md` - Tab navigation spec (Search/Favorites/History/Profile)

## Important Implementation Details

- **OAuth URL Scheme**: `jobswipe://oauth` (configured in Info.plist)
- **Light mode only**: App forces `.preferredColorScheme(.light)`
- **Portrait only**: Both iPhone and iPad
- **Auto-load threshold**: Fetches next page when ≤8 cards remain
- **Token refresh**: Automatic refresh when token expires in <5 minutes
- **Bug fix markers**: Search for "🐞 Bug fix:" comments for critical fixes (deduplication, undo logic)
- **Secret key**: Read from `SUPERJOB_SECRET_KEY` build setting/Info.plist, never hardcode in Swift

## API Integration

- **Base URL**: `https://api.superjob.ru`
- **OAuth**: `https://www.superjob.ru/authorize/`, `/2.0/oauth2/access_token/`, `/2.0/oauth2/refresh_token/`
- **App header**: all SuperJob API requests must include `X-Api-App-Id`
- **Rate limiting**: 429 status code handled
- **Pagination**: SuperJob list responses use `objects`, `total`, and `more`

## Common Patterns

```swift
// ViewModels are @MainActor with @Published properties
@MainActor
class SomeViewModel: ObservableObject {
    @Published var items: [Item] = []
}

// API calls must await token validation
await OAuthService.shared.ensureValidToken()

// Deduplication check before adding jobs
let unseenJobs = jobs.filter { !swipedJobIds.contains($0.id) }
```


## Behavioral Guidelines (Karpathy)

Bias toward caution over speed. For trivial tasks, use judgment.

### 1. Think Before Coding
**Don't assume. Don't hide confusion. Surface tradeoffs.**
- State assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First
**Minimum code that solves the problem. Nothing speculative.**
- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.
- Ask: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

### 3. Surgical Changes
**Touch only what you must. Clean up only your own mess.**
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it — don't delete it.
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.
- Test: every changed line should trace directly to the user's request.

### 4. Goal-Driven Execution
**Define success criteria. Loop until verified.**
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
```

**Working if:** fewer unnecessary changes in diffs, fewer rewrites from overcomplication, clarifying questions come before implementation rather than after mistakes.

##MCP rules
Always use context7 when I need code generation, setup or configuration steps, or library/API documentation. This means you should automatically use the Context7 MCP tools to resolve library id and get library docs without me having to explicitly ask.
