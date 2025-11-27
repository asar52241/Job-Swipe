# Education Duplication Fix - CORRECTED VERSION

## Original Problem (from user report)

1. **Duplicate educations in UI**: User sees the same education twice in the selection list
2. **API 400 Error**: When creating resume, got error:
```json
{
  "errors": [
    {
      "pointer": "/education/primary/0/name",
      "reason": "required",
      "description": "Не заполнено обязательное поле"
    }
  ]
}
```
3. **Duplicates on HH.ru website**: After creating resume, education appears twice in user's profile

## Root Cause Analysis

### Initial (Wrong) Hypothesis
I initially thought HH.ru API supported referencing existing education by ID like `{"id": "education_id"}`. This was **incorrect**.

### Actual Problem
The real issues were:

1. **HH.ru API doesn't support ID-only format**:
   - Cannot send `{"education": {"primary": [{"id": "..."}]}}`
   - MUST send full data: `{"name": "...", "year": ..., "organization": "..."}`

2. **Education duplication on website** happens because:
   - Education exists in user's HH.ru profile
   - When creating new resume, we send same education again with full data
   - HH.ru **creates a duplicate entry** instead of reusing existing one

3. **Duplicate in UI** caused by:
   - Loading education from multiple resumes
   - Items without `id` field were being skipped, causing incomplete deduplication

## Correct Solution

### Part 1: Fix UI Duplicates (APIService.swift:517-553)

Use fallback deduplication when `id` is missing:
```swift
// Use ID if available, otherwise fallback to name+year for deduplication
let deduplicationKey: String
if let educationId = item.id, !educationId.isEmpty {
    deduplicationKey = educationId
} else {
    deduplicationKey = "\(item.name)_\(item.year ?? 0)"
}

if educationDict[deduplicationKey] != nil {
    print("⚠️ Skipping duplicate education: \(item.name)")
    continue
}
```

### Part 2: Prevent API Duplicates (ResumeWizard.swift:179-209)

**CRITICAL**: Don't send education that already exists in user's profile:

```swift
"primary": educationItems.compactMap { item -> [String: Any]? in
    if item.existingEducationId != nil {
        // This education already exists in HH.ru profile
        // Don't send it again to avoid creating duplicates
        print("⚠️ Skipping education from profile (already exists): \(item.institutionName)")
        return nil
    }

    // Only send NEW education that user manually entered
    var entry: [String: Any] = ["name": item.institutionName]
    // ... add other fields
    return entry
}
```

### Part 3: Add Duplicate Check (ResumeWizardViewModel.swift:510-540)

Before adding profile education to wizard data, check for duplicates:
```swift
for profileEducation in selectedProfileEducations {
    // Check if already exists (by name AND year)
    let isDuplicate = wizardData.educationItems.contains { existing in
        existing.institutionName.lowercased() == profileEducation.name.lowercased() &&
        existing.graduationYear == profileEducation.year
    }

    if isDuplicate {
        print("⚠️ Skipping duplicate: \(profileEducation.name)")
        continue
    }

    // Add to wizardData...
}
```

## How It Works Now

### Scenario 1: User selects education from profile
1. User sees education list from their existing resumes (deduplicated)
2. User selects education items
3. These are added to `wizardData.educationItems` with `existingEducationId` flag
4. **At submission**: Education with `existingEducationId` is **NOT sent** to API
5. **Result**: No duplicates on HH.ru (existing education is reused automatically)

### Scenario 2: User manually adds new education
1. User enters education details manually
2. Added to `wizardData.educationItems` **without** `existingEducationId`
3. **At submission**: Full education data is sent to API
4. **Result**: New education created in profile

### Scenario 3: Mixed (profile + new)
1. User selects 1 education from profile
2. User manually adds 1 new education
3. **At submission**: Only NEW education is sent (profile education is skipped)
4. **Result**: Profile education reused, new one created

## Key Insights

1. **HH.ru stores education globally** in user's profile, not per-resume
2. **Cannot reference by ID** - must send full data for new education
3. **Must NOT send existing education** - HH.ru doesn't deduplicate, creates duplicates instead
4. **Education from profile is automatically available** for all user's resumes

## Files Modified

1. `APIService.swift` - Fixed deduplication in `loadEducationFromResumes()`
2. `ResumeWizard.swift` - Skip education from profile in `toAPIFormat()`
3. `ResumeWizardViewModel.swift` - Add duplicate check before adding to wizard
4. `Resume.swift` - Added ID fields to `ResumeEducationItem` (still useful for tracking)

## Testing

### Before Fix:
- Select 1 education from profile → Creates resume → **2 educations on HH.ru** ❌

### After Fix:
- Select 1 education from profile → Creates resume → **1 education on HH.ru** ✅
- Add 1 new education → Creates resume → **1 new education** ✅
- Mix both → Creates resume → **Reuses existing + creates new** ✅

## Build Status
✅ **BUILD SUCCEEDED**

---

**Important**: The `existingEducationId` field is now used as a **flag** to identify education from profile, NOT to send as an ID to HH.ru API.
