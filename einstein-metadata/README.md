# Einstein metadata (not in the 2GP package)

Salesforce **package version create** validation orgs often lack Einstein / Prompt Builder, so **`GenAiPromptTemplate`** is kept here instead of `force-app/`.

Deploy to an **Agentforce / Einstein-enabled** org after installing or developing CLARION:

```bash
sf project deploy start -o clarion-packaging -d einstein-metadata
sf apex run -o clarion-packaging -f scripts/apex/configurePicCopilotAi.apex
```

Template developer name: **`PIC_Investigation_Brief`**.
