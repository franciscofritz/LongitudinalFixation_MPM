#!/usr/bin/env python3
"""
Limited Directory Tree Generator - First 2 levels only
Shows only first and second level directories with file counts
for specific file types: .dat, .pdf, .png, .zip
"""

import os
import sys
from pathlib import Path
from collections import Counter

# File types to track
TRACKED_EXTENSIONS = {'.dat', '.pdf', '.png', '.zip'}

def get_file_stats_limited(directory):
    """Get file count for tracked file types only."""
    file_counts = Counter()
    try:
        dir_path = Path(directory)
        if not dir_path.exists():
            return None
        
        for item in dir_path.iterdir():
            if item.is_file():
                ext = item.suffix.lower()
                if ext in TRACKED_EXTENSIONS:
                    file_counts[ext] += 1
        
        # Return None if no tracked files found
        if not file_counts:
            return None
        
        return file_counts
    except (PermissionError, OSError):
        return None

def build_tree_limited(directory, output_lines, prefix="", is_last=True, current_level=0, max_level=1, is_root=False):
    """Recursively build directory tree structure (limited to 2 levels)."""
    if current_level > max_level:
        return
    
    try:
        dir_path = Path(directory)
        if not dir_path.exists():
            return
        
        dir_name = dir_path.name
        if not dir_name:
            dir_name = str(dir_path).rstrip(os.sep)
        
        # Don't add root name again if it's already been added
        if not is_root:
            # Tree connector
            connector = "\\-- " if is_last else "+-- "
            output_lines.append(prefix + connector + dir_name)
        
        # Get file statistics for tracked file types only
        file_counts = get_file_stats_limited(directory)
        if file_counts:
            indent = "    " if is_last else "|   "
            total_files = sum(file_counts.values())
            output_lines.append(prefix + indent + f"Total Tracked Files: {total_files}")
            # Show counts for each tracked extension (only if > 0)
            for ext in sorted(TRACKED_EXTENSIONS):
                count = file_counts.get(ext, 0)
                if count > 0:
                    output_lines.append(prefix + indent + f"  {ext} : {count}")
        
        # Only process subdirectories if we haven't reached max level
        if current_level < max_level:
            subdirs = []
            try:
                for item in dir_path.iterdir():
                    if item.is_dir():
                        # Check if this directory has any tracked files or subdirectories
                        has_tracked_files = get_file_stats_limited(str(item)) is not None
                        # Also check if it has subdirectories (for level 2)
                        if current_level == 0:  # At level 1, check for subdirs
                            try:
                                has_subdirs = any(subitem.is_dir() for subitem in item.iterdir())
                                if has_tracked_files or has_subdirs:
                                    subdirs.append(str(item))
                            except:
                                if has_tracked_files:
                                    subdirs.append(str(item))
                        else:
                            if has_tracked_files:
                                subdirs.append(str(item))
            except (PermissionError, OSError):
                pass
            
            # Process subdirectories
            for i, subdir in enumerate(subdirs):
                is_last_dir = (i == len(subdirs) - 1)
                new_prefix = prefix + ("    " if is_last else "|   ")
                build_tree_limited(subdir, output_lines, new_prefix, is_last_dir, current_level + 1, max_level, False)
            
    except (PermissionError, OSError) as e:
        # Skip directories we can't access
        pass

def main():
    # Default to E:\
    if len(sys.argv) > 1:
        drive = sys.argv[1]
    else:
        if sys.platform == 'win32':
            drive = "E:\\"
        else:
            drive = "/mnt/e" if os.path.exists("/mnt/e") else os.getcwd()
    
    # Normalize path
    if sys.platform == 'win32':
        drive_path = Path(drive)
    else:
        drive_path = Path(drive).resolve()
    
    if not drive_path.exists():
        print(f"Error: Path {drive_path} does not exist!")
        return
    
    print(f"Starting limited directory tree scan of {drive_path}...")
    print("Showing only first 2 levels, tracking: .dat, .pdf, .png, .zip files")
    
    output_lines = []
    
    # Start building tree from root (level 0 = root, level 1 = first level, level 2 = second level)
    # We want to show root, first level, and second level (so max_level = 2, but we start at 0)
    root_name = str(drive_path).rstrip(os.sep)
    output_lines.append(root_name)
    build_tree_limited(str(drive_path), output_lines, "", True, 0, 2, is_root=True)
    
    # Write to file
    output_file = drive_path / "directory_tree_limited.txt"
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

