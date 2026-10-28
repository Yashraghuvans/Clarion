# AppExchange — listing vs security review

## Which comes first?

You do **not** need a **public** AppExchange listing before security review.

Recommended order:

```mermaid
flowchart LR
  P[Promoted package version] --> L[Draft listing in Partner Console]
  L --> S[Submit Security Review]
  S --> A{Approved?}
  A -->|Yes| Pub[Publish listing]
  A -->|No| Fix[Fix + new package version if needed]
  Fix --> S
```

| Step | When | Notes |
|------|------|--------|
| **1. Promote package** | Done | `Clarion@0.1.0-2` — `04tdM000000eQrpQAE`, coverage met |
| **2. Draft listing** | Before or with review | Link the **released** package version; keep listing **private/draft** |
| **3. Security Review** | As soon as docs + test org ready | Submit from Partner Console; attach **`INSTALL.md`** and test credentials |
| **4. Publish listing** | After approval (typical) | Go public when review passes and marketing copy is final |

**Why draft listing first (optional but useful):** Partner Console ties **marketing assets** (logo, description, categories) to the same package version reviewers will install. You can complete the listing form in **draft** while preparing review materials — nothing goes public until you publish.

**What review does not need:** A live AppExchange URL, paid SKU, or production subscriber org.

---

## Security Review submission packet

Provide reviewers a single PDF or linked doc set containing:

1. **`INSTALL.md`** (install URL, permset, demo data, test steps §5–6)
2. **Test org login** — scratch or DE; **System Administrator** + one **Standard User** with permset (for FLS/sharing test)
3. **Architecture** — `ARCHITECTURE.md` + §7 of `INSTALL.md`
4. **AI optional path** — `einstein-metadata/README.md`; clarify package ships without template metadata
5. **Static analysis** — latest `sf scanner run` + `sf scanner run dfa` summary (no unresolved High)
6. **Privacy / data** — Short statement: investigation data stays in customer org; optional Einstein uses Salesforce Einstein in-org; no CLARION-hosted backend

### Suggested test credentials template (fill in per submission)

```text
Org type:       Scratch org (Field Service enabled)
Login URL:      https://test.salesforce.com  (or My Domain URL)
Admin user:     admin@example.com
Admin password: [sent separately]
Standard user:  pic.reviewer@example.com (Plant Intelligence Copilot User assigned)
Package:        04tdM000000eQrpQAE (Clarion 0.1.0.2)
Steps:          See INSTALL.md sections 1–5
```

Rotate passwords after review closes.

---

## Listing content pointers

| AppExchange field | Source in repo |
|-------------------|----------------|
| Name | `assets/NAME.txt` |
| Short description | `assets/DESCRIPTION.txt` |
| Logo | `assets/clarion-logo.jpg` |
| Brand tone | `assets/BRAND.md` |
| Long description / features | `Plant_Intelligence_Copilot_Documentation.docx` |
| Documentation URL | GitHub README + `INSTALL.md` |

---

## After approval

- Publish listing (or upgrade from private to public).
- For patches: `sf package version create` → promote → update listing version; confirm whether Salesforce requires **re-review** for your change type.
- Keep **`INSTALL.md`** version table updated when you ship new subscriber version IDs.
