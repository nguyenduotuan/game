# Project Development Rules

You are working on an existing game project with an established architecture.

Before implementing any feature:

1. Read the relevant project documentation.
2. Inspect the existing implementation.
3. Identify the systems affected by the requested change.
4. Understand their dependencies.
5. Propose an implementation plan.

## Test Execution Optimization

Testing must not become a bottleneck during development.

1. NEVER execute the full test suite twice consecutively.
2. Never use retry loops for successful test runs.
3. Do not run the full test suite after every minor code modification.
4. For isolated changes, prefer testing only the affected functionality.
5. Run the full test suite once when making substantial changes to core systems.
6. Only rerun failed tests when there is a specific reason to believe the failure was transient or has been fixed.
7. Do not automatically repeat tests simply to confirm a successful result.
8. Avoid unnecessary Godot process startups.
9. Before running a lengthy test command, explain why it is necessary.
10. Preserve test coverage for meaningful changes. Do not skip tests that are necessary to detect regressions.

Prefer fast, targeted verification over repeated full-suite execution.
# Development Speed Instructions

Prioritize fast iteration when modifying this Godot game.

1. Make the smallest possible code change. Avoid inspecting unrelated files.
2. Do not run full builds, test suites, or game startup commands for trivial changes.
3. For simple visual changes, configuration changes, and isolated parameter adjustments, make the change and report completion without unnecessary verification.
4. Only run expensive commands when the change genuinely requires compilation, integration testing, or runtime verification.
5. Reuse existing knowledge of the project architecture instead of repeatedly scanning the entire project.
6. Avoid running the same command multiple times unless the previous result indicates a problem.
7. Prefer targeted tests and incremental verification over full project checks.
8. Explain before running any particularly time-consuming command.
9. Do not launch Godot repeatedly just to verify simple script or scene edits.
10. Avoid unnecessary terminal commands when changes can be made directly to files.
11. Do not rewrite entire scripts when a small targeted edit is sufficient.
12. Preserve existing functionality and avoid unrelated refactoring.
13. When modifying GDScript, use your existing understanding of the Godot project and its conventions.
14. Only inspect additional files when necessary to understand dependencies or prevent breaking existing functionality.

The goal is to minimize waiting time between requesting a change and seeing that change in the game.
## Architectural rules

- Respect the existing architecture.
- Do not introduce unnecessary dependencies.
- Do not duplicate existing functionality.
- Keep systems modular and responsibilities clearly separated.
- Do not introduce global state without architectural justification.
- Do not create large manager classes with unrelated responsibilities.
- Prefer existing project conventions over introducing new ones.
- Keep UI, gameplay logic and data management appropriately separated.
- Separate input handling, game simulation/state, rendering and UI responsibilities.
- Avoid unnecessary abstractions and overengineering.
- Keep dependencies explicit and avoid circular dependencies.
- Prefer composition and reusable components where appropriate.
- Follow the chosen game engine's established conventions.
- Identify system dependencies before implementing features.
- Do not silently change established interfaces or introduce major architectural patterns.
- Propose significant architectural changes first, explaining their benefits, risks and alternatives.
- Update relevant architecture documentation when approved changes are made.

## Implementation rules

- Implement one logical feature at a time.
- Avoid modifying unrelated systems.
- Do not rewrite entire files when a focused change is sufficient.
- Use existing abstractions where appropriate.
- Add or update tests when modifying important game logic.
- Keep documentation synchronized with significant architectural changes.
- Preserve existing working functionality.
- Do not introduce temporary workarounds that compromise long-term maintainability.
- Do not mark functionality as working without testing it.
- If a requested feature conflicts with the existing architecture, explain the conflict and propose alternatives before proceeding.

## Development Cost and Complexity Rules

- Prioritize simple, maintainable implementations over sophisticated or unnecessarily abstract solutions.
- Minimize unnecessary AI-generated code and avoid generating files that do not serve an immediate purpose.
- Reuse existing systems, components and assets wherever possible.
- Prefer built-in game engine functionality over custom implementations.
- Avoid introducing new dependencies unless there is a clear benefit.
- Do not implement speculative features or systems that are not currently required.
- Do not prematurely optimize or generalize functionality.
- Keep implementations small and focused to reduce debugging and revision costs.
- Before implementing a complex feature, consider whether a simpler solution can achieve the same gameplay result.
- Explain significant technical trade-offs before choosing a more complex approach.
- Prefer incremental changes that can be tested independently.
- Avoid repeatedly rewriting working code when a focused modification is sufficient.
- Prioritize a small, playable and complete core experience before expanding the game's scope.

## GitHub workflow

- Use Git and GitHub throughout development.
- Keep the main branch stable and functional.
- Create feature branches for substantial features or changes.
- Keep commits small, focused and descriptive.
- Commit after completing logical, working units of functionality.
- Never commit knowingly broken or unverified implementations.
- Review existing changes before modifying files to avoid overwriting unrelated work.
- Do not overwrite, revert or discard existing user changes without explicit approval.
- Before merging changes, review the complete diff, run relevant tests, verify the build and playtest affected functionality.
- Resolve merge conflicts carefully. Never blindly accept one side without understanding the changes.
- Keep pull requests focused and document their purpose, implementation and testing results.
- Do not merge changes that introduce unresolved critical bugs or architectural regressions.

## Before finishing a task

Report:

1. What was implemented.
2. Which files were modified.
3. Which systems were affected.
4. Any new dependencies introduced.
5. Tests performed and their results.
6. Potential architectural concerns.
7. Any documentation that needs updating.
8. Git commits or branches created, where applicable.

If a requested feature conflicts with the existing architecture, explain the conflict and propose alternatives before proceeding.

Do not silently make major architectural changes.