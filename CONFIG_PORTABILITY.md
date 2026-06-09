# Config Portability

## Goal
Brain config files should work across machines without hard-coded workstation paths whenever possible.

## Preferred Pattern
- Store relative paths when creating config files.
- Resolve paths at load time based on the config file location.
- Keep generated output paths local to the current run.

## Validation
After moving or cloning the project, validate configs before preprocessing.