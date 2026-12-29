---
name: diagnosing-bugs
description: Diagnose unexplained failures, intermittent bugs, or performance regressions. Skip routine fixes with an established cause.
---

# Diagnose the reported symptom

- Start with the cheapest check that distinguishes the reported failure from success. Reuse an existing failing test or trace. For a race, force the interleaving and count the observable effects. For latency, compare like traffic and measure where the slow requests spend time.
- Test the leading explanation against a plausible alternative. Change one variable at a time. If you cannot reproduce locally, say what remains unknown and name the smallest safe measurement that would distinguish the causes. Do not request raw headers, credentials, or customer data.
- If a fix was requested, reproduce the failure through the real caller first when practical. Add a regression test that fails for that reason, then rerun it and the original check. Remove temporary probes. Diagnosis alone does not authorize production changes or restarts.

Report the cause or best-supported hypothesis, the evidence, and the next action. Include a repeatable command when available. Redact sensitive inputs and output; distinguish checks run from checks proposed.
