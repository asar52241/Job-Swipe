# Similar Vacancies Matching — Design

Date: 2026-06-04

## Problem

The "Похожие вакансии" screen (opened from a rejection chat) currently runs a
single literal SuperJob keyword search using the full vacancy title verbatim,
forced to `town=4`, ordered by date:

```
APIService.shared.searchVacancies(page: 0, perPage: 20, keyword: chat.vacancyName)
```

For a niche/branded title like "Менеджер в Госсекторе (патриотический проект)"
(Синергия), SuperJob's keyword search matches the whole phrase and returns
almost nothing. In practice the list shows only the **source vacancy itself**
(confirmed on device), because we also never exclude it.

## Goal

A cascade that starts narrow (specialization + city) and broadens until it has
~10 relevant results, excludes the source vacancy and already-swiped ones, and
ranks by relevance (client-side) instead of date.

## Inputs

The chat only carries `vacancyName` + `vacancyId`. The view model first calls
`getJobDetails(vacancyId)` to read the rejected vacancy's `catalogues`
(specialization), `town`, `paymentFrom/To`. If that call fails (archived
vacancy), it degrades to the title-only tiers.

## Cascade

Run tiers in order; stop as soon as a tier yields **≥ 10** results after
exclusions. Accumulate results across tiers (deduped) so a thin narrow tier
still contributes.

The **role word** (`head` = first token of the cleaned title, e.g. "менеджер")
leads, because SuperJob `catalogues` are unreliable on their own: some are
cross-cutting tags rather than professions (observed: the Synergy vacancy
carries `catalogues=469,2`, where **2 = "Без опыта, студенты"**). Filtering by
that alone returns a grab-bag (cook, realtor, janitor). Combining the role word
with the catalogue constrains it back to real matches.

| Tier | Query | Notes |
|------|-------|-------|
| 1 | `catalogues[]` + `keyword=head` + `town` | specialization ∩ role ∩ city — narrowest |
| 2 | `keyword=<core>` + `town` | full cleaned title in city |
| 3 | `keyword=head` + `town` | role word in city — workhorse |
| 4 | `catalogues[]` + `town` | specialization in city — broad fallback |
| 5 | `keyword=head`, no town | role word anywhere — last resort |

**Core title:** `vacancyName` lowercased, punctuation/parenthetical stripped,
Russian stopwords/prepositions and employer-name tokens removed
(e.g. "Менеджер в Госсекторе (патриотический проект)" → "менеджер госсекторе").
`head` is its first token ("менеджер").

## Exclusion + ranking (client-side)

- **Exclude:** source `vacancyId`, plus all job IDs in `DataPersistence`
  swipe history.
- **Rank** (SuperJob has no relevance order_field): score each result by
  same-catalogue, same-town, salary proximity to the rejected role, and
  title-token overlap; sort descending. Dedupe by id across tiers.

## Code changes (surgical)

1. **SuperJobModels.swift** — decode a `catalogues` array on `SuperJobVacancy`
   via a small `SuperJobCatalogue` struct exposing leaf specialization IDs.
2. **APIService.swift** — `searchVacancies` gains optional `catalogues: [String]`
   (appends `catalogues[]` query items); add a relevance-friendly path or keep
   date order (ranking is client-side regardless).
3. **SimilarVacanciesView.swift** (VM) — replace `load(keyword:)` with
   `load(vacancyName:vacancyId:)` running the cascade + exclusion + ranking;
   the view UI/card stays as-is.
4. **SimilarVacanciesView** + **ChatView** — pass `vacancyId` through; reuse the
   cascade's total for the "N похожих" count.

No "why similar" badge. Theme/card UI untouched.

## Risks

- **SuperJob `catalogues` JSON shape** verified against a live detail response
  while coding; if absent, Tier 1–2 no-op and we fall to keyword tiers.
- **Relevance ordering is client-side** (SuperJob can't sort by relevance).
