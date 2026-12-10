# offer.json

One file per student, in the working folder, UTF-8. Dates are strings
`dd/MM/yyyy`. Amounts are numbers in AUD (no `$`). The build and the gate both
read it; nothing else feeds the letter.

```json
{
  "college": "ACI Construction | ACI Culinary",
  "reference": "<form reference, e.g. ACI0002, or paper>",
  "issueDate": "<today>",
  "startDateAccepted": false,
  "studentChoseToPayMore": false,
  "feeBasis": "",
  "negotiationNote": "",
  "student": {
    "firstName": "<used in 'Dear ...'>",
    "givenNames": "...", "familyName": "...",
    "address": "...", "phone": "...", "email": "...", "gender": "...",
    "dob": "dd/MM/yyyy", "nationality": "...",
    "passportNumber": "...", "passportExpiry": "dd/MM/yyyy",
    "visaSubclass": "... or TBA", "visaExpiry": "dd/MM/yyyy or TBA",
    "agent": "<name and company, or Not applicable (direct application)>",
    "emergencyContact": "<name (relationship)>", "emergencyPhone": "<with country code>",
    "usi": "<USI or To be provided before course completion>",
    "oshc": "<insurer/policy, expiry, self-arranged or arranged by ACI, or To be arranged>"
  },
  "courses": [
    {
      "code": "CPC31020", "title": "Certificate III in Solid Plastering", "cricos": "119200D",
      "aqfLevel": "Level 3", "durationWeeks": 52,
      "durationText": "52 weeks - 44 weeks of training plus 8 weeks of scheduled breaks",
      "timetable": "...", "deliveryMode": "...",
      "structure": "20 units of competency: 15 core units + 5 elective units",
      "assessmentMethods": "...", "licensing": "...", "workPlacement": "...", "description": "...",
      "units": [ { "code": "...", "title": "...", "type": "Core|Elective" } ],
      "url": "<optional; default https://constructionadelaide.sa.edu.au/course/<code>-<title slug>/ - the cover QR code>",
      "image": "<optional; default assets/photos/<code>.jpg - the cover photo>",
      "startDate": "dd/MM/yyyy", "endDate": "dd/MM/yyyy", "endDateOverride": false,
      "fees": {
        "tuition": 0,
        "admin": 0,
        "materials": [ { "item": "Learning resources", "amount": 0 } ]
      },
      "initialPayment": { "tuition": 500, "materials": 200 },
      "advancedStanding": { "evidence": "<only when the earlier course is not in this package, e.g. SIT30821 completed at ACI, transcript on file>" },
      "instalments": 0,
      "instalmentsOverride": false
    }
  ],
  "studentSupplies": [ "Safety work boots", "Gloves", "Eye protection (safety glasses)" ],
  "footer": { "cmsRevision": "3.0", "cmsRevisionDate": "29 Oct 2026", "cmsNextReviewDate": "29 Oct 2028" }
}
```

## Where each value comes from

| Field | Source |
|---|---|
| `issueDate` | Today |
| `student.*` | The application (labels below) |
| `courses[].code/title/cricos/units/...` | Answer to "Which qualification?" + the college website course page |
| `courses[].startDate` | Answer to "Course start date?" (default: the application's preferred start) |
| `courses[].endDate` | start + `durationWeeks` x 7 days; anything else needs `endDateOverride: true` |
| `courses[].fees`, `initialPayment` | Answer to "Confirm the course fee breakdown". Default: leave both out and the build and gate take them from the profile's price list in force on the date of issue (`courses[].fees.promotional` until `promotion.validTo` 30/12/2026, then `.standard`; a profile with `priceLists` - construction - uses its dated lists instead: `early2027` 31/12/2026-31/03/2027, `list2027` from 01/04/2027, a course without that basis falling back to `.standard`). Write them only for negotiated fees. Initial payment never more than $1,500 |
| `courses[].noInitialPayment` | `true` only on a later course in a package when the user waives its initial payment (user, 26 Nov 2026, Gurdhir Singh CPC40120): no initial-payment table or row for that course, and its whole fee, administration fee included, is split over its instalments. The build refuses it on the first course |
| `courses[].firstInstalmentDate` | Only when the user sets when a course's instalments begin (user, 26 Nov 2026, Gurdhir Singh CPC40120 from its start 01/03/2027). Must be the 1st of a month, on or after the start date; the payment-plan sentence names it |
| `courses[].instalmentAmount`, `instalmentsOverride` | Negotiated plan only: a fixed instalment (the last takes the rest) and permission for a count other than the 5/10 rule |
| `feeBasis`, `negotiationNote` | Blank (or `"promotional"` / `"standard"` / a profile `priceLists` basis such as `"early2027"`, which must be the list in force on the date of issue) unless the user gave negotiated fees or a negotiated initial payment; then `"negotiated"` and a note of what changed and who agreed it (kept in the working folder, not printed in the letter) |
| `courses[].instalments` | 0 = rule (5 for <= 26 weeks, 10 for >= 52 weeks, else the profile course's `instalments`: culinary SIT40521 / SIT50422 = 5); a number only when the user chose one (set `instalmentsOverride` if it breaks the rule) |
| package | A second course starts 14 days after the first ends unless the user says otherwise (the template's own rule) |
| `startDateAccepted` | true only when the user has accepted a start date less than 14 days away |
| `footer` | Optional. Overrides the template's controlled-document properties (`cmsDocNumber`, `cmsRevision`, `cmsDocCreatedBy`, `cmsRevisionDate`, `cmsNextReviewDate`) when the user supplies a letter with newer footer details (29 Oct 2026: Rev 3.0, 29 Oct 2026, next review 29 Oct 2028) |
| `studentSupplies` | Website ("Students must bring ...") plus PPE the course needs |

`structure` must state the same counts as `units` (the gate checks
"N units ... C core ... E elective").

## Application labels (online form, and what to key in for paper forms)

Course: "Which course or courses are you applying for?", "When would you like to start?"
About you: "Title", "Given name(s)", "Family name (surname)", "Date of birth", "Gender",
"Email address", "Mobile number", "Country of birth", "Nationality (citizenship)",
"Country you live in now", "Passport number", "Passport country of issue",
"Passport expiry date", "Will you be under 18 on your start date?"
Where you live: "Home address in your country", "Are you in Australia now?",
"Your address in Australia"
Visa: "Does your current visa give you the right to study in Australia?",
"Visa subclass", "Visa expiry date"
Studying in Australia now: "Are you transferring from a VET course at another
Australian provider?", "Do you owe fees to any previous provider?", "Did you meet
your student visa conditions with every previous provider, including course
progress?", "Has a previous course of yours been cancelled?"
Visa history and health cover: "Have you ever been refused a visa ...", "Have you
ever been reported to the Department of Home Affairs ...", "Your OSHC",
"Insurer and policy number", "OSHC expiry date"
Agent: "Are you applying through an education agent?"
English and education: "English test", "Overall score", "Test date", "Test report
number or candidate reference", "Your highest completed qualification, ..."
Emergency contact: "Emergency contact name", "Relationship to you", "Phone, with
country code", "Emergency contact email"
USI: "Your USI, if you already have one"
Background (AVETMISS): language, English proficiency, Indigenous status,
disability, school level and year, prior qualifications, employment, reason
Study plans and support: self-ratings, LLN help, laptop
Credit: "Do you want to apply for credit transfer or recognition of prior learning (RPL)?"
Documents: "Passport (photo page)", "English test result", "Academic certificates and transcripts"
"A short statement of your study goals", "Section: Declaration" (five statements),
"Your full name (signature)"
