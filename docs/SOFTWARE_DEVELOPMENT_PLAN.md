# OxygenDynamics software development plan

## Mission

Maintain the MATLAB workflow for bioluminescence oxygen imaging (BOI). Researchers should be able to trace a reported sink or surge measurement to its source recording, event, reference, units and review status. [Researcher workflow and traceability](RESEARCHER_WORKFLOW_AND_TRACEABILITY.md)

## Current software

On `main`, the Batch Editor prepares and resumes recording queues, opens saved results and exports automatic or reviewed measurements to workbooks. The compact workbook presents the saved values for postprocessing. [Batch Editor guide](BOI_BATCH_EDITOR.md)

The optional multichannel workflow analyzes two oxygen channels independently or measures fluorescence on an oxygen event’s footprint. Paired sink depth uses the same saved amplitude, reference frames and review flags as single-channel analysis. Surges use the strict pre-event reference. [Multichannel guide](BOI_MULTICHANNEL.md)

24 November 2026 (VERSION-01). The researcher approved 4.0.0 as the next release, with a candidate first. Saved calculations and exports record the development version, source commit and checkout state.

24 November 2026 (RELEASE-AUTO-01). The researcher approved a fixed candidate and final release procedure. The implementation owner is the root Codex chat. Acceptance covers the Mac gates and a verified GitHub dry-run artifact. Delivery stops at a pull request for review. [Release runbook](../RELEASING.md)

27 November 2026 (OFFSET-01, issue #25). Add optional per-recording and per-channel camera offsets to optical ratios for 4.0.0. Verify original-count detection, saved-definition replay and mixed exports on synthetic recordings. [Measurement guide](CAMERA_OFFSET.md)

27 November 2026 (MARK-01). The researcher marks visible pockets in the source TIFFs before comparing detector settings. The development tool saves pixel centres, frame ranges and the display used, tied to the recording by file hashes. Acceptance uses synthetic recordings and stops at a pull request for review.

1 December 2026 (WORKFLOW-FAST-01, issue #29 part 1). The root chat owns faster batch checks for 4.0.0. Review selected recording headers, verify the staged copies and reuse measured checksums. Acceptance covers full movie reads, saved values, source changes, queue selection, older runs and timings for five generated recordings. Stop at a pull request or a safeguard that cannot be preserved within two repair rounds.

The researcher approved one additional repair round for PR #30. Preserve the source modification time to whole seconds on each staged copy, then verify its bytes and record its identity. The saved TIFF dates must match main. Stop if the saved-value comparison fails.

1 December 2026 (WORKFLOW-RUNALL-01, issue #29 part 2). The root chat owns the numbered single-channel editor and one confirmed action to analyse selected rows and produce the automatic, compact and pocket-trace exports. Preserve opened lists, calculation defaults and output files. Record a timestamp warning when a verified copy cannot retain the requested time. Acceptance covers parity with the individual steps, interruption, failure, trace decisions, workbook readback, desktop use and Mac gates. Stop at a pull request or a safeguard that cannot be kept within two repair rounds.

2 December 2026 (WORKFLOW-RUNALL-02, issue #29). The root chat owns repairs to large combined exports, failure messages and recovery, readable result names, opening the output folder and the recording table height. Acceptance covers the eight-run MAT format comparison, generated workflow parity, numbered button checks and Mac and Linux checks. Stop after two unsuccessful attempts on an item or before changing a saved value or definition.

The researcher approved one further desktop-test attempt with an already-completed generated recording so the test can fail the combined export and exercise recovery through the numbered buttons.

2 December 2026 (WORKFLOW-RUNALL-03, issue #29). The root chat owns format selection from the full MAT payload, including later additions, for 4.0.0. Verify a generated threshold crossing, all saved values, four reader workflows and the Mac and Linux checks. Measure the eight completed runs read-only and report storage and reduction options in the pull request. Stop after two unsuccessful repairs or before changing any saved value or definition.

3 December 2026 (WORKFLOW-RUNALL-04, issue #29). The root chat owns a single verified write of the combined statistics for 4.0.0. Compare both formats with main, test interrupted publication and all readers, and measure the export stages on eight completed runs. Stop on a saved-value difference or after two unsuccessful repairs.

28 December 2026 (RELEASE-PREP-01). The root chat owns neutral example labels, removal of a recording-specific CSV redirect and cleanup of retired wrapper settings before release. Check tracked files and generated imports, preserve measurement definitions and values, and verify the Mac and Linux checks before review.

## Open researcher decisions

- Choose the cutoff for linking candidate pockets between channels.
- Define the hypoxia-amyloid analysis as a separate task.
- Decide whether to design a new vascular analysis feature.
- Decide whether flagged sink references belong in between-channel comparisons.

24 November 2026 (CLEANUP-03). The two batch editors and pocket traces start from the project folder. Other commands are grouped by purpose and are available after `setupOxygenDynamicsPath`. Recording manifests cover the whole project.

24 November 2026 (CLEANUP-02). The researcher approved retirement of the original launcher, curation, iOS, vascular and legacy checking pathways. Use the BOI Batch Editor and its software checks.

The researcher approved the development-record cleanup on 24 November 2026. The complete earlier plan and evidence are preserved in the [pre-cleanup-20261124 tag](https://github.com/drfelixb/OxygenDynamicsV2/tree/pre-cleanup-20261124).
