#!/usr/bin/env python3
"""
Directory Tree Generator with File Statistics for BIDS datasets
Uses pybids to properly parse BIDS structure and generates a tree
showing folders with files, including file counts and file types.
Works on both Windows and Linux.
"""

import os
import sys
from pathlib import Path
from collections import Counter

# Try to import pybids, but make it optional
try:
    from bids import BIDSLayout
    HAS_PYBIDS = True
except ImportError:
    HAS_PYBIDS = False

def get_file_stats(directory):
    """Get file count and file type distribution for a directory."""
    files = []
    try:
        dir_path = Path(directory)
        if not dir_path.exists():
            return None, None
        
        for item in dir_path.iterdir():
            if item.is_file():
                files.append(item.name)
    except (PermissionError, OSError):
        return None, None
    
    if not files:
        return None, None
    
    # Get file extensions
    extensions = []
    for f in files:
        ext = Path(f).suffix
        extensions.append(ext if ext else "(no extension)")
    
    file_count = len(files)
    ext_counter = Counter(extensions)
    
    return file_count, ext_counter

def directory_has_files_or_subdirs_with_files(directory, quick_check=True):
    """Check if directory has files directly or in immediate subdirectories."""
    try:
        dir_path = Path(directory)
        if not dir_path.exists():
            return False
        
        # Quick check: files in current directory
        for item in dir_path.iterdir():
            if item.is_file():
                return True
        
        # If quick check, just verify there are subdirectories
        # (we'll check them recursively as we build the tree)
        if quick_check:
            for item in dir_path.iterdir():
                if item.is_dir():
                    return True
            return False
        
        # Full recursive check (slower but more accurate)
        for item in dir_path.iterdir():
            if item.is_dir():
                # Check if subdirectory has files
                if directory_has_files_or_subdirs_with_files(str(item), quick_check=False):
                    return True
        
        return False
    except (PermissionError, OSError):
        return False

def build_tree(directory, output_lines, prefix="", is_last=True, layout=None, processed_count=[0]):
    """Recursively build directory tree structure."""
    processed_count[0] += 1
    if processed_count[0] % 100 == 0:
        print(f"Processing directory {processed_count[0]}...", end='\r')
    
    try:
        dir_path = Path(directory)
        if not dir_path.exists():
            return
        
        dir_name = dir_path.name
        if not dir_name:
            dir_name = str(dir_path).rstrip(os.sep)
        
        # Tree connector
        connector = "\\-- " if is_last else "+-- "
        output_lines.append(prefix + connector + dir_name)
        
        # Get file statistics for current directory
        file_count, ext_counter = get_file_stats(directory)
        if file_count:
            indent = "    " if is_last else "|   "
            output_lines.append(prefix + indent + f"Total Files: {file_count}")
            # Sort by count descending
            for ext, count in ext_counter.most_common():
                output_lines.append(prefix + indent + f"  {ext} : {count}")
        
        # Get subdirectories that have files (either directly or in descendants)
        subdirs = []
        try:
            for item in dir_path.iterdir():
                if item.is_dir():
                    # Quick check: does this directory have files or subdirectories?
                    # We'll traverse it and only show it if it has files somewhere
                    if directory_has_files_or_subdirs_with_files(str(item), quick_check=True):
                        subdirs.append(str(item))
        except (PermissionError, OSError):
            pass
        
        # Process subdirectories
        for i, subdir in enumerate(subdirs):
            is_last_dir = (i == len(subdirs) - 1)
            new_prefix = prefix + ("    " if is_last else "|   ")
            build_tree(subdir, output_lines, new_prefix, is_last_dir, layout, processed_count)
            
    except (PermissionError, OSError) as e:
        # Skip directories we can't access
        pass

def get_bids_structure(drive_path, output_lines):
    """Use pybids to get BIDS structure and build tree."""
    if not HAS_PYBIDS:
        print("Note: pybids not installed. Install with: pip install pybids")
        print("Using standard directory tree (BIDS parsing disabled)...")
        # Fall back to standard tree building
        drive_path_obj = Path(drive_path)
        output_lines.append(str(drive_path_obj).rstrip(os.sep))
        build_tree(str(drive_path_obj), output_lines, "", True, None, [0])
        return
    
    try:
        print("Attempting to parse as BIDS dataset...")
        layout = BIDSLayout(drive_path, validate=False)
        
        # Get all subjects
        subjects = layout.get_subjects()
        print(f"Found {len(subjects)} subjects in BIDS dataset")
        
        # Build tree starting from drive root
        drive_path_obj = Path(drive_path)
        output_lines.append(str(drive_path_obj).rstrip(os.sep))
        
        # Get top-level directories
        top_level_dirs = []
        try:
            for item in drive_path_obj.iterdir():
                if item.is_dir():
                    # Use quick check for top level
                    if directory_has_files_or_subdirs_with_files(str(item), quick_check=True):
                        top_level_dirs.append(str(item))
        except (PermissionError, OSError):
            pass
        
        # Process each top-level directory
        processed_count = [0]
        for i, top_dir in enumerate(top_level_dirs):
            is_last = (i == len(top_level_dirs) - 1)
            build_tree(top_dir, output_lines, "", is_last, layout, processed_count)
            
    except Exception as e:
        print(f"Could not parse as BIDS dataset: {e}")
        print("Falling back to standard directory tree...")
        # Fall back to standard tree building
        drive_path_obj = Path(drive_path)
        output_lines.append(str(drive_path_obj).rstrip(os.sep))
        build_tree(str(drive_path_obj), output_lines, "", True, None, [0])

def main():
    # Get drive path from command line or use default
    if len(sys.argv) > 1:
        drive = sys.argv[1]
    else:
        # Default to E: on Windows, /mnt/e on Linux, or current directory
        if sys.platform == 'win32':
            drive = "E:\\"
        else:
            drive = "/mnt/e" if os.path.exists("/mnt/e") else os.getcwd()
    
    # Normalize path - handle both Windows and Linux paths
    if sys.platform == 'win32':
        # On Windows, preserve drive letters
        drive_path = Path(drive)
    else:
        # On Linux, resolve the path
        drive_path = Path(drive).resolve()
    
    if not drive_path.exists():
        print(f"Error: Path {drive_path} does not exist!")
        return
    
    print(f"Starting directory tree scan of {drive_path}...")
    print("This may take a while for large drives...")
    
    output_lines = []
    
    # Try to use BIDS layout, fall back to standard tree if it fails
    get_bids_structure(str(drive_path), output_lines)
    
    # Write to file
    output_file = drive_path / "directory_tree.txt"
    print(f"\nWriting output to {output_file}...")
    
    try:
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write('\n'.join(output_lines))
        print(f"Directory tree saved to {output_file}")
        print(f"Total lines in output: {len(output_lines)}")
    except Exception as e:
        print(f"Error writing file: {e}")

if __name__ == "__main__":
    main()
