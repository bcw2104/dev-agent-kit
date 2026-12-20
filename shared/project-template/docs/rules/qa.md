# QA department rules

qa uses these for the verdict, and the PM uses them to check the verdict in the QA report.

## Bug severity and verdict
| Severity | Criteria |
|---|---|
| **Critical** | Data corruption, security issue, core flow cannot be performed |
| **Major** | Acceptance criteria failure, functional error that has a workaround, duplicate submission creates 2 records, fails the quality criteria below |
| **Minor** | Wording, display, minor UI issue |

- **PASS**: All acceptance criteria PASS and 0 Critical/Major bugs. Anything else is FAIL.
- **Quality criteria** (based on a production build preview, Lighthouse mobile settings, judged by the **median of 3 measurements per page**): LCP ≤ 2.5 s, CLS ≤ 0.1, TBT ≤ 200 ms. INP ≤ 200 ms when it can be measured. 0 serious/critical axe violations.
