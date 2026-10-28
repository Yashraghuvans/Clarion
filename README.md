# CLARION

**Plant Intelligence Copilot** — evidence-grounded failure investigation on Salesforce Assets and Field Service Work Orders.

![CLARION logo](assets/clarion-logo.jpg)

[![Salesforce](https://img.shields.io/badge/Salesforce-Field%20Service-00A1E0?logo=salesforce&logoColor=white)](https://www.salesforce.com/)
[![2GP](https://img.shields.io/badge/Package-2GP%20Managed-0176D3)](INSTALL.md)
[![LWC](https://img.shields.io/badge/UI-Lightning%20Web%20Components-0176D3)](force-app/main/default/lwc/investigateFailure/)

CLARION helps maintenance and field teams investigate **recurring equipment failures** using data already in the org: completed Work Orders, failure codes, technician notes, and product family context. Output is an **evidence-linked brief** with **Suggested** causes—not an ungrounded chatbot answer.

---

## Demo

**Launch walkthrough** — Investigate This Failure, modal, history, optional AI.

<p align="center">
  <video controls playsinline width="960" poster="assets/clarion-logo.jpg">
    <source src="https://raw.githubusercontent.com/Yashraghuvans/Clarion/main/assets/clarion-launch.mp4" type="video/mp4">
    <source src="assets/clarion-launch.mp4" type="video/mp4">
    <a href="https://github.com/Yashraghuvans/Clarion/blob/main/assets/clarion-launch.mp4">Play clarion-launch.mp4 on GitHub</a>
  </video>
</p>

<p align="center">
  <a href="https://github.com/Yashraghuvans/Clarion/blob/main/assets/clarion-launch.mp4"><strong>▶ Open in GitHub viewer</strong></a> (use if the embed does not start)
</p>

---

## Why CLARION

| Problem | CLARION |
|--------|---------|
| Same failure code keeps coming back | Surfaces **repeat patterns** on the asset and across the product family |
| Context buried in old Work Orders | One action: **Investigate This Failure** on the Asset |
| Generic AI guesses | **Grounded** briefs tied to Work Order evidence; AI is optional and read-only |
| Black-box diagnoses | Causes labeled **Suggested** until an engineer verifies |

---

## Features

- **Three read-only tools** (Apex `@InvocableMethod`): failure history, similar failures, approved procedures (`TOOLS.md`)
- **Investigation modal** (LWC): KPIs, tables with Work Order links, charts, save/load last investigation on Asset
- **AI toggle** (hierarchy custom setting): grounded composer by default; optional **Einstein Prompt Builder** via same-org REST (`einstein-metadata/`)
- **Security-first**: `WITH USER_MODE`, `Security.stripInaccessible`; AI never writes CRM data
- **Works without AI**: raw history and structured evidence when AI is off or unavailable

---

## Quick start (source)

**Prerequisites:** [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) (`sf`), Node.js 18+, org with **Field Service** and Work Orders.

```bash
git clone https://github.com/Yashraghuvans/Clarion.git
cd Clarion
npm install

sf org login web --set-default-dev-hub --alias devhub
sf org create scratch -f config/project-scratch-def.json -a pic-dev -y 7
sf project deploy start -o pic-dev
sf org assign permset -o pic-dev -n Plant_Intelligence_Copilot_User
sf apex run -o pic-dev -f scripts/apex/loadDemoData.apex
sf org open -o pic-dev
```

Open **Demo Pump A-12** → **Investigate This Failure**.

---

## Install the managed package

For subscribers and production-style testing (no source deploy):

| | |
|--|--|
| Version | **Clarion@0.1.0-2** |
| Install | [Package install URL](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tdM000000eQrpQAE) |
| Guide | **[INSTALL.md](INSTALL.md)** |

Optional Einstein template (post-install): **[einstein-metadata/README.md](einstein-metadata/README.md)**

---

## How it works

```mermaid
flowchart LR
  User[User on Asset] --> LWC[investigateFailure]
  LWC --> Svc[AssetInvestigationService]
  Svc --> T1[Failure history]
  Svc --> T2[Similar failures]
  Svc --> T3[Approved procedure]
  Svc --> Gate{AI enabled?}
  Gate -->|No| Raw[Raw history]
  Gate -->|Yes| AI[AICalloutService]
  AI --> Brief[Evidence brief]
  Brief --> LWC
  Raw --> LWC
```

Details: **[ARCHITECTURE.md](ARCHITECTURE.md)**

---

## Repository map

| Path | Description |
|------|-------------|
| `force-app/` | Salesforce metadata: Apex, LWC, permset, flexipages, static resources |
| `scripts/apex/` | Demo data and AI configuration scripts |
| `einstein-metadata/` | GenAi prompt template (not in 2GP package zip) |
| `config/` | Scratch org definition (Field Service) |
| `assets/` | Logo, icon, launch video |

---

## Tests

```bash
# Apex
sf apex run test -o pic-dev --test-level RunLocalTests --code-coverage --result-format human --wait 10

# LWC (Jest)
npm run test:unit

# Deploy validation
sf project deploy validate -o pic-dev --test-level RunLocalTests
```

Full workflow: **[TESTING.md](TESTING.md)**

---

## Documentation

| Doc | Audience |
|-----|----------|
| [INSTALL.md](INSTALL.md) | Install package, permset, demo data, security reviewer steps |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Components and data flow |
| [TOOLS.md](TOOLS.md) | Tool input/output contracts |
| [TESTING.md](TESTING.md) | CI-style test commands |
| [AGENTS.md](AGENTS.md) | Scope and rules for AI coding agents |
| [docs/APPEXCHANGE.md](docs/APPEXCHANGE.md) | Listing vs security review (ISV) |

---

## Contributing

Contributions welcome via issues and pull requests.

1. Read **AGENTS.md** (scope limits and non-negotiables).
2. Keep changes within standard objects `Asset`, `WorkOrder`, `WorkOrderLineItem`.
3. Run Apex tests and `npm run test:unit` before opening a PR.
4. Do not commit secrets or org auth files (see `.gitignore`).

---

## Scope

Standard Salesforce objects only; one investigation workflow; three tools; read-only AI layer. Out-of-scope items (telemetry, carbon, extra tools) are listed in **AGENTS.md** §1.

---

## Disclaimer

CLARION summarizes historical Work Order data and reference procedures for investigation support. It does **not** replace qualified engineering judgment, OEM guidance, or your site safety and LOTO programs. All ranked causes are **Suggested** until verified in your process.

---

## Author

Built as an open-source Salesforce ISV project by [Yash Raghuvanshi](https://github.com/Yashraghuvans).
