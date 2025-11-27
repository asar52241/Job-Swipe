# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Job Swipe (display name: "Hirely") is a Tinder-style job discovery iOS app built with SwiftUI. It integrates with the HeadHunter (HH.ru) API for job search, featuring swipe-based interactions, OAuth authentication, and resume-based job recommendations.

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

1. **Authentication**: `OAuthService` (singleton) manages OAuth 2.0 flow with HH.ru, stores tokens in Keychain via `TokenStorage`
2. **Resume Selection**: User selects resume → `ResumeViewModel` posts notification → `JobViewModel` triggers job load
3. **Job Fetching**: `APIService.loadJobsForResume()` uses 8-tier cascade filtering (0-7) → `JobDataAdapter` transforms HH.ru format to local `Job` model
4. **Swipe Deck**: `SwipeDeckViewModel` manages card stack, observes `JobViewModel.jobs`, triggers auto-load when ≤8 cards remain
5. **Persistence**: `DataPersistence` saves swipe history to UserDefaults, tracks swiped job IDs for deduplication

### 8-Tier Cascade Filtering (0-7)

The app progressively relaxes search criteria to ensure results:
0. **HH Recommendations** (Priority): `/resumes/{id}/similar_vacancies` - personalized HH recommendations
1. Role + Specialization + Area + Experience + Resume ID
2. Role + Specialization + Area + Experience
3. Role + Specialization + Area
4. Role + Specialization only
5. Text (resume title) + Area + Experience
6. Text only
7. Area + Experience

Tier 0 uses HH's dedicated recommendation endpoint. If empty/error, falls back to tiers 1-7.
First non-empty tier wins. See `APIService.swift` lines 60-174.

## Key Services

| Service | Purpose |
|---------|---------|
| `OAuthService` | Singleton for OAuth flow, token refresh (5-min expiry check), auth state |
| `APIService` | HH.ru API client with cascade filtering, automatic 401 retry |
| `TokenStorage` | Keychain wrapper for secure token storage |
| `DataPersistence` | UserDefaults storage for swipe history (limit: 1000 records) |
| `JobDataAdapter` | Transforms HH.ru job format → local `Job` model, parses HTML to Markdown |

## Project Rules

Detailed feature specs are in `/Project rules/`:
- `Architecture.md` - MVVM structure blueprint
- `filtration_rules.md` - Complete cascade filtering algorithm with pseudocode
- `animation_card.md` - Card expansion gesture specs
- `menu.md` - Tab navigation spec (Search/Favorites/History/Profile)

## Important Implementation Details

- **OAuth URL Scheme**: `jobswipe://` (configured in Info.plist)
- **Light mode only**: App forces `.preferredColorScheme(.light)`
- **Portrait only**: Both iPhone and iPad
- **Auto-load threshold**: Fetches next page when ≤8 cards remain
- **Token refresh**: Automatic refresh when token expires in <5 minutes
- **Bug fix markers**: Search for "🐞 Bug fix:" comments for critical fixes (deduplication, undo logic)

## API Integration

- **Base URL**: `https://api.hh.ru`
- **OAuth**: `https://hh.ru/oauth/authorize` and `/oauth/token`
- **Rate limiting**: 429 status code handled
- **Pagination**: 20 jobs per page (50 max for Tier 0), ordered by relevance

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


##MCP rules
Always use context7 when I need code generation, setup or configuration steps, or library/API documentation. This means you should automatically use the Context7 MCP tools to resolve library id and get library docs without me having to explicitly ask.