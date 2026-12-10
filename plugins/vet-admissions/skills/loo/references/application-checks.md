# Application checks

Run every check against `application.json` (or the paper form) before writing
`offer.json`. Report each flag as: check, the field and value seen, what it
means, what to do. **stop** = no letter until the user resolves it.

| # | Check | How | Flag / action |
|---|---|---|---|
| 1 | Course ticked | "Which course or courses are you applying for?" `selected` | None ticked, or White Card only: **stop**, ask. More than one: a package; one Course Details block per course. |
| 2 | Course is a CRICOS course | CRICOS code in the option text vs the website | Mismatch: use the website's code and flag. |
| 3 | Start date | "When would you like to start?" | Less than 14 days after today: the student cannot accept, pay, get a CoE and attend orientation in time. Ask for the next intake. Not an ACI intake date: ask. |
| 4 | Age | Date of birth vs start date; "Will you be under 18 on your start date?" | Under 18 at start: **stop**. National Code Std 5 welfare arrangements (CAAW or parent/relative) needed first. |
| 5 | Name and signature | Given + family name vs "Your full name (signature)" | Different: flag. Declarations: every statement under "Section: Declaration" must be `selected`, and the form signed. Missing: **stop**. |
| 6 | Passport | Expiry vs course end date | Expires before course end: flag (renew before visa application/extension). |
| 7 | Visa (onshore) | "Are you in Australia now?", "Does your current visa give you the right to study", subclass, expiry | No right to study: **stop**. Visa expires before course end: flag, new visa needed. |
| 8 | Currently studying elsewhere | "Are you transferring...", the study statement (e.g. "currently studying a Master of...") | Transferring within the first 6 months of the principal course: needs a release letter (National Code Std 7) before a CoE. Moving from a higher AQF course to VET: flag that a new student visa may be needed; recommend registered migration advice; check PRISMS for current CoEs. |
| 9 | History | Owes fees, did not meet visa conditions, course cancelled, visa refused/cancelled, reported to DHA | Any "Yes" (or "No" to meeting conditions): flag for the admissions decision; ask for details. |
| 10 | OSHC | "Your OSHC", policy number, expiry | No cover arranged: flag (Part D options). Expiry before visa/course end: flag. |
| 11 | English | Test, overall score, date, report number | Below Part A4 minimum (IELTS 5.5, no band below 5.0; PTE 42; Duolingo 95): flag. Test more than 2 years old at application: flag (results normally valid 2 years). Report number equal to the passport number: flag, probably entered wrong. |
| 12 | LLN and support | Self-ratings, "need any help", disability | Any help needed or disability: flag for pre-enrolment LLN assessment / reasonable adjustment. ACI assesses LLN before enrolment (Level 3) in every case. |
| 13 | Laptop | "Will you have a laptop..." | Not Yes: flag (condition of enrolment). |
| 14 | USI | "Your USI" | Present: must be exactly 10 letters/digits; any other length: flag, verify in the USI registry. Absent: fine, A3 requires it before completion. |
| 15 | Documents | Passport, English test result, academic certificates | Any missing: flag; request before CoE. |
| 16 | Credit / RPL | "Do you want to apply for credit transfer or RPL?" | Yes: flag; Part B process; fees may change. |
| 17 | Agent | "Are you applying through an education agent?" | Yes: record agent name and company in Personal Details. |
| 18 | Genuine student | "A short statement of your study goals" | Read it. Flag anything a GS assessment would query (course downgrade, unclear funding, mismatch with background). Do not decide it. |
| 19 | Emergency contact | Name, relationship, phone with country code | Missing: flag; required by the letter. |
| 20 | Address | Australian address when in Australia | Missing state/postcode: complete it if obvious (e.g. suburb + SA), else ask. |

The online form draws an unselected option in grey and a selected one in bold;
`Read-Application.ps1` uses that to fill `selected`. If a field shows no
`selected` option where one is required, read the PDF page yourself before
deciding the student skipped it.
