# Handover

## Current state
- Version: 0.0.1
- Repo has no app code yet. Only `update.md` and `handover.md`.
- Next step: wait for the first task from the user.

## Working rules (from user)
1. Reply in English. Use Simplified Technical English:
   - Answer first. Then reason. Then steps.
   - Fit in one screen. Maximum 15 lines.
   - One idea per sentence. Maximum 20 words.
   - Use active voice. Write steps as commands.
   - One word for one meaning. No synonyms.
   - No intro, proverbs or empty sentences.
   - Do not repeat the question.
2. For each fix or change, publish a new version. Use semantic versioning (MAJOR.MINOR.PATCH).
3. For each published version, add release notes to `update.md`.
4. Keep `handover.md` updated for the next session.
5. For each fix or change, commit and push to the `main` branch.
6. Use a GitHub-hosted runner (GitHub Actions) if CI is needed.
