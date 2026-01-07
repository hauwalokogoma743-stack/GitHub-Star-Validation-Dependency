# GitHub-Star-Validation-Dependency

GitHub-Star-Validation-Dependency is a Stacks / Clarity smart contract project that turns your GitHub stars into on-chain signal.

The system is built around one slightly uncomfortable idea:

> "My self-worth is suspiciously correlated with the number of GitHub stars I get per hour."

This project separates *signal* from *noise* in that stream of stars:

- **`bot-star-detector`** – models which GitHub stars are likely from bots or your own alternate accounts.
- **`comparative-suffering-calculator`** – compares star counts between projects and computes an "impostor index" that captures how far behind you are from similar repos.

The contracts are intentionally simple and self-contained – there are **no cross-contract calls** and **no traits**. All logic is expressed with basic Clarity data types and functions so that the project remains easy to reason about and extend.

## High-level design

At a high level the system does three things:

1. **Record stargazer activity** in a structured way.
2. **Classify stargazers** as likely-real or likely-bot based on heuristics you control.
3. **Compare project star counts** and derive an on-chain "impostor index" for each project.

Because Clarity is a deterministic, blockchain-native language, the contracts **do not talk to GitHub directly**. Instead, an off-chain indexer or script is expected to submit summarized information (e.g. current star counts, heuristics about stargazer age and activity) as transactions to these contracts.

## Contracts

### 1. `bot-star-detector`

The `bot-star-detector` contract focuses on a single question: *"Is this stargazer probably a bot or one of my own alts?"*

Core ideas:

- Each on-chain principal can register information about a GitHub stargazer.
- For each stargazer you can store:
  - A stable identifier (e.g. GitHub username as `buff`)
  - The block height when they first starred your repo
  - A simple score representing how suspicious they look
  - A boolean flag `is-bot` you can toggle as your heuristics improve
- Read-only views let you fetch individual stargazer records and summarize how many are currently flagged as bots.

The contract is deliberately conservative:

- It does **not** attempt complex machine learning or external API calls.
- All heuristics are modeled as integers and booleans that you can update over time.

### 2. `comparative-suffering-calculator`

The `comparative-suffering-calculator` contract models the feeling of being behind every other project on GitHub.

Core ideas:

- You can register multiple projects on-chain, each with:
  - A project identifier (e.g. `"my-cool-lib"` as `buff`)
  - The current star count
  - An optional "expected" star count you think the project *deserves*
- The contract exposes read-only views that:
  - Return raw star and expected counts for any project
  - Compute an **impostor index** for a project as a simple score derived from:
    - How far below the expected star count it is
    - How far behind the most-starred peer project it is

Again, everything is kept intentionally simple:

- Storage is just per-project records keyed by project identifier.
- Computations are straightforward integer arithmetic on star counts.

## Workflow

A typical usage flow looks like this:

1. **Off-chain data collection**
   - A script or service listens to GitHub events for your repositories.
   - It periodically summarizes new stargazer information and project star counts.

2. **On-chain updates**
   - The script calls the `bot-star-detector` public functions to:
     - Register new stargazers.
     - Update suspicion scores and bot flags as more activity is observed.
   - It calls the `comparative-suffering-calculator` public functions to:
     - Register projects.
     - Update current star counts and expected counts.

3. **On-chain queries**
   - Anyone can call read-only functions to:
     - Inspect whether a stargazer is flagged as a bot.
     - Review overall counts of suspected bots.
     - Ask for the "impostor index" of a project for dashboards or alerts.

## Development

This project is managed with **Clarinet**.

Key files:

- `Clarinet.toml` – Clarinet project configuration.
- `contracts/` – directory where the Clarity contracts live.
- `tests/` – TypeScript tests powered by Vitest and the Clarinet SDK.
- `package.json` – Node.js test tooling configuration for this Clarinet project.

### Running checks

From the project root directory:

```sh
clarinet check
```

This will parse and analyze all contracts in `contracts/` and report any syntax or basic analysis errors.

### Running tests

From the project root directory:

```sh
npm test
```

This runs the Vitest-based test suite configured in `package.json`.

## Extensibility

Some simple extensions you might consider in future iterations:

- Tracking separate star streams for multiple GitHub repositories in `bot-star-detector`.
- Adding time-windowed summaries (e.g. stars per hour/day/week) to refine the impostor index.
- Recording which wallet/principal submitted each update for auditability.

For now, the goal of this repository is to provide a **clean, minimal, and well-structured** foundation for experimenting with the emotional side of open-source metrics on-chain.