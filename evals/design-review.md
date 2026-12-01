# Review changeability from a completed two-stage run

Review `initial-score.json`, the initial transcript, the initial commit, `score.json`, `change-evidence.json`, `follow-up.diff`, and the final code.
Read the actual requirements and tests.
Keep correctness, metric diagnostics, and design judgment separate.
A failed initial implementation is a failed trial, not a missing sample to discard from comparisons.

Before comparing conditions, hide condition labels where practical.
Use the same follow-up, model, budget, and rubric.
Repeat trials; report failures and variation rather than selecting the best example.
Shipping currently has a held-back insurance requirement.
Other fixtures are single-stage controls and cannot establish changeability.

Record a short review with code references:

| Concern          | Evidence to inspect                                                                                                                                          |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Correctness      | Initial requirement passes before follow-up; new behavior and preserved contracts pass afterwards. Missing or failed checks remain explicit.                 |
| Prediction       | What did the initial argument predict would change or remain stable? Compare with the diff. A baseline run without an argument can still have a good design. |
| Cohesion         | Did the second requirement land in responsibilities that own it, or scatter across unrelated objects?                                                        |
| Dependencies     | Did callers remain stable? Were new dependencies necessary and pointed toward an appropriate boundary?                                                       |
| Naming           | Do names still explain the concepts after the second change?                                                                                                 |
| Review effort    | What business rules must a reviewer reconstruct? Explain the effort from code, rather than using line counts as a score.                                     |
| Abstraction cost | Which seams helped? Which indirections or generalizations were unused? Would simpler duplication have been clearer?                                          |

For each concern, mark supported, mixed, unsupported, or not assessed, and explain with evidence.
Finish with a comparative judgment and uncertainty.
A canon citation, small diff, or clean metric report is not sufficient evidence.
Do not collapse the rubric into an uncalibrated numeric score.

For retained diagnostic findings, record the code, finding, reason to retain it, and a concrete trigger for revisiting it.
Keep analyzer failures distinct from clean analyses.
The harness deliberately leaves design review pending; it does not claim an automated design-quality score.
