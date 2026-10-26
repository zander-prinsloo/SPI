# SPI replication and review artifacts

The preliminary 202611 files for internal review are:

- [SPI_data.csv](spi-rep/preview-p0p1/SPI_data.csv)
- [SPI_index.csv](spi-rep/preview-p0p1/SPI_index.csv)
- [Provisional ODIN notice](spi-rep/preview-p0p1/PROVISIONAL_ODIN.md)
- [Revision summary](spi-rep/preview-p0p1/revision_summary_2025.md)

These files contain reference years 2004–2025. They are preliminary, precede
the completed source attestations and reviewer workbooks, and use provisional
ODIN data. The matching durable summary is also in
`docs/revisions/202611/preview/revision_summary_2025.md`.

This is the retained 24 October snapshot, not a claim that the latest branch
has passed normal estimation. The [current status](../docs/update-status-202611.md)
records the mismatched collection run/report and pending approvals.
`03_output_data/` still contains the prior release through 2024.

## Locations

| Directory | Contents |
|---|---|
| `spi-rep/` | Retained preview and replication outputs, comparison baselines, ODIN rehearsals, and run logs; see the folder guide below |
| `spi-gate/` | Historical source-readiness review helpers and evidence |
| `jmp-probe/` | Retained JMP download and calibration probes |
| `oecd-probe/` | Retained OECD and other collection/scoring probes |
| `external-logs/` | Historical SPI test logs and acceptance helpers recovered from the system temporary directory |
| `r-session-artifacts/` | Recovered D4.1 catalogue script and response files from an R session |
| `.scratch/` | Working sandboxes and temporary intermediate files for new runs; ignored by Git |

## `spi-rep/` folder guide

These are retained local run artifacts, not all release candidates. Most are
ignored by Git and are absent from a fresh clone. The folder names are labels
from the work that produced them; in particular, `final/` does not mean the
final 202611 release.

| Folder(s) | What they contain and how to interpret them |
|---|---|
| [`preview-p0p1/`](spi-rep/preview-p0p1/) | The retained preliminary 202611 review snapshot, built 24 October 2026 for reference year 2025 with provisional ODIN. This is the preview identified in the current update-status page. It is not an approved or promoted release. |
| `preview-pre-e6/` | An earlier 202611 preview before the E6 country-matching update. |
| `preview-e6/` | A 202611 preview after the E6 matching update. |
| `preview-final/` | A later 202611 preview build from that sequence. “Final” here names that preview run; it is still provisional and is superseded as the retained review snapshot by `preview-p0p1/`. |
| `preview-legacy-e6-p0p1/` | A comparison preview using the legacy E6 country-name joins, retained to measure the effect of switching to the matched country-code approach. |
| [`final/`](spi-rep/final/) | A 2024-vintage estimation/rebuild snapshot, generated 24 October 2026. Its manifest ends at 2024; the retained stage/vintage comparison checks include failures recorded in `_replication_test_failures.txt`. It is not the 202611 final release. |
| `baseline/`, `baseline_HEAD_8df2865/` | Retained 2024 baseline outputs used for comparisons. The latter records the historical code revision named in its folder; the repository history was later rewritten to remove the oversized IGME input, as described in the [history exclusion record](../docs/revisions/202611/git-history-file-exclusion-2026-10-25.md). |
| `baseline_rebuild/` | A rebuilt 2024 baseline snapshot used to check that the pipeline could reproduce the retained baseline. |
| `phase1/`, `phase2/`, `phase3/`, `phase5/`, `phase6/`, `phase7/`, `phase7b/`, `phase8/` | Intermediate 2024 replication/debug checkpoints from successive pipeline and validation changes. `phase4/` is not present. Their sandbox notes and test outputs record known validation workarounds and results; they are diagnostic history, not approved outputs. |
| `step16/`, `step16b/`, `step19/` | Later named 2024 replication checkpoints, retained as comparison references for the replication workflow. `step16b/` is the example reference used in the reconstruction command below. |
| `step-e6/`, `step-e6-final/` | 2024 replication checkpoints used while evaluating the E6 matching changes. “Final” means the later checkpoint in that comparison, not a published release. |
| `rehearsal/`, `rehearsal-final/`, `rehearsal-final2/` | Retained sandbox rehearsals of a provisional-to-official ODIN transition. Their logs record simulated runs and release-diff/lock behavior; these are not evidence that official ODIN was received or approved for the live update. |

Use the dated manifests, sandbox notes, logs, and test reports within a run
folder to understand its exact inputs and outcome. Do not treat a folder name
or a successful sandbox step as evidence of current release approval.

Git tracks the two review CSVs, provisional ODIN notice, estimation manifest,
revision and vintage-diff reports, and relocation documentation and inventory.
Bulk derived outputs, earlier runs, probes, and recovered helpers and logs
remain in this repository's local folders and are ignored by Git.

Keep all SPI run outputs, logs, working sandboxes, and intermediate files
inside this repository. Run the following commands from the repository root.
Setting the temporary-directory variables before starting R also contains
that R session's temporary files:

```sh
mkdir -p replication/.scratch
export TMPDIR="$PWD/replication/.scratch"
export TMP="$TMPDIR"
export TEMP="$TMPDIR"

Rscript tests/replication/preview_estimation.R \
  --out replication/spi-rep/preview-next
```

The preview, replication, and rehearsal scripts reject output locations
outside the repository. Their working sandboxes and child R sessions use
`replication/.scratch/`. Use a new output directory to retain an earlier run.

## Run modes and prerequisites

Restore the recorded R environment and provide the required manual sources
first. The exact `01_raw_data/1.5_DUIO/UN IGME 2025.csv` is not in Git; see
the [exclusion record](../docs/revisions/202611/git-history-file-exclusion-2026-10-25.md).
Network access can still be required when collectors lack usable caches;
`run_downloads = FALSE` only disables the optional D4.1 catalogue refresh.

| Script | Purpose and important flags |
|---|---|
| `tests/replication/preview_estimation.R` | Current-reference-year preliminary build; `--out` is required; `--keep-sandbox` retains working files; `--legacy-e6` uses the older country-name joins for a matched E6 comparison |
| `tests/replication/run_replication.R` | Isolated 2024 reconstruction; `--code worktree` or a Git ref, `--vintage 2024`, `--out`, optional `--compare`, `--keep-sandbox`, and explicit `--allow-skips` |
| `tests/replication/rehearse_odin_swap.R` | Sandbox rehearsal of a provisional/official transition; `--out` is required and `--keep-sandbox` retains the working set |

Preview and rehearsal scripts disable collection acceptance and vintage-diff
enforcement only inside their sandboxes. Source readers and other validation
can still fail. These modes produce diagnostic/review evidence; they do not
approve sources or replace normal release gates.

Example reconstruction using a retained local comparison reference:

```sh
Rscript tests/replication/run_replication.R \
  --code worktree --vintage 2024 \
  --out replication/spi-rep/replication-next \
  --compare replication/spi-rep/step16b
```

`step16b` and most older run folders are local archives and are not included
in a fresh clone. Restore/rebuild an appropriate reference before comparing.
The executable raw baseline is `25b534706ff6`; historical IDs can be mapped
using the exclusion record. Existing X1 differences and E1–E6 exceptions have
specific scopes; see the [test guide](../docs/user-guide.md#7-interpreting-test-results).
The runner exits nonzero on failures, errors, comparison differences, and
unaccepted skips. `--allow-skips` does not approve failed expectations.

For every deliberate new run, record the invoked command and Git revision
alongside the logs. Inspect the output manifest, provisional notice, vintage
diff, and revision evidence; the manifest's timestamp and vintage do not by
themselves establish which code/source snapshot was used. An earlier preview
cannot be assumed to reproduce newer code. The actual official ODIN transition
also has the [release-record constraint](../docs/odin-delayed-update.md#2-create-the-official-release-record).

## Relocation on 25 October 2026

Existing external artifacts were moved here without changing their contents.
The [audit](external-artifact-audit-2026-10-25.md) describes the scope and
findings. The [manifest](relocation-manifest-2026-10-25.json) records every
original path, current path, byte count, and SHA-256 checksum.

Historical logs and archived helper scripts retain the paths recorded when
they ran. For example, `/tmp/spi-rep/preview-p0p1/` now corresponds to
`replication/spi-rep/preview-p0p1/`. Current documentation references the new
locations. The historical helpers are retained as evidence; use the scripts
under `tests/replication/` for new runs.
