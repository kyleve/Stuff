# Readability and style

Read a representative call site before opening the implementation. Predict what it changes, what can fail and who handles the result. Compare that prediction with the code and a neighboring API.

Identify the first [name or default](../../../../.agents/references/api-design.md#what-must-the-caller-distinguish) or missing [explanation](../../../../AGENTS.md#writing) that would lead a maintainer to make the wrong change. For example, does a method named like a lookup also register an observer the caller must release?

Show how the call site would read after a change. Cite the applicable convention or explain the concrete misunderstanding. Separate personal style preferences from findings.
