# Testing Guide

Step-by-step for running every test layer against the Plant Intelligence
Copilot MVP. This is the practical companion to the requirements in
`AGENTS.md` Section 4 — that file says *what's required*; this file says
*how to actually run it*.

Run these in order. Don't skip to deployment if an earlier step fails.

---

## 0. Prerequisites

```bash
sf --version        # Salesforce CLI installed
node --version       # Node.js installed
npm --version
sf org list --all    # confirm "devhub" alias is authenticated
```

Expected: `devhub` appears in the org list, marked as a Dev Hub.

---

## 1. Create the scratch org

```bash
sf org create scratch -f config/project-scratch-def.json -v devhub -a pic-dev -y 7 --set-default
```

Expected: a success message with the new org's username and `pic-dev` set
as the default/alias. If this fails, check `config/project-scratch-def.json`
exists and `devhub` has remaining scratch org allocation (`sf org list` shows
usage).

---

## 2. Deploy source

```bash
sf project deploy start -o pic-dev
```

Expected: `Deployed Source` with every component listed as `Created`, no
`Failed` rows. If something fails here, fix it before running any tests —
broken metadata will cause confusing downstream test failures.

---

## 3. Assign permissions and load demo data

```bash
# Duplicate PermissionSetAssignment on re-run is expected — assignment already exists.
# Duplicate PermissionSetAssignment on re-run is expected — assignment already exists.
sf org assign permset -o pic-dev -n Plant_Intelligence_Copilot_User
sf apex run -o pic-dev -f scripts/apex/loadDemoData.apex
```

Expected: permset assignment confirmed; the Apex script runs with no
`FAILED` compile or execution result. Spot-check in the org:

```bash
sf data query -o pic-dev -q "SELECT Id, Name FROM Asset WHERE Name LIKE '%Demo%'"
sf data query -o pic-dev -q "SELECT Id, Status, Asset.Name FROM WorkOrder"
```

Expected: 1 demo Asset, 3–4 WorkOrders linked to it.

---

## 4. Apex unit tests

sf apex run test -o pic-dev --test-level RunLocalTests --code-coverage --result-format human --wait 10
sf apex run test -o pic-dev --test-level RunLocalTests --code-coverage --result-format human
```

Expected:
- All test methods pass (0 failures).
- Each touched class shows ≥90% coverage in the coverage table.
- No `SeeAllData` warnings.

If a test fails: read the failure message first — do not change
`WITH USER_MODE` or sharing enforcement to make it pass (see `AGENTS.md`
Section 2, non-negotiables). Fix the test's data setup or permission set
instead.

**Required scenarios to confirm are present** (per tool, per `AGENTS.md`
Section 4):
- [ ] Happy path — sufficient data, permitted user
- [ ] Sparse/missing data — confirms fallback, not an exception
- [ ] Access-denied — unpermissioned user gets empty/limited result, not a
      thrown security exception

---

## 5. LWC unit tests (Jest)

```bash
npm install     # first run only
npm run test:unit
```

Expected: all `investigateFailure.test.js` cases pass.

**Required scenarios to confirm are present:**
- [ ] Button renders and calls the correct Apex method
- [ ] Renders the history/brief view given a mocked response
- [ ] Renders a visible error state on a failed call (no blank screen)

---

## 6. Deploy validation (check-only, full test run)

This is the gate that should run before any merge — it catches
metadata/dependency issues unit tests won't.

```bash
sf project deploy validate -o pic-dev --test-level RunLocalTests
```

Expected: `Deploy Validate` succeeds, Apex test results embedded in the
output all pass, no component errors.

---

## 7. Static analysis (Code Analyzer)

```bash
sf scanner run --target "force-app/**/*.cls,force-app/**/*.js" \
  --engine pmd,eslint,retire-js --format table

sf scanner run dfa --target "force-app/main/default/classes" --format table
```

Expected: no **High**-severity findings. The `dfa` (Graph Engine) run
specifically checks FLS/CRUD and SOQL-injection paths — treat any High
finding here as a blocker given this project's enforced-sharing guardrail.

Severity policy (per `AGENTS.md` Section 4):
- **High** → fix before proceeding, no exceptions.
- **Medium** → fix, or justify with an inline comment.
- **Low** → optional.

---

## 8. Manual smoke test (demo walkthrough)

```bash
sf org open -o pic-dev
```

1. Open the demo Asset record (sidebar should show **Plant Intelligence Copilot** without manual page edits).
1. Open the demo Asset record.
2. Click **Investigate This Failure**.
3. Confirm the matched history renders, including the repeated failure
   code's prior occurrence.
4. Toggle the AI admin setting **off** (Phase 3+) and re-run — confirm the
   fallback view still works and nothing errors.
5. As a user without sharing access to the Asset, confirm the tool returns
   an empty/limited result rather than an error that leaks data existence.

---

## 9. Definition of done

Before calling any change complete, confirm every box in `AGENTS.md`
Section 5 is checked — coverage, Jest, deploy validate, Code Analyzer, no
new custom objects without a scope update, AI-off fallback still works, and
`TOOLS.md`/the docx updated if any tool contract changed.

---

## 10. Real Einstein / Agentforce AI (Prompt Builder)

Scratch orgs and unit tests use the **grounded composer** (deterministic brief, no
Einstein license). To exercise **native Prompt Builder / Einstein LLM** in an
Agentforce-capable org:

1. **Use an org with Einstein Generative AI** (Agentforce dev org, Einstein trial,
   or production with Prompt Builder enabled) — not a plain scratch org unless
   Einstein is provisioned there.

2. **Implement the bridge** in `AICalloutPromptBridge.invoke`:
   - Serialize `AICalloutService.BriefRequest` to JSON.
   - Call `ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate(developerName, input)`
     with an input parameter (e.g. `Input:Context`) mapped in your Prompt Template.
   - Parse the model JSON/text into `AICalloutService.EvidenceBrief` (summary,
     ranked causes with `verificationStatus: Suggested`, missing info, checks).
   - The repo ships a **stub** that throws until you add this mapping in a licensed org.

3. **Create a Prompt Template** in Setup → Prompt Builder:
   - Developer name must match what you store in custom settings.
   - Include instructions: read-only context, never confirm root cause, cite Work
     Order evidence only, output structured JSON your bridge can parse.

4. **Configure CLARION** — Setup → Custom Settings → **PIC Copilot Settings → Manage** (org level):
   - **AI Enabled** = checked
   - **Prompt Template Developer Name** = your template’s API name
   - Leave the template field **blank** to keep using the grounded composer.

5. **Smoke test**
   ```bash
   sf org assign permset -o <your-org> -n Plant_Intelligence_Copilot_User
   sf apex run -o <your-org> -f scripts/apex/loadDemoData.apex
   sf org open -o <your-org>
   ```
   Open **Demo Pump A-12** → **Investigate This Failure**. Expect **AI-assisted**
   mode; brief wording should differ from the deterministic composer. If the bridge
   fails, the LWC shows **Evidence only — AI analysis unavailable** (not silent fallback).

6. **Optional Agentforce agent** — Register the three `@InvocableMethod` tools in an
   agent action plan for the same evidence contracts (`TOOLS.md`). The LWC path
   does not require an agent; it calls `AssetInvestigationService` directly.

---

## Troubleshooting quick reference

| Symptom | Likely cause |
|---|---|
| Deploy fails on WorkOrder fields | Field Service not enabled in the org |
| Apex test passes locally but fails in `deploy validate` | Test depends on org data/state instead of its own `@testSetup` |
| Jest test can't find `@salesforce/apex` import | Missing/incorrect mock in `__tests__` — never calls real Apex |
| `dfa` scan times out or OOMs | Narrow `--target` to the specific class under review instead of the whole `classes` folder |
| Access-denied test doesn't actually deny access | Tool query missing `WITH USER_MODE`, or test running as an admin user by default |