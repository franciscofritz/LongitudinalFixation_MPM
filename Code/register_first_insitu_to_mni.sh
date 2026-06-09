#!/usr/bin/env bash
# Register the first in-situ time point (per brain) to the MNI / in-vivo template.
# - Uses ANTs to register template→subject, then applies inverse transforms.
# - Strategy: Register MNI template to each subject's first in-situ timepoint,
#   then apply inverse transforms to bring subject data into MNI space.
# - Determines the first in-situ acquisition per brain via days.mat/timepoints_brain.mat
#   and TissueFixativeNames.mat, mirroring the logic used elsewhere in the project.

set -euo pipefail

usage() {
    cat <<'USAGE'
register_first_insitu_to_mni.sh [options]

Registers the first in-situ time point of Brain1, Brain2, Brain3 and Brain6
from the 250515_TissueReg folders into the MNI / in-vivo template space
(mean maps stored in Code/InVivo_3T).

Options:
  --project-root <path>      Root folder (defaults to repo root inferred from script).
  --brain-root <path>        Folder that contains Brain* directories (defaults to project root).
  --brains <comma list>      Override the default brain list (Brain1,Brain2,Brain3,Brain6).
  --template <path>          Fixed/reference image (defaults to Code/InVivo_3T/mean_R1.nii).
  --template-mask <path>     Brain mask for the template (defaults to Code/InVivo_3T/Segmentation/BrainMask_NoCSF.nii).
  --insitu-sub <name>        Subfolder that holds TissueReg data (default: 250515_TissueReg).
  --output <path>            Output folder for transforms + warped maps (default: Results/InSitu2MNI).
  --ants-threads <n>         Number of threads to pass to ANTs (default: 8).
  --ants-transform <label>   antsRegistrationSyN.sh transform type (default: so).
  -h | --help                Show this help and exit.

Environment:
  ANTSPATH must point to your ANTs binaries or antsRegistrationSyN.sh must be on PATH.
  Python 3 with NumPy + SciPy is required to parse the .mat metadata.

Example:
  bash Code/register_first_insitu_to_mni.sh \
      --project-root /data/LongitudinalFixation_MPM \
      --brain-root /data/LongitudinalFixation_MPM/Brains \
      --template /data/LongitudinalFixation_MPM/Code/InVivo_3T/mean_R1.nii
USAGE
}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
default_project_root="$(cd "${script_dir}/.." && pwd)"

PROJECT_ROOT="${default_project_root}"
BRAIN_ROOT="${PROJECT_ROOT}"
BRAIN_LIST=("Brain1" "Brain2" "Brain3" "Brain6")
TEMPLATE_IMAGE=""
TEMPLATE_MASK=""
INSITU_SUBFOLDER="250515_TissueReg"
OUTPUT_ROOT=""
ANTS_THREADS=8
ANTS_TRANSFORM="so"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --project-root)
            PROJECT_ROOT="$2"; shift 2 ;;
        --brain-root)
            BRAIN_ROOT="$2"; shift 2 ;;
        --brains)
            IFS=',' read -r -a BRAIN_LIST <<<"$2"; shift 2 ;;
        --template)
            TEMPLATE_IMAGE="$2"; shift 2 ;;
        --template-mask)
            TEMPLATE_MASK="$2"; shift 2 ;;
        --insitu-sub)
            INSITU_SUBFOLDER="$2"; shift 2 ;;
        --output)
            OUTPUT_ROOT="$2"; shift 2 ;;
        --ants-threads)
            ANTS_THREADS="$2"; shift 2 ;;
        --ants-transform)
            ANTS_TRANSFORM="$2"; shift 2 ;;
        -h|--help)
            usage; exit 0 ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            exit 1 ;;
    esac
done

PROJECT_ROOT="$(cd "${PROJECT_ROOT}" && pwd)"
BRAIN_ROOT="$(cd "${BRAIN_ROOT}" && pwd)"
TEMPLATE_IMAGE="${TEMPLATE_IMAGE:-${PROJECT_ROOT}/Code/InVivo_3T/mean_R1.nii}"
TEMPLATE_MASK="${TEMPLATE_MASK:-${PROJECT_ROOT}/Code/InVivo_3T/Segmentation/BrainMask_NoCSF.nii}"
OUTPUT_ROOT="${OUTPUT_ROOT:-${PROJECT_ROOT}/Results/InSitu2MNI}"

mkdir -p "${OUTPUT_ROOT}"

metadata_file="${OUTPUT_ROOT}/registration_metadata.tsv"
echo -e "brain\tdate_folder\tday\tfixative\tmoving_image\tregistration_prefix" > "${metadata_file}"

command -v antsRegistrationSyN.sh >/dev/null 2>&1 || {
    echo "antsRegistrationSyN.sh not found on PATH. Please load ANTs first." >&2
    exit 1
}
command -v antsApplyTransforms >/dev/null 2>&1 || {
    echo "antsApplyTransforms not found on PATH. Please load ANTs first." >&2
    exit 1
}
command -v python3 >/dev/null 2>&1 || {
    echo "python3 is required to parse days.mat / TissueFixativeNames.mat." >&2
    exit 1
}
python3 -c "import numpy, scipy.io" >/dev/null 2>&1 || {
    echo "python3 with NumPy and SciPy is required (pip install numpy scipy)." >&2
    exit 1
}

if [[ ! -f "${TEMPLATE_IMAGE}" ]]; then
    echo "Template image ${TEMPLATE_IMAGE} was not found." >&2
    exit 1
fi
if [[ ! -f "${TEMPLATE_MASK}" ]]; then
    echo "Template mask ${TEMPLATE_MASK} was not found." >&2
    exit 1
fi
command -v ImageMath >/dev/null 2>&1 || {
    echo "ImageMath not found on PATH. Please load ANTs tools (ImageMath)." >&2
    exit 1
}

echo "Project root : ${PROJECT_ROOT}"
echo "Brain root   : ${BRAIN_ROOT}"
echo "Output dir   : ${OUTPUT_ROOT}"
echo "Template     : ${TEMPLATE_IMAGE}"
echo "TemplateMask : ${TEMPLATE_MASK}"
echo "In situ sub  : ${INSITU_SUBFOLDER}"
echo "Brains       : ${BRAIN_LIST[*]}"
echo "ANTs threads : ${ANTS_THREADS}"
echo

export ITK_GLOBAL_DEFAULT_NUMBER_OF_THREADS="${ANTS_THREADS}"
export OMP_NUM_THREADS="${ANTS_THREADS}"

preferred_fixatives="in situ,insitu,pbs"

python_helper() {
    python3 - "$1" "$2" "$3" <<'PY'
import json
import re
import sys
from pathlib import Path

import numpy as np
from scipy.io import loadmat

try:
    import h5py  # noqa: F401
except ImportError:
    h5py = None

brain_dir = Path(sys.argv[1])
subfolder = sys.argv[2]
priority = [p.strip().lower() for p in sys.argv[3].split(',') if p.strip()]

def read_mat_file(path):
    try:
        return loadmat(str(path), squeeze_me=True)
    except NotImplementedError:
        if h5py is None:
            raise RuntimeError(
                "{} is MATLAB v7.3; install h5py to read it.".format(path)
            )
        data = {}
        with h5py.File(str(path), "r") as handle:
            for key in handle.keys():
                data[key] = np.array(handle[key]).squeeze()
        return data

def normalize_numeric_array(values):
    arr = np.atleast_1d(values).flatten()
    out = []
    for val in arr:
        if isinstance(val, (float, int, np.floating, np.integer)):
            out.append(float(val))
            continue
        if isinstance(val, bytes):
            text = val.decode("utf-8", errors="ignore")
        elif isinstance(val, str):
            text = val
        else:
            text = str(val)
        try:
            out.append(float(text))
            continue
        except ValueError:
            matches = re.findall(r"[-+]?\d*\.?\d+", text)
            if matches:
                out.append(float(matches[0]))
    if not out:
        raise ValueError("Could not parse numeric data from {}".format(values))
    return np.array(out, dtype=float)

def load_days(brain_path):
    candidates = ("timepoints_brain.mat", "days.mat")
    keys = ("days_hh", "days", "dayshh", "days_h", "day")
    for cand in candidates:
        fpath = brain_path / cand
        if not fpath.exists():
            continue
        mat = read_mat_file(fpath)
        for key in keys:
            if key in mat:
                return normalize_numeric_array(mat[key])
    raise FileNotFoundError("None of {} with expected keys {} was found in {}".format(
        candidates, keys, brain_path))

def load_fixatives(brain_path, length):
    fpath = brain_path / "TissueFixativeNames.mat"
    if not fpath.exists():
        return ["unknown"] * length
    mat = read_mat_file(fpath)
    for key in ("TissueFixative", "tissueFixative", "fixativeNames"):
        if key in mat:
            raw = np.atleast_1d(mat[key]).flatten()
            result = []
            for entry in raw:
                if entry is None:
                    result.append("unknown")
                elif isinstance(entry, bytes):
                    result.append(entry.decode("utf-8", errors="ignore"))
                elif isinstance(entry, str):
                    result.append(entry)
                else:
                    value = entry.item() if hasattr(entry, "item") else entry
                    if isinstance(value, bytes):
                        result.append(value.decode("utf-8", errors="ignore"))
                    else:
                        result.append(str(value))
            return result
    return ["unknown"] * length

days = load_days(brain_dir)
fixatives = load_fixatives(brain_dir, len(days))

if len(fixatives) != len(days):
    min_len = min(len(fixatives), len(days))
    fixatives = fixatives[:min_len]
    days = days[:min_len]

tissue_root = brain_dir / subfolder
if not tissue_root.exists():
    raise FileNotFoundError("{} does not exist".format(tissue_root))
date_dirs = sorted([d for d in tissue_root.iterdir() if d.is_dir()])
if not date_dirs:
    raise RuntimeError("No subfolders were found under {}".format(tissue_root))

fix_norm = [f.lower() for f in fixatives]
idx = None
for label in priority:
    matches = [i for i, txt in enumerate(fix_norm) if label in txt]
    if matches:
        idx = matches[0]
        break
if idx is None:
    idx = 0
if idx >= len(date_dirs):
    idx = len(date_dirs) - 1

selected = date_dirs[idx]
day_val = float(days[idx]) if idx < len(days) else float(days[0])
fix_label = fixatives[idx] if idx < len(fixatives) else "unknown"

print(json.dumps({
    "folder": selected.as_posix(),
    "date_folder": selected.name,
    "day": day_val,
    "fixative": fix_label
}))
PY
}

find_first_map() {
    local folder="$1"
    local suffix="$2"
    find "${folder}" -maxdepth 1 -type f \( -name "optAntsLR_*${suffix}.nii" -o -name "optAntsLR_*${suffix}.nii.gz" \) \
        | head -n 1
}

build_subject_mask() {
    local tissue_dir="$1"
    local out_mask="$2"

    local c1 c2 c3 c4
    c1="$(find "${tissue_dir}" -maxdepth 1 -type f -name "c1*.nii*" | head -n 1)"
    c2="$(find "${tissue_dir}" -maxdepth 1 -type f -name "c2*.nii*" | head -n 1)"
    c3="$(find "${tissue_dir}" -maxdepth 1 -type f -name "c3*.nii*" | head -n 1)"
    c4="$(find "${tissue_dir}" -maxdepth 1 -type f -name "c4*.nii*" | head -n 1)"

    if [[ -z "${c1}" || -z "${c2}" || -z "${c3}" || -z "${c4}" ]]; then
        echo "    Tissue classes (c1–c4) not found in ${tissue_dir}; skipping mask build."
        return 1
    fi

    # Check for OutsideAreasToRemove_c4.nii.gz and apply it to c4 if present
    local outside_remove="${tissue_dir}/OutsideAreasToRemove_c4.nii.gz"
    if [[ -f "${outside_remove}" ]]; then
        echo "    Found OutsideAreasToRemove_c4.nii.gz, applying to c4..."
        local c4_masked="${out_mask%.nii*}_c4_masked.nii.gz"
        
        # Use Python helper to apply the mask: c4_masked = c4 .* ~(OutsideAreasToRemove)
        if ! python3 - "${c4}" "${outside_remove}" "${c4_masked}" <<'PYMASK'
import sys
import numpy as np
try:
    import nibabel as nib
except ImportError:
    print("Error: nibabel not available. Install with: pip install nibabel", file=sys.stderr)
    sys.exit(1)

c4_file = sys.argv[1]
outside_remove_file = sys.argv[2]
c4_masked_file = sys.argv[3]

try:
    # Load images
    c4_img = nib.load(c4_file)
    # Support both old and new nibabel API
    if hasattr(c4_img, 'get_fdata'):
        c4_data = c4_img.get_fdata().astype(np.float32)
    else:
        c4_data = np.asarray(c4_img.get_data(), dtype=np.float32)
    
    outside_img = nib.load(outside_remove_file)
    if hasattr(outside_img, 'get_fdata'):
        outside_data = outside_img.get_fdata().astype(np.float32)
    else:
        outside_data = np.asarray(outside_img.get_data(), dtype=np.float32)
    
    # Create binary mask (threshold > 0.0001)
    outside_binary = (outside_data > 0.0001).astype(np.float32)
    
    # Invert: keep_mask = 1 - outside_binary
    keep_mask = 1.0 - outside_binary
    
    # Apply mask: c4_masked = c4 .* keep_mask
    c4_masked_data = c4_data * keep_mask
    
    # Save result using same header as input
    # Get data type from header
    if hasattr(c4_img, 'get_data_dtype'):
        dtype = c4_img.get_data_dtype()
    else:
        dtype = c4_img.header.get_data_dtype()
    
    c4_masked_img = nib.Nifti1Image(c4_masked_data.astype(dtype), 
                                    c4_img.affine, c4_img.header)
    nib.save(c4_masked_img, c4_masked_file)
except Exception as e:
    print("Error in Python masking: {}".format(e), file=sys.stderr)
    import traceback
    traceback.print_exc()
    sys.exit(1)
PYMASK
        then
            echo "    Error: Failed to apply OutsideAreasToRemove mask to c4"
            echo "    Continuing without mask application..."
            return 1
        fi
        
        # Use masked c4
        c4="${c4_masked}"
        echo "    Successfully applied OutsideAreasToRemove mask to c4"
    fi

    local tmp_sum="${out_mask%.nii*}_tmpSum.nii.gz"
    ImageMath 3 "${tmp_sum}" addtozero "${c1}" "${c2}"
    ImageMath 3 "${tmp_sum}" addtozero "${tmp_sum}" "${c3}"
    ImageMath 3 "${tmp_sum}" addtozero "${tmp_sum}" "${c4}"
    ThresholdImage 3 "${tmp_sum}" "${out_mask}" 0.0001 100000
    rm -f "${tmp_sum}"
    
    # Clean up masked c4 if it was created
    if [[ -f "${out_mask%.nii*}_c4_masked.nii.gz" ]]; then
        rm -f "${out_mask%.nii*}_c4_masked.nii.gz"
    fi
    
    return 0
}

for brain in "${BRAIN_LIST[@]}"; do
    brain_dir="${BRAIN_ROOT}/${brain}"
    if [[ ! -d "${brain_dir}" ]]; then
        echo "Skipping ${brain}: folder ${brain_dir} not found."
        continue
    fi

    echo "------------------------------------------------------------"
    echo "Processing ${brain}"

    meta_json="$(python_helper "${brain_dir}" "${INSITU_SUBFOLDER}" "${preferred_fixatives}")" || {
        echo "Failed to parse metadata for ${brain}" >&2
        continue
    }

    readarray -t meta_fields < <(
        python3 -c "import json,sys;
d=json.loads(sys.stdin.read());
print(d['folder']);
print(d['date_folder']);
print(d['day']);
print(d['fixative'])" <<<"${meta_json}"
    )
    folder="${meta_fields[0]}"
    date_folder="${meta_fields[1]}"
    day_value="${meta_fields[2]}"
    fix_label="${meta_fields[3]}"

    if [[ -z "${folder}" || ! -d "${folder}" ]]; then
        echo "Computed in-situ folder for ${brain} is invalid: ${folder}" >&2
        continue
    fi

    moving_image="$(find_first_map "${folder}" "R1")"
    if [[ -z "${moving_image}" ]]; then
        moving_image="$(find_first_map "${folder}" "MTsat")"
    fi
    if [[ -z "${moving_image}" ]]; then
        echo "Could not locate a moving image (R1 or MTsat) in ${folder}" >&2
        continue
    fi

    brain_out="${OUTPUT_ROOT}/${brain}"
    mkdir -p "${brain_out}"
    out_prefix="${brain_out}/${date_folder}_toMNI_"

    echo "  In-situ folder : ${folder}"
    echo "  Fixative label : ${fix_label}"
    echo "  Day (hh)       : ${day_value}"
    echo "  Subject image  : ${moving_image}"
    echo "  Output prefix  : ${out_prefix}"
    echo "  Strategy       : Register template→subject, then apply inverse"

    tissue_dir="${folder}/tissue_classes"
    subject_mask="${brain_out}/${date_folder}_subjectMask.nii.gz"
    if [[ -d "${tissue_dir}" ]]; then
        build_subject_mask "${tissue_dir}" "${subject_mask}" || subject_mask=""
    else
        subject_mask=""
        echo "    tissue_classes not found in ${folder}; running without subject mask."
    fi

    # Apply masks to images before registration
    echo "  Applying masks to images before registration..."
    
    # Create masked template (moving) image
    template_masked="${brain_out}/${date_folder}_template_masked.nii.gz"
    if [[ -f "${TEMPLATE_MASK}" ]]; then
        ImageMath 3 "${template_masked}" m "${TEMPLATE_IMAGE}" "${TEMPLATE_MASK}"
        echo "    Masked template image: ${template_masked}"
        template_for_reg="${template_masked}"
    else
        echo "    Warning: Template mask not found, using unmasked template"
        template_for_reg="${TEMPLATE_IMAGE}"
    fi
    
    # Create masked subject (fixed) image
    subject_masked="${brain_out}/${date_folder}_subject_masked.nii.gz"
    if [[ -n "${subject_mask}" && -f "${subject_mask}" ]]; then
        ImageMath 3 "${subject_masked}" m "${moving_image}" "${subject_mask}"
        echo "    Masked subject image: ${subject_masked}"
        subject_for_reg="${subject_masked}"
    else
        echo "    Warning: Subject mask not found, using unmasked subject"
        subject_for_reg="${moving_image}"
    fi

    # Register template (moving) to subject (fixed)
    # This produces transforms: template → subject
    # Note: Using masked images, so no -x flag needed
    antsRegistrationSyN.sh \
        -d 3 \
        -f "${subject_for_reg}" \
        -m "${template_for_reg}" \
        -o "${out_prefix}" \
        -t "${ANTS_TRANSFORM}" \
        -n "${ANTS_THREADS}" \
        -p d \
        -r 4

    warp_field="${out_prefix}1Warp.nii.gz"
    affine_mat="${out_prefix}0GenericAffine.mat"

    if [[ ! -f "${warp_field}" || ! -f "${affine_mat}" ]]; then
        echo "Registration for ${brain} did not produce the expected transforms." >&2
        continue
    fi

    echo "  Registration complete. Applying inverse transforms to bring subject→MNI..."

    # Apply inverse transforms to bring subject data into MNI space
    # Forward transforms: template→subject = affine then warp
    # Inverse transforms: subject→template = inverse(warp) then inverse(affine)
    # Note: ANTs applies transforms in reverse order of listing
    # So we list: [affine,1] then [warp,1] to apply inverse(warp) first, then inverse(affine)
    declare -a map_suffixes=("R1" "R2s_OLS" "MTsat" "A")
    for suffix in "${map_suffixes[@]}"; do
        map_file="$(find_first_map "${folder}" "${suffix}")"
        if [[ -z "${map_file}" ]]; then
            echo "    Skipping ${suffix} (file not found in ${folder})"
            continue
        fi
        out_warped="${brain_out}/${date_folder}_MNI_${suffix}.nii.gz"
        antsApplyTransforms \
            -d 3 \
            -i "${map_file}" \
            -r "${TEMPLATE_IMAGE}" \
            -o "${out_warped}" \
            -t "[${affine_mat},1]" \
            -t "[${warp_field},1]" \
            --interpolation Linear \
            --float
        echo "    Wrote ${out_warped}"
    done

    echo -e "${brain}\t${date_folder}\t${day_value}\t${fix_label}\t${moving_image}\t${out_prefix}" >> "${metadata_file}"
done

echo
echo "Registration complete. Metadata: ${metadata_file}"

