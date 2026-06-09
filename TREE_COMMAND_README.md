# Directory Tree Generator for BIDS Datasets

This script generates a directory tree report showing all folders that contain files, along with file counts and file type distributions. It's optimized for BIDS (Brain Imaging Data Structure) datasets but works with any directory structure.

## Features

- Cross-platform (Windows and Linux)
- BIDS-aware using pybids library
- Shows only directories that contain files (skips empty directories)
- Displays file counts and file type distributions per directory
- Tree format output for easy visualization
- Saves output to a text file in the root of the scanned drive

## Installation

1. Install Python 3.6 or higher
2. Install required dependencies:

```bash
pip install -r requirements_tree.txt
```

Or install pybids directly:

```bash
pip install pybids
```

## Usage

### Windows

```bash
python tree_command.py E:\
```

### Linux

```bash
python tree_command.py /mnt/e
```

Or specify any path:

```bash
python tree_command.py /path/to/directory
```

If no path is specified:
- Windows: defaults to `E:\`
- Linux: defaults to `/mnt/e` (if it exists) or current directory

## Output

The script creates a `directory_tree.txt` file in the root of the scanned drive/path with output like:

```
E:
+-- TLE_Study
|   Total Files: 10
|     .json : 5
|     .txt : 3
|     .nii.gz : 2
|   +-- sub-001
|   |   +-- ses-001
|   |   |   Total Files: 150
|   |   |     .dcm : 100
|   |   |     .json : 50
|   |   |   +-- dicoms
|   |   |   |   Total Files: 100
|   |   |   |     .dcm : 100
```

## Notes

- The script will attempt to parse the directory as a BIDS dataset if pybids is installed
- If BIDS parsing fails or pybids is not installed, it falls back to standard directory traversal
- Large drives may take a while to scan - the script will show progress
- Directories that cannot be accessed (permission errors) are skipped

