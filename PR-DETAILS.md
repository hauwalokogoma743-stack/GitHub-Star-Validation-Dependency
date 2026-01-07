# GitHub star validation and impostor index

This pull request introduces two Clarity smart contracts that turn noisy GitHub star activity into simple on-chain metrics.

## What changed

- Added `bot-star-detector` contract to track stargazers, suspicion scores, and bot flags.
- Added `comparative-suffering-calculator` contract to track project star counts and compute an "impostor index".
- Updated `Clarinet.toml` to register both contracts and streamline analysis passes.

## Contract details

### bot-star-detector

- Stores a registry of stargazers keyed by an auto-incrementing numeric id.
- Records owner principal, GitHub-like username bytes, first-star block height, suspicion score, and a bot flag.
- Enforces that only the registering principal can update suspicion scores or bot flags.
- Maintains aggregate counters for total stargazers and total suspected bots.
- Exposes read-only views to fetch single stargazers, totals, and a convenience `is-bot?` query.

### comparative-suffering-calculator

- Stores project records keyed by a byte identifier (e.g. a repo full-name).
- Tracks current star counts and optional "expected" star counts per project.
- Keeps a running maximum of observed star counts across all projects.
- Lets anyone update star counts so that off-chain indexers can push fresh metrics.
- Restricts updates to expected star counts to the project owner.
- Computes an "impostor index" that combines the gap to expected stars and the gap to the top project.

## How to run checks

From the project root:

```sh
clarinet check
```

This validates that both contracts parse and pass Clarinet's static analysis with the configured settings.

## Notes

- The design intentionally avoids cross-contract calls and traits to keep each contract self-contained.
- All external GitHub interaction is expected to happen off-chain; these contracts only accept summarized metrics as transaction inputs.