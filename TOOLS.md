# AI Tool Contracts

The MCP-style layer: capability is exposed to the AI as a small number of
typed, documented tools rather than raw query access. This file is the
canonical schema reference — `AssetInvestigationService`, the AI prompt
context, and all mocks in tests must match these shapes exactly. If you
change a field here, update the Apex `Input`/`Output` inner classes and the
contract table in `Plant_Intelligence_Copilot_Documentation.docx` Section 6
in the same change.

Every tool below independently enforces Salesforce sharing rules, CRUD, and
field-level security (`WITH USER_MODE`) before returning data. None of them
write data.

---

## 1. `getAssetFailureHistory`

Primary evidence source for the investigation.

**Input**
```json
{
  "assetId": "string (Salesforce Id, required)"
}
```

**Output**
```json
{
  "records": [
    {
      "workOrderId": "string",
      "closedDate": "date",
      "failureCode": "string",
      "technicianNotes": "string",
      "resolutionSummary": "string"
    }
  ],
  "recordCount": "integer",
  "dataQuality": "enum: SUFFICIENT | SPARSE | INSUFFICIENT"
}
```

`dataQuality` drives the fallback decision in `AssetInvestigationService` —
`INSUFFICIENT` means the AI call is skipped entirely.

---

## 2. `findSimilarFailures`

Detects repeat-failure patterns across the same or similar assets.

**Input**
```json
{
  "failureCode": "string (required)",
  "assetFamily": "string (required)"
}
```

**Output**
```json
{
  "matches": [
    {
      "assetId": "string",
      "workOrderId": "string",
      "closedDate": "date",
      "failureCode": "string",
      "resolutionSummary": "string",
      "sameAssetAsOriginal": "boolean"
    }
  ],
  "matchCount": "integer"
}
```

---

## 3. `getApprovedProcedure`

Grounds recommended checks in an approved procedure rather than AI
guesswork.

**Input**
```json
{
  "failureCode": "string (required)",
  "assetFamily": "string (optional — filters applicableFamilies in SOP catalog)"
}
```

**Output**
```json
{
  "procedureFound": "boolean",
  "procedureReference": "string | null",
  "procedureSummary": "string | null",
  "procedureVersion": "string | null"
}
```

SOP catalog entries (static resource JSON) must include `approvalStatus`,
`version`, `effectiveFrom`, `effectiveTo`, and `applicableFamilies`. Only
**Approved**, in-date, family-matching procedures return `procedureFound: true`.

If `procedureFound` is `false`, the brief must say so explicitly rather than
letting the AI invent a check.

---

## Using these contracts

- **In Apex**: each tool's `Input`/`Output` inner classes mirror these shapes
  field-for-field. See `ARCHITECTURE.md` for how `AssetInvestigationService`
  calls them.
- **In tests**: mocked tool responses must conform to these schemas — see
  `AGENTS.md` Section 4 for required test scenarios per tool (happy path,
  sparse data, access-denied).
- **In the AI prompt context**: only fields listed here are passed to the AI
  layer. Do not pass raw SOQL results or unlisted fields into the prompt.