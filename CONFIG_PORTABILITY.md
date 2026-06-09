# Brain Config File Portability

## Overview

The brain configuration files (`brain_config.mat`) now store **relative paths** instead of absolute paths. This makes them portable - they can be shared via GitHub or moved to any location and will work correctly.

## How It Works

### 1. Creating Config Files
When you run `create_brain_config_file('Brain1')`, the function:
- Stores paths **relative to the brain folder**
- Example: `folder_paths{i} = 'Nii_MPM/180423'` (not `D:\Data\Brain1\Nii_MPM\180423`)
- Example: `transformation_file = 'manual_transformation.mat'` (not full path)

### 2. Loading Config Files
When you load the config with `load_brain_config('Brain1')`:
- Function detects where the config file is located
- Resolves all relative paths to absolute paths based on config file location
- Config works regardless of where the brain folder is located

### 3. Portability
If you:
1. Create config on your PC: `D:\Data\Brain1\brain_config.mat`
2. Upload to GitHub
3. Download on another PC: `C:\Projects\Brain1\brain_config.mat`

The config will automatically work because paths are resolved relative to where the config file is located.

## Path Storage

### Stored in Config File (Relative):
- `folder_paths` - Relative paths like `'Nii_MPM/180423'` or `'180424'`
- `transformation_file` - Just filename: `'manual_transformation.mat'`
- `analysis_folder_name` - Folder name: `'250515_TissueReg'`

### Computed on Load (Absolute):
- `brain_path_absolute` - Absolute path to brain folder
- `nii_mpm_path_absolute` - Absolute path to Nii_MPM folder
- `analysis_folder_path` - Absolute path to analysis folder (if extended)

## Example

```matlab
% On your PC
cd('D:\LongitudinalFixation_Paper\LongitudinalFixation_MPM');
create_brain_config_file('Brain1');
% Config file contains relative paths

% On another PC (after downloading from GitHub)
cd('C:\Users\OtherUser\Project');
load_brain_config('Brain1');  % Works! Paths resolved automatically
```

## Backward Compatibility

The system supports both formats:
- **Old configs** (with absolute paths) - Still work, paths used as-is
- **New configs** (with relative paths) - Paths resolved on load

When you create new config files, they will use relative paths. Existing config files with absolute paths will continue to work.

## Updating Existing Config Files

To update existing config files to use relative paths:

```matlab
% Load config (resolves paths)
brain_config = load_brain_config('Brain1');

% Convert to relative and save
brain_config = make_config_paths_relative(brain_config, brain_config.brain_path_absolute);
save('Brain1/brain_config.mat', 'brain_config', '-v7.3');
```

Or simply recreate:
```matlab
create_brain_config_file('Brain1');  % Creates new config with relative paths
```

## Benefits

1. **GitHub-friendly** - Config files can be version controlled
2. **Cross-platform** - Works on Windows, Linux, macOS
3. **Portable** - Share config files with collaborators
4. **Location-independent** - Works regardless of where data is stored

