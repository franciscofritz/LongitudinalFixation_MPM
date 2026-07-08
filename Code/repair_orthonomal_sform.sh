#!/usr/bin/env bash
set -euo pipefail

INPUT_LIST="${1:-input_list.txt}"
TOL="${ORTHO_TOL:-1e-5}"

command -v python3 >/dev/null 2>&1 || {
    echo "python3 is required for header repair." >&2
    exit 1
}
python3 -c "import numpy, nibabel" >/dev/null 2>&1 || {
    echo "python3 with NumPy and nibabel is required (pip install numpy nibabel)." >&2
    exit 1
}

python3 - "$INPUT_LIST" "$TOL" <<'PY'
import os
import sys
import shutil
import numpy as np
import nibabel as nib
from datetime import datetime

input_list = sys.argv[1]
tol = float(sys.argv[2])

def repaired_name(path):
    if path.endswith("_MTsat.nii.gz"):
        return path[:-len("_MTsat.nii.gz")] + "_headerRepaired_MTsat.nii.gz"
    if path.endswith(".nii.gz"):
        return path[:-len(".nii.gz")] + "_headerRepaired.nii.gz"
    return path + "_headerRepaired"

def sform_is_orthonormal(img):
    hdr = img.header
    if int(hdr["sform_code"]) == 0:
        return True, 0.0

    aff = img.get_sform()
    M = aff[:3, :3]
    spacing = np.asarray(hdr.get_zooms()[:3], dtype=float)

    if np.any(spacing <= 0) or not np.all(np.isfinite(M)):
        return False, np.inf

    D = M / spacing
    err = np.max(np.abs(np.dot(D.T, D) - np.eye(3)))
    return err <= tol, err

def repair_sform(infile, outfile):
    img = nib.load(infile)
    hdr = img.header.copy()

    aff = img.get_sform()
    M = aff[:3, :3]
    spacing = np.asarray(hdr.get_zooms()[:3], dtype=float)

    D = M / spacing
    U, _, Vt = np.linalg.svd(D)
    R = np.dot(U, Vt)

    # Preserve handedness.
    if np.linalg.det(R) * np.linalg.det(D) < 0:
        U[:, -1] *= -1
        R = np.dot(U, Vt)

    new_aff = aff.copy()
    new_aff[:3, :3] = R * spacing

    out = nib.Nifti1Image(img.dataobj, new_aff, hdr)
    out.set_sform(new_aff, code=max(int(hdr["sform_code"]), 1))

    # Keep qform disabled if it was disabled, otherwise make it consistent.
    if int(hdr["qform_code"]) > 0:
        out.set_qform(new_aff, code=int(hdr["qform_code"]))
    else:
        out.set_qform(new_aff, code=0)

    nib.save(out, outfile)

with open(input_list, "r") as f:
    lines = [line.rstrip("\n") for line in f]

new_lines = []
changed = []

for line in lines:
    path = line.strip()

    if not path or path.startswith("#"):
        new_lines.append(line)
        continue

    if "_headerRepaired" in path:
        new_lines.append(line)
        continue

    if not os.path.exists(path):
        print("WARNING missing file, keeping unchanged: {}".format(path))
        new_lines.append(line)
        continue

    img = nib.load(path)
    ok, err = sform_is_orthonormal(img)

    if ok:
        print("OK       err={:.3e}  {}".format(err, path))
        new_lines.append(line)
        continue

    outpath = repaired_name(path)
    print("REPAIR   err={:.3e}  {}".format(err, path))
    print("      -> {}".format(outpath))

    if not os.path.exists(outpath):
        repair_sform(path, outpath)
    else:
        print("         output exists, not overwriting")

    new_lines.append(outpath)
    changed.append((path, outpath, err))

timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
backup = "{}.bak_{}".format(input_list, timestamp)
shutil.copy2(input_list, backup)

tmp = "{}.tmp_{}".format(input_list, timestamp)
with open(tmp, "w") as f:
    for line in new_lines:
        f.write(line + "\n")

if os.path.exists(input_list):
    os.remove(input_list)
os.rename(tmp, input_list)

print("")
print("Done. Repaired/redirected {} files.".format(len(changed)))
print("Backup written to: {}".format(backup))
PY