# CLARION — Installation & test guide

Use this document for **AppExchange subscribers**, **security reviewers**, and **fresh package-install validation**. It assumes a **managed package install only** (no source deploy from this repo).

**Released package (promoted):**

| Field | Value |
|--------|--------|
| Package name | Clarion (Plant Intelligence Copilot) |
| Namespace | `clarion` |
| Version | **0.1.0.2** (`Clarion@0.1.0-2`) |
| Subscriber Package Version Id | **`04tdM000000eQrpQAE`** |
| Install URL | https://login.salesforce.com/packaging/installPackage.apexp?p0=04tdM000000eQrpQAE |

---

## Prerequisites

- Salesforce org with **Lightning Experience**
- **Field Service** enabled (required for `WorkOrder` / `WorkOrderLineItem`)
- For **optional Einstein / Prompt Builder AI**: org with Einstein Generative AI and Prompt Builder (e.g. Agentforce Developer Edition). Not required for the default **grounded composer** path.

---

## 1. Install the managed package

### UI

1. Open the [install URL](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tdM000000eQrpQAE) while logged in as a **System Administrator**.
2. Choose **Install for Admins Only** (recommended for review) or **All Users**.
3. Complete the installer; wait for success email or confirmation page.

### CLI (scratch org or sandbox)

```bash
# Authenticate Dev Hub once
sf org login web --alias clarion-devhub --set-default-dev-hub

# Create a clean scratch org (matches package validation shape)
sf org create scratch -f config/project-scratch-def.json -a pic-pkg-test -y 1 -v clarion-devhub

# Install released package (no source deploy)
sf package install --package 04tdM000000eQrpQAE -o pic-pkg-test --wait 20 --publish-wait 10 --no-prompt
```

---

## 2. Assign permissions

Grant the packaged permission set to every user who will investigate failures:

```bash
sf org assign permset -o pic-pkg-test -n clarion__Plant_Intelligence_Copilot_User
```

In a **namespaced managed package**, the permission set API name is prefixed (`clarion__…`). If the CLI name fails, assign in **Setup → Permission Sets → Plant Intelligence Copilot User → Manage Assignments**.

The permission set grants:

- Apex classes: investigation service and three tools, AI callout layer, settings helper
- Read/edit on **Asset** snapshot fields (`PIC_Last_Investigation_*`) and **Work Order** PIC fields
- Object access: Account, Asset, Product2, WorkOrder (no custom objects)

---

## 3. Verify UI placement

After install:

1. Open **App Launcher → CLARION** (or the packaged app label **PIC Clarion** / Plant Intelligence Copilot app).
2. Open an **Asset** record — the **Investigate Failure** component should appear on the packaged Asset record page (flexipage `Asset_Record_Page_PIC`).
3. Optional: **PIC Asset Intelligence Dashboard** tab if assigned to the app.

If the component is missing, edit the Asset Lightning page and add **`clarion:investigateFailure`** from the custom components list.

---

## 4. Seed test data (required to see a meaningful investigation)

The package does **not** include demo Work Orders. Use **one** of the following.

### Option A — Script from this repo (recommended for reviewers)

Clone the repo and run (after package install only):

```bash
sf apex run -o pic-pkg-test -f scripts/apex/loadDemoData.apex
```

Script is idempotent: safe to re-run.

### Option B — Manual minimum data

1. Create an **Account** (e.g. “Test Plant”).
2. Create a **Product** with **Family** = `Centrifugal Pump`.
3. Create an **Asset** linked to the account and product, status **Installed**.
4. Create **two or more completed Work Orders** on that asset with:
   - **Status** = Completed
   - **PIC Failure Code**, **PIC Technician Notes**, **PIC Resolution Summary** populated
   - If Field Service requires it, set **Service Territory** on each Work Order.

---

## 5. Run the core workflow (no AI)

1. **Setup → Custom Settings → PIC Copilot Settings → Manage**
   - Ensure **AI Enabled** is checked (default) or unchecked to test fallback — both paths must work.
   - Leave **Prompt Template Developer Name** blank for **grounded composer** (no Einstein deploy).
2. Open the demo **Asset**.
3. Click **Investigate This Failure**.
4. Confirm:
   - Failure history table shows Work Orders (links open records).
   - Mode is **AI-assisted** (grounded) or **Raw history** if AI is off or data is insufficient.
   - **Suggested** causes only — never labeled as confirmed root cause.
5. Optional: save investigation — refresh asset; **View last investigation** should load the stored snapshot.

---

## 6. Optional — Einstein / Prompt Builder AI

The **2GP package intentionally excludes** `GenAiPromptTemplate` metadata (validation orgs often cannot deploy it). Deploy Einstein assets **after** package install:

```bash
sf project deploy start -o <target-org> -d einstein-metadata
sf apex run -o <target-org> -f scripts/apex/configurePicCopilotAi.apex
```

See `einstein-metadata/README.md`. Template developer name: **`PIC_Investigation_Brief`**.

With template configured and AI enabled, investigations use the same-org **Einstein prompt generations REST API** (no subscriber-side external API keys in CLARION code).

---

## 7. Security & data handling (reviewer summary)

| Topic | Behavior |
|--------|-----------|
| **Writes** | AI layer is **read-only**. Only explicit user actions persist investigation JSON on **Asset** (`PIC_Last_Investigation_*`). |
| **Sharing / FLS** | Tool and service queries use **`WITH USER_MODE`**; updates use **`Security.stripInaccessible`**. |
| **External calls** | Default path: **no HTTP**. Optional AI: **same-org** Salesforce Einstein REST using the running user’s session. |
| **Untrusted input** | Technician notes and static SOP JSON are treated as **data**, not instructions (see `AGENTS.md`). |
| **Fallback** | AI off, sparse data, or AI failure → evidence-only UI with clear mode labeling. |

Architecture detail: `ARCHITECTURE.md`. Tool contracts: `TOOLS.md`.

---

## 8. Troubleshooting

| Symptom | Likely cause |
|---------|----------------|
| Empty failure history | User lacks permset, no completed WOs on asset, or FLS/sharing hides Work Orders |
| “AI unavailable” with history visible | Prompt template name set but Einstein metadata not deployed, or org lacks Einstein |
| Component error on load | Permission set not assigned or Apex class access missing |
| Work Order insert fails in test org | Enable Field Service; add **Service Territory** if required |

---

## 9. Fresh install validation checklist (ISV self-test)

Use before each **security review** submission or **listing** update:

- [ ] New scratch org created from `config/project-scratch-def.json`
- [ ] Package **`04tdM000000eQrpQAE`** installed with **no** `sf project deploy` of `force-app`
- [ ] Permission set assigned
- [ ] Demo data loaded (`loadDemoData.apex` or manual)
- [ ] Investigate flow works with AI toggle **on** (grounded) and **off** (raw)
- [ ] Optional: Einstein folder deployed; LLM-style brief appears when configured

Record org username, install date, and package version in your review notes.

### Last fresh install verification (repo maintainer)

| Item | Result |
|------|--------|
| Date | 2026-10-27 |
| Org alias | `pic-pkg-test` (scratch, Field Service) |
| Package install only | Yes — no `force-app` deploy |
| Package Id | `04tdM000000eQrpQAE` |
| Permset | `clarion__Plant_Intelligence_Copilot_User` |
| Demo data | `loadDemoData.apex` from repo → 2 assets, 9 work orders |
| UI smoke test | Open **Demo Pump A-12** → **Investigate This Failure** (manual) |
