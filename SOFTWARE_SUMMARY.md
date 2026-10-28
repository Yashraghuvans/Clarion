# CLARION — Plant Intelligence Copilot

**Software summary:** what it does, main features, and how it works.

---

## What it is

**CLARION** (Plant Intelligence Copilot) is a **Salesforce-native** utility for field and plant maintenance teams. It helps technicians investigate **recurring equipment failures** using data already in Salesforce—**Assets** and **Work Orders**—instead of opening a generic AI chat.

The product ships as a managed package (**Clarion@0.1.0-2**) for AppExchange-style install, or from source via the SFDX project in this repository.

---

## What problem it solves

When the same asset fails repeatedly, technicians often dig through scattered work order notes, compare failures by memory, and get vague AI answers with no traceable evidence. CLARION:

- Pulls **structured evidence** from completed work on the asset and similar assets.
- Surfaces **repeat patterns** (same failure code across a product family).
- Grounds **recommended checks** in an **approved procedure catalog** when one exists.
- Optionally uses AI to **summarize** that evidence into an investigation brief—never to invent facts or change records autonomously.

---

## Core workflow

1. Open an **Asset** (or a **Work Order** linked to an asset) in Lightning.
2. Click **Investigate This Failure** on the record page.
3. Review an **evidence-linked brief**: suggested causes (clearly not confirmed), repeat-failure context, gaps in data, and recommended checks tied to history or approved SOPs.
4. With AI off or insufficient data, the same action still returns a **raw history view** so the tool remains useful without Einstein.

Optional: users can **save** the latest investigation snapshot on the Asset (`PIC_Last_Investigation_*` fields). The **AI layer never writes** to Salesforce; persistence is explicit user action only.

---

## Features

| Feature | Description |
|--------|-------------|
| **Evidence-first investigation** | Brief is built from Work Order history (failure codes, technician notes, resolution summaries), not free-form chat. |
| **Three retrieval tools** | Failure history on the asset, similar failures in the same asset family, and approved procedures from a trusted static catalog. |
| **AI-assisted mode (optional)** | Admin toggle turns on narrative summarization when data quality is sufficient. |
| **Reliable fallback** | AI disabled, sparse data, or AI failure → raw evidence with clear UI labeling (no silent “fake AI” mode). |
| **Security by design** | Queries use `WITH USER_MODE`; sensitive fields are stripped with `Security.stripInaccessible` before context is built. |
| **Prompt Builder path** | Optional Einstein Prompt Builder template name in settings; default path uses an in-org **grounded composer** for demos and tests. |
| **Asset Intelligence dashboard** | Tab and LWC directory to browse assets and open record hubs. |
| **Field Service alignment** | Uses standard **Asset**, **WorkOrder**, and **WorkOrderLineItem** (Field Service enabled org). |
| **Permission set** | `Plant_Intelligence_Copilot_User` grants access to PIC fields, LWCs, and Apex. |

---

## How it works (architecture)

CLARION separates **deterministic data retrieval** (Apex) from **AI narrative** (optional). The AI explains and summarizes; it does not decide access, calculate compliance, or mutate records.

```mermaid
flowchart TB
  subgraph ui [Experience layer]
    LWC[investigateFailure LWC]
    Dash[picAssetDirectory / Asset Intelligence tab]
  end

  subgraph orchestration [Orchestration]
    Svc[AssetInvestigationService]
  end

  subgraph tools [Read-only tools WITH USER_MODE]
    T1[FailureHistoryTool]
    T2[SimilarFailureTool]
    T3[ApprovedProcedureTool]
  end

  subgraph data [Salesforce & static content]
    WO[Asset / WorkOrder / WOLI]
    SOP[PIC_ApprovedProcedures static resource]
  end

  subgraph ai [Optional AI]
    Gate{AI enabled and data SUFFICIENT?}
    AI[AICalloutService]
    PB[Prompt Builder or grounded composer]
  end

  LWC --> Svc
  Dash --> WO
  Svc --> T1 & T2 & T3
  T1 & T2 --> WO
  T3 --> SOP
  Svc --> Gate
  Gate -->|Yes| AI --> PB
  Gate -->|No| Raw[RAW_HISTORY mode]
  AI -->|Success| Brief[AI_ASSISTED brief]
  AI -->|Fail| Unavail[RAW_HISTORY_AI_UNAVAILABLE + evidence]
  Brief & Raw & Unavail --> LWC
```

### Step-by-step data flow

1. **Trigger** — The LWC calls `AssetInvestigationService.investigate(assetId)`.
2. **Gather evidence** — Three tools run in parallel conceptually (orchestrated by the service):
   - **Failure history** — Completed work orders on the asset; output includes `dataQuality` (`SUFFICIENT` | `SPARSE` | `INSUFFICIENT`).
   - **Similar failures** — Same failure code on other assets in the same product **family**.
   - **Approved procedure** — JSON catalog filtered by approval status, effective dates, and applicable families.
3. **AI gate** — Hierarchy custom setting **PIC Copilot Settings**:
   - **AI Enabled** off, or history **INSUFFICIENT** → **RAW_HISTORY** only.
   - **AI Enabled** on and enough data → `AICalloutService.generateBrief`.
   - Unusable AI output or errors → **RAW_HISTORY_AI_UNAVAILABLE** with evidence and an explicit banner.
4. **Display** — The LWC shows evidence sections always; **suggested causes are never labeled confirmed** until an authorized engineer verifies them.

### AI invocation modes

| Configuration | Behavior |
|---------------|----------|
| `Prompt_Template_Developer_Name__c` blank | **Grounded composer** — deterministic brief from tool JSON (default for portfolio/demo). |
| Template name set | **Einstein Prompt Builder** via in-org API (`AICalloutPromptBridge`). |

---

## The three AI tools (contracts)

These are `@InvocableMethod` Apex tools with typed inputs/outputs (see `TOOLS.md` for full schemas):

1. **`getAssetFailureHistory`** — Primary evidence from the asset’s closed work orders.
2. **`findSimilarFailures`** — Pattern detection using failure code + asset family.
3. **`getApprovedProcedure`** — Trusted SOP reference; if none matches, the brief states the gap instead of inventing steps.

All tools are **read-only** and enforce sharing and FLS before returning data.

---

## Configuration & administration

- **Setup → Custom Settings → PIC Copilot Settings**
  - **AI Enabled** — Master switch for AI summarization.
  - **Prompt Template Developer Name** — Optional Prompt Builder template.
- **Demo data** — `scripts/apex/loadDemoData.apex` seeds a sample asset and history.
- **Install without source** — See `INSTALL.md`.

---

## Explicit non-goals (this version)

To keep scope and trust boundaries clear, CLARION does **not** include:

- Live IoT, telemetry, or Data Cloud integration
- Energy / carbon calculations
- Feedback-loop objects for accept/reject learning
- Parts inventory, LOTO, or extra tools beyond the three above
- New custom objects for core workflow
- Standalone hosted MCP servers or autonomous record writes by the AI

---

## Related documentation

| Document | Purpose |
|----------|---------|
| `README.md` | Setup, tests, demo walkthrough |
| `ARCHITECTURE.md` | Layer diagram and component responsibilities |
| `TOOLS.md` | Tool input/output JSON contracts |
| `AGENTS.md` | Engineering rules and scope limits |
| `Plant_Intelligence_Copilot_Documentation.docx` | Full portfolio narrative |
