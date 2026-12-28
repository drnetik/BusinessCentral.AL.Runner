# Tests of netik's fork

Upstream serves a behavior only in the exact shapes its corpus measured and refuses the rest ("not run"). The Cargo
feature `nup` serves these two in general, as assumptions:

- a report with `InherentPermissions = X` or `InherentEntitlements = X` (`8080-report-inherent-permissions`)
- `TransferFields` from a removed Code or Text field (`10194-transferfields-removed-text-code`)

One fix is on in every build: a page calculates the FlowFields it shows again when code in OnAfterGetCurrRecord or its
event reads a row into `Rec` (`page-flowfields-after-find`).

Only `nup-release.yml` turns the feature on, so upstream's own tests stay unchanged. `run.sh PATH_TO_BINARY` runs these
apps, and the lookup fix's app under `tests/neighbors/`, on the binary that ships.
