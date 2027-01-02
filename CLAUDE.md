# CLAUDE.md

This file guides Claude Code when working in this repository.

## Project

**Stacks** is a SwiftUI flashcard app for iOS (bundle ID `com.smashcards.stacks`, iOS 15+, Swift 5). It is the client for a separate REST backend, which is defined by the OpenAPI spec and contract tests in `../stacks-api`. There are two implementations, both on DigitalOcean App Platform and sharing one production MySQL database:
- **The Go app** (`../stacks-api`, https://stacks-api-y2klm.ondigitalocean.app). The client uses this one. For the API, data model and deployment, read `../stacks-api/CLAUDE.md`.
- **The Flask app** (`../stacks`, https://stacks-tpzmh.ondigitalocean.app). It's the original and is still running as a fallback until it's retired. See `../stacks/CLAUDE.md`.

`../stacks-go` is an abandoned Go port; ignore it.

## Build

There is one target and one scheme, both named `stacks`. The project has no tests and no third-party dependencies.

```sh
xcodebuild -project stacks.xcodeproj -scheme stacks \
  -destination 'generic/platform=iOS Simulator' build
```

## Git

- **`dev` is the main branch.** There is no `main`, even if tooling reports one.
- Do new work on a feature branch created from `dev`, and open PRs with `dev` as the base (for example, `gh pr create --base dev`).

## Backend

- The base URL is the `baseUrl` constant at the top of `stacks/model/StacksService.swift`. By default it points at the Go app. The commented-out lines point at the Flask app (the fallback) and at a local Go server (`127.0.0.1:5056`, started with `../stacks-api/scripts/serve-local.sh`). Don't commit a local URL by accident.
- Auth uses a bearer token. The user pastes it into the login sheet in `StacksView`, and it is stored in the Keychain under the account `com.smashcards.stacks.token`.
- Endpoints:
  - `GET/POST stacks/`
  - `DELETE stacks/{id}`: removes the stack from the current user's stacks only (deletes the user/stack link). The app calls this "Remove". Both backends implement it.
  - `POST/PATCH stacks/{id}/cards`
  - `GET/PUT scores`

## Architecture

- `stacksApp.swift` injects the singleton `Model` (`Model.getModel()`) as an `@EnvironmentObject`. Views read and mutate `model.stacks` and `model.scores` directly.
- `model/` holds the data and logic:
  - **Data:** `Stack` → `Card` → `Fact`s plus `Clue`s. A clue is a group of facts that is shown as the prompt. Each clue has a `Score` from `MIN_SCORE` (1) to `MAX_SCORE` (5), keyed by `clue_id`. A clue with no saved score counts as 1. `Model.progress(stack:)` gives a stack's progress from 0 (every clue at 1) to 1 (every clue at 5), and `StacksView` shows it as a `ProgressRing` on each row in Play mode.
  - **Networking:** `StacksService` has static methods that use `URLSession` completion handlers and call their completions on the main queue.
  - **Play logic:** `Game` keeps a working deck of up to 5 unlearned cards. A card counts as learned when its clues' scores average 5. `noit()` raises a clue's score and `dunnoit()` lowers it, and each change is PUT to the server.
- Views:
  - `StacksView` is the home screen and toggles between Play and Edit.
  - Play mode is `GameView` and `CardView`. Swiping sideways flips the card; swiping up or down means "know it" or "don't know it".
  - Edit mode is `StackView` and `FactsView`.
  - `SettingsView` is unused.
  - the design is to allow clues to be subsets of facts so sometimes there will be multiple facts given together as one clue and sometimes a fact won't be a clue - for now the service makes facts and clues 1-1 

## Conventions and gotchas

- **Temp IDs:** unsaved objects use negative IDs (`TEMP_STACK_ID = -1`). Each model's custom `encode(to:)` leaves out a negative `id` so the server assigns one. A new `Stack` uses `id == 0` and encodes only its `name`.
- **Temp stack:** `Model.ensureTempStack()` adds a scratch stack holding a scratch card, which the card editor uses. Views skip it with `stack.isTempStack()`.
- **Model types are classes:** they are classes, not structs. Mutating them doesn't publish changes on its own, which is why `Model.forceUpdate` exists.
- **Naming:** the code calls unwrapped optionals `bangX` (for example, `if let bangScore = score`). Follow that style.
- **Known problems** to keep in mind when touching nearby code:
  - `Game.cardLearned` divides by `clues.count`, which crashes on a card with no clues.
  - Views force-unwrap `firstIndex(where:)!`.
  - Most decode errors are silently swallowed.
