# U3m Alarm (`galarm_enhanced`) — Project Rules

## Single Project Memory (`PROJECT_CONTEXT.md`)
- At the start of every new conversation: read `PROJECT_CONTEXT.md` in the project root first. Do NOT scan the whole project.
- Open only the files needed for the requested change, using `PROJECT_CONTEXT.md` to locate them.
- After every completed change: update `PROJECT_CONTEXT.md` (add a 1–2 line Changelog entry and update affected sections) without being asked.
- If `PROJECT_CONTEXT.md` does not match the actual code, fix it and notify the user.
- Keep `PROJECT_CONTEXT.md` concise (<= 150 lines); summarize only, do not duplicate old explanations or code.

## Hardware & Build Safety
- **NO LOCAL BUILDS:** Never run `flutter build`, `flutter test`, `gradlew`, or compilers locally. Verify syntax with lightweight scripts and push to `main` to build APK via GitHub Actions.
