# Brain Config Requirements

## Required
- Each committed schematic brain folder should contain `brain_config.mat` only when real metadata is intentionally versioned.
- For this repo cleanup, Brain folders are tracked as empty schematic input folders using placeholders.
- Runtime data should be supplied locally by the user.

## Config Behavior
- Paths should be portable when possible.
- `load_brain_config` should fail clearly if required metadata is missing.
- Analysis should read metadata through config helpers rather than hard-coded folder names.