# Education Duplication Fix

## Problem

When creating a resume through the app and selecting education from the user's HH.ru profile, the app was sending **full education data** (name, organization, result, year) to the POST /resumes endpoint. This caused HH.ru to create **duplicate education entries** instead of referencing the existing ones.

## Root Cause

1. **Missing ID fields**: The `ResumeEducationItem` model didn't capture the `id`, `name_id`, `organization_id`, and `result_id` fields returned by HH.ru API
2. **Computed IDs**: `EducationFromProfile` used a computed ID (`"\(name)_\(year ?? 0)"`) instead of the real HH.ru ID
3. **Wrong API format**: The `toAPIFormat()` method sent full education data for all education entries, even those from the profile

## Solution

### Step 1: Updated Data Models

#### Resume.swift:140-161
Added ID fields to `ResumeEducationItem` to capture HH.ru education IDs:
```swift
struct ResumeEducationItem: Codable, Equatable {
    let id: String?  // ID of the education entry
    let name: String
    let nameId: String?  // ID of educational institution
    let organization: String?
    let organizationId: String?  // ID of faculty/organization
    let result: String?
    let resultId: String?  // ID of specialization
    let year: Int?
}
```

#### APIService.swift:1180-1218
Updated `EducationFromProfile` to store real HH.ru IDs:
```swift
struct EducationFromProfile: Codable, Identifiable, Equatable {
    let id: String  // Real ID from HH.ru API (not computed!)
    let name: String
    let nameId: String?
    let organization: String?
    let organizationId: String?
    let result: String?
    let resultId: String?
    let year: Int?
    // ...
}
```

#### ResumeWizard.swift:373-391
Updated `EducationEntry` to distinguish existing vs new education:
```swift
struct EducationEntry: Identifiable, Equatable {
    let id: UUID = UUID()
    var existingEducationId: String?  // If set, reference existing HH education
    var institutionName: String = ""
    // ... other fields for new education

    var isExistingEducation: Bool {
        existingEducationId != nil
    }
}
```

### Step 2: Fixed Education Loading (APIService.swift:517-546)

Updated `loadEducationFromResumes()` to extract and use real HH IDs:
```swift
for item in primaryItems {
    guard let educationId = item.id else {
        print("⚠️ Education item missing ID, skipping: \(item.name)")
        continue
    }

    let educationEntry = EducationFromProfile(
        id: educationId,  // Use real HH ID
        name: item.name,
        nameId: item.nameId,
        // ... other fields
    )

    educationDict[educationId] = educationEntry
}
```

### Step 3: Fixed Resume Submission (ResumeWizard.swift:181-208)

Updated `toAPIFormat()` to send ONLY IDs for existing education:
```swift
"primary": educationItems.map { item -> [String: Any] in
    if let existingId = item.existingEducationId {
        // Existing education: send ONLY the ID
        print("📚 Using existing education ID: \(existingId)")
        return ["id": existingId]
    } else {
        // New education: send full data
        var entry: [String: Any] = [
            "name": item.institutionName
        ]
        // ... add organization, result, year
        print("📚 Creating new education: \(item.institutionName)")
        return entry
    }
}
```

### Step 4: Fixed Resume Wizard Logic (ResumeWizardViewModel.swift:510-530)

Updated `submitResume()` to use education IDs:
```swift
for profileEducation in selectedProfileEducations {
    var entry = EducationEntry()
    entry.existingEducationId = profileEducation.id  // Set HH ID
    // Full fields are for display only
    entry.institutionName = profileEducation.name

    if !wizardData.educationItems.contains(where: { $0.existingEducationId == entry.existingEducationId }) {
        wizardData.educationItems.append(entry)
    }
}
```

### Step 5: Added Logging (APIService.swift:843-860)

Enhanced logging for resume-related endpoints to debug education structure:
```swift
if endpoint.contains("/conditions") || endpoint.contains("/resumes/") {
    // Log full JSON response for debugging
    print("📥 FULL RESPONSE:\n\(prettyString)")
}
```

## Testing

### Test Case 1: Single Education from Profile
1. Create resume with one education from profile
2. Check HH.ru profile → should show **1 education** (not 2)
3. Check request logs → should send `{"id": "..."}`

### Test Case 2: Multiple Educations from Profile
1. Create resume with 2 educations (e.g., Bachelor + Master)
2. Check HH.ru profile → should show **2 educations** (not 4)
3. Check request logs → should send `[{"id": "edu1"}, {"id": "edu2"}]`

### Test Case 3: Mixed (Profile + New)
1. Create resume with 1 education from profile + 1 new education
2. Check HH.ru profile → should show **2 educations total** (1 existing + 1 new)
3. Check request logs → should send `[{"id": "edu1"}, {"name": "New Uni", ...}]`

### Test Case 4: New Education Only
1. Create resume with new education (not from profile)
2. Check HH.ru profile → should show **1 new education**
3. Check request logs → should send `{"name": "...", "organization": "...", ...}`

## Validation

Added assertion to prevent regression:
```swift
assert(item.existingEducationId == nil,
       "❌ VALIDATION ERROR: Cannot send both ID and full education fields")
```

## Important Notes

1. **ID is mandatory**: HH.ru returns `id` field for existing education items. If missing, we skip the item with a warning.
2. **Backward compatibility**: New education (user-entered) still works as before - sends full data.
3. **Deduplication**: Uses real HH IDs to prevent duplicate selection in wizard.
4. **Logging**: Enhanced logging helps verify correct behavior in production.

## Files Modified

1. `/Job Swipe/Models/Resume.swift` - Added ID fields to ResumeEducationItem
2. `/Job Swipe/Services/APIService.swift` - Fixed EducationFromProfile, loadEducationFromResumes(), added logging
3. `/Job Swipe/Models/ResumeWizard.swift` - Updated EducationEntry, fixed toAPIFormat()
4. `/Job Swipe/ViewModels/ResumeWizardViewModel.swift` - Fixed submitResume() logic

## References

- HH.ru API documentation: https://github.com/hhru/api
- Web search results indicated that education items have `id`, `name_id`, `organization_id`, `result_id` fields
- Context7 documentation for HH.ru API

---

**Status**: ✅ Implemented and build successful

**Build Result**: BUILD SUCCEEDED (iOS Simulator)

**Next Steps**:
1. Test with real HH.ru account
2. Verify that existing educations are not duplicated
3. Monitor request/response logs to confirm correct API format
