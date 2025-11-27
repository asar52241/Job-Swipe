# Debug Instructions for Education Issue

## Current Status

I've reverted the "skip education from profile" logic because it caused education to not be saved at all. Now education from profile WILL be sent to the API.

## What I Need From You

Please try creating a resume again with education from your profile, and **share the console logs**. Look for this section:

```
📚 === EDUCATION DEBUG ===
ℹ️ User selected X education(s) from profile:
  - [Education Name] (Year) | org: ... | result: ...
ℹ️ Already in wizardData: X education(s)
  [0] [Education Name] (Year) | faculty: ... | spec: ...
✅ Added from profile: ...
📊 Total education items to send: X
======================

📦 Submitting resume with data:
{
  "education": {
    "primary": [...]
  }
}
```

## What to Check

1. **Is education data populated correctly?**
   - Check if `institutionName`, `faculty`, `specialization`, `year` are filled

2. **Is it being sent to API?**
   - Check the JSON in "📦 Submitting resume with data"
   - Should see `"primary": [{"name": "...", "organization": "...", ...}]`

3. **What happens after submission?**
   - Does resume get created successfully?
   - Does education show correctly on HH.ru?
   - Are there duplicates?

## Possible Issues

### Issue 1: Education data is empty
**Symptom**: `institutionName` is empty in logs
**Cause**: Data not being loaded from profile correctly
**Solution**: Need to fix `loadEducationFromResumes()` or data mapping

### Issue 2: Education not in API request
**Symptom**: `"primary": []` in JSON
**Solution**: Education items not being added to wizardData

### Issue 3: Duplicates on HH.ru
**Symptom**: Same education appears twice on website
**Cause**: Could be multiple reasons:
- Creating multiple resumes with same education
- Data doesn't match exactly (different organization/result)
- HH.ru doesn't deduplicate across resumes

## Next Steps

After you share the logs, I'll know exactly what's wrong and can fix it properly.
