# Domestic short-course offer.json

For a domestic student (Australian citizen or permanent resident, New Zealand
citizen, or a visa holder who is not on a student visa) in a short course. No
CRICOS, OSHC, visa or ESOS content. Build with `Build-DomesticLoo.ps1`, gate
with `Test-DomesticLoo.ps1`. Dates are `dd/MM/yyyy` strings; amounts are AUD
numbers.

```json
{
  "type": "domestic-short-course",
  "college": "ACI Culinary",
  "reference": "<form reference>",
  "issueDate": "<today>",
  "feeBasis": "standard",
  "negotiationNote": "",
  "student": {
    "firstName": "...", "givenNames": "...", "familyName": "...", "preferredName": "",
    "dob": "dd/MM/yyyy", "email": "...", "phone": "...", "address": "<street, suburb, state, postcode>",
    "residency": "Australian citizen | Australian permanent resident | New Zealand citizen | Humanitarian visa | Other visa, not a student visa",
    "usi": "<USI, or 'ACI to create' / 'To be provided before the course starts'>",
    "emergencyContact": "<name (relationship)>", "emergencyPhone": "...",
    "under18": false,
    "guardian": { "name": "...", "relationship": "...", "phone": "...", "email": "..." }
  },
  "course": {
    "code": "SITSS00069", "title": "Food Safety Supervision Skill Set",
    "units": [ { "code": "SITXFSA005", "title": "Use hygienic practices for food safety" },
               { "code": "SITXFSA006", "title": "Participate in safe food handling practices" } ],
    "durationText": "2 days, face to face",
    "sessions": [ { "date": "dd/MM/yyyy", "start": "9:00 AM", "end": "5:00 PM" } ],
    "location": "Level 10 West, 50 Grenfell Street, Adelaide SA 5000",
    "entry": "...",
    "description": "<from the website's short-courses page>"
  },
  "fees": {
    "items": [ { "item": "Course fee", "amount": 250 } ],
    "dueText": "In full before the course starts",
    "dueDate": "<optional dd/MM/yyyy; default the day before the first training day>",
    "payer": "Me | <employer, school or person paying>"
  }
}
```

## Where each value comes from

| Field | Source |
|---|---|
| `student.*` | The domestic application (culinaryadelaide.sa.edu.au/apply-domestic): About you, address, emergency contact, USI, residency status, under-18 parent or guardian |
| `course.code/title/units` | The profile (`aci-culinary.json`, SITSS00069) and the short-courses page |
| `course.durationText`, `location` | The profile's `standard` block (user, 28 Oct 2026: 2 days, face to face at Grenfell Street) |
| `course.sessions` | Ask the user: the actual training days and times for this booking |
| `course.assessment/bring` | Leave out to use the profile's `standard` (SITSS00069, user 29 Oct 2026: assessment completed in the LMS, coursework assessed, feedback given and the Statement of Attainment issued once competent; photo ID, your USI, a pen and notepad, a fully charged laptop). A course with no standard: ask the user, never invent |
| `course.entry` | Ask the user if the course page does not say; never invent |
| `course.sessions` (SITSS00069) | Two training days, both Fridays (user, 29 Oct 2026); the gate checks the weekday |
| `fees.items` | Standard: one fee of $250 (user, 29 Oct 2026, replacing $150), paid in full before the course starts; negotiated only on the user's answer, with `feeBasis` and `negotiationNote` |
| `fees.payer` | The application's "Who will pay your fees?"; an employer is invoiced |

Deadlines (accept by, pay by) move back to the Friday when they fall on a
weekend. The total paid in advance may not exceed $1,500 (Compliance Standard 18,
ACI Fees and Refunds Policy).
