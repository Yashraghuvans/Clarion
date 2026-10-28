# Architecture

Full narrative version: `Plant_Intelligence_Copilot_Documentation.docx`,
Section 5. This file is the fast, agent-readable reference — keep both in
sync when the architecture changes.

## Principle

Deterministic logic (Apex) and AI narrative generation are strictly
separated. The AI explains and summarizes; it never calculates, decides
access, or writes data. **Suggested root causes are never presented as
confirmed** without engineer verification.

## Layers

```
┌─────────────────────────────────────────────────────────┐
│ LWC — investigateFailure                                 │
│ Brief + evidence + explicit AI-off / AI-failed states    │
└───────────────────────────┬─────────────────────────────┘
                             │ imperative Apex call
┌───────────────────────────▼─────────────────────────────┐
│ AssetInvestigationService (Apex)                          │
│ Orchestrates tools, enforces access, calls AI layer       │
└───────┬─────────────────┬─────────────────┬──────────────┘
        │                 │                 │
┌───────▼──────┐  ┌───────▼────────┐ ┌──────▼───────────┐
│ FailureHistory│  │ SimilarFailure │ │ ApprovedProcedure │
│ Tool          │  │ Tool           │ │ Tool (trusted SOP)│
│ WITH USER_MODE│  │ WITH USER_MODE │ │ filter + family   │
└───────┬──────┘  └───────┬────────┘ └──────┬───────────┘
        │                 │                 │
        │ stripInaccessible on query rows   │
┌───────▼─────────────────▼─────────────────▼──────────────┐
│ Salesforce data: Asset, WorkOrder, WorkOrderLineItem       │
└────────────────────────────────────────────────────────────┘

                 context assembled by the service
                             │
                   ┌─────────▼─────────┐
                   │ AICalloutService   │
                   │ 1) Prompt Builder  │
                   │    (if template    │
                   │     name set)      │
                   │ 2) Grounded        │
                   │    composer        │
                   │    (default)       │
                   └─────────┬─────────┘
                             │
              success → AI_ASSISTED brief
              failure → RAW_HISTORY_AI_UNAVAILABLE + evidence
```

## AICalloutService invocation

| Setting | Behavior |
|---|---|
| `Prompt_Template_Developer_Name__c` **blank** | **Grounded composer** — deterministic brief from tool JSON (portfolio default, unit-test friendly). |
| `Prompt_Template_Developer_Name__c` **set** | **`ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate`** — native Prompt Builder path (requires Einstein in org). |

This is **not** an external HTTP integration unless you add one later; Prompt Builder stays inside Salesforce trust boundaries.

## Approved procedures (trusted source)

`PIC_ApprovedProcedures` entries must pass:

- `approvalStatus` = `Approved`
- `effectiveFrom` / `effectiveTo` window includes today
- `applicableFamilies` empty or includes the asset’s product family

Failed checks → `procedureFound = false` (brief states gap explicitly).

## Components

| Component | Responsibility | Notes |
|---|---|---|
| `investigateFailure` (LWC) | UI: trigger investigation, render brief or fallback | AI-failure banner; suggested vs confirmed labeling |
| `AssetInvestigationService` (Apex) | Orchestration + access control before AI | Modes: `AI_ASSISTED`, `RAW_HISTORY`, `RAW_HISTORY_AI_UNAVAILABLE` |
| Tool classes | Typed evidence retrieval — see `TOOLS.md` | `WITH USER_MODE` + `stripInaccessible` on Work Order rows |
| `AICalloutService` | Prompt Builder **or** grounded composer | `isBriefUsable()` gate |
| `PIC_Copilot_Settings__c` | `AI_Enabled__c`, optional prompt template name | Hierarchy custom setting |

## Data flow for one investigation

1. User clicks **Investigate This Failure** on an Asset/Work Order.
2. LWC calls `AssetInvestigationService.investigate(assetId)`.
3. Service calls the 3 tools; access control enforced on queries and stripped rows.
4. If AI enabled and data sufficient: `AICalloutService.generateBrief`.
   - Success → `AI_ASSISTED` + brief (suggested causes).
   - Failure or unusable output → `RAW_HISTORY_AI_UNAVAILABLE` + evidence + status message.
5. If AI disabled or insufficient data → `RAW_HISTORY`.
6. LWC always shows evidence lists; never implies AI ran when it did not.

## Explicitly not part of this architecture

See `AGENTS.md` Section 1 for the full list and reasoning: no custom
objects, no live telemetry/Data Cloud, no feedback-loop object, no
standalone hosted MCP server, no autonomous record writes.
