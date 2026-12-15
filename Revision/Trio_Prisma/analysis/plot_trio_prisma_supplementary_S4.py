#!/usr/bin/env python3
"""Generate Supplementary Figure S4 (Trio vs Prisma scanner-platform check)."""

from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
import nibabel as nib
import numpy as np
import pandas as pd
import scipy.io as sio
from matplotlib.gridspec import GridSpec
from matplotlib.patches import Rectangle
from scipy import stats

CONTRASTS = ["MTsat", "R1", "R2star", "PD"]
TISSUES = ["cGM", "dGM", "WM"]
TRIO_COLOR = (0.20, 0.45, 0.75)
PRISMA_COLOR = (0.85, 0.33, 0.10)
FONT_SIZE = 18
SMALL_FONT_SIZE = 14
DIFF_PERCENT_LIMIT = 20.0


def load_nii(path: Path) -> np.ndarray:
    return np.asanyarray(nib.load(str(path)).dataobj, dtype=np.float64)


def pick_brain_slice(mask: np.ndarray, axis: int = 2) -> int:
    counts = mask.sum(axis=tuple(i for i in range(3) if i != axis))
    return int(np.argmax(counts))


def extract_slice(vol: np.ndarray, axis: int, idx: int) -> np.ndarray:
    if axis == 0:
        sl = vol[idx, :, :]
    elif axis == 1:
        sl = vol[:, idx, :]
    else:
        sl = vol[:, :, idx]
    return np.rot90(sl)


def symmetric_median_pct(trio_med: float, prisma_med: float) -> float:
    denom = np.mean([trio_med, prisma_med])
    if denom == 0 or not np.isfinite(denom):
        return np.nan
    return 100.0 * (prisma_med - trio_med) / denom


def symmetric_percent_difference(trio: np.ndarray, prisma: np.ndarray) -> np.ndarray:
    denom = np.nanmean(np.stack([trio, prisma]), axis=0)
    out = np.full_like(trio, np.nan, dtype=np.float64)
    valid = np.isfinite(denom) & (denom != 0)
    out[valid] = 100.0 * (prisma[valid] - trio[valid]) / denom[valid]
    return out


def load_voxel_data(mat_path: Path) -> dict[str, np.ndarray]:
    mat = sio.loadmat(str(mat_path), squeeze_me=True, struct_as_record=False)
    vd = mat["voxel_data"]
    return {name: np.asarray(getattr(vd, name)).ravel() for name in vd._fieldnames}


def load_tissue_masks(tc_dir: Path, ref_shape: tuple[int, ...], threshold: float = 0.5) -> dict[str, np.ndarray]:
    prefixes = {"cGM": "c1", "WM": "c2", "dGM": "c3"}
    masks: dict[str, np.ndarray] = {}
    for tissue, prefix in prefixes.items():
        matches = sorted(tc_dir.glob(f"{prefix}*.nii*"))
        if not matches:
            raise FileNotFoundError(f"Missing tissue map {prefix} in {tc_dir}")
        vol = load_nii(matches[0]) >= threshold
        if vol.shape != ref_shape:
            raise ValueError(f"Mask shape {vol.shape} != reference {ref_shape}")
        masks[tissue] = vol
    return masks


def add_median_pct_diff(stats: pd.DataFrame) -> pd.DataFrame:
    stats = stats.drop(columns=[c for c in stats.columns if c.startswith("MedianPctDiff")], errors="ignore")
    rows = []
    for contrast in CONTRASTS:
        for tissue in TISSUES:
            trio = stats.loc[(stats.Scanner == "Trio") & (stats.Contrast == contrast) & (stats.Tissue == tissue), "Median"]
            prisma = stats.loc[(stats.Scanner == "Prisma") & (stats.Contrast == contrast) & (stats.Tissue == tissue), "Median"]
            pct = np.nan
            if len(trio) == 1 and len(prisma) == 1:
                pct = symmetric_median_pct(float(trio.iloc[0]), float(prisma.iloc[0]))
            rows.append({"Contrast": contrast, "Tissue": tissue, "MedianPctDiff": pct})
    summary = pd.DataFrame(rows)
    return stats.merge(summary, on=["Contrast", "Tissue"], how="left")


def plot_violin(ax, values: np.ndarray, x: float, color: tuple[float, float, float], width: float = 0.18):
    values = values[np.isfinite(values)]
    if values.size == 0:
        return
    if values.size == 1 or np.unique(values).size == 1:
        ax.plot(x, values[0], "o", color=color, markerfacecolor=color, markersize=4)
        return
    kde = stats.gaussian_kde(values)
    y = np.linspace(values.min(), values.max(), 200)
    dens = kde(y)
    dens = dens / dens.max() * width
    ax.fill_betweenx(y, x - dens, x + dens, color=color, alpha=0.45, linewidth=0)
    q25, q75 = np.percentile(values, [25, 75])
    ax.plot([x, x], [q25, q75], color="k", linewidth=1.5)
    ax.plot(x, np.median(values), "ko", markerfacecolor="w", markersize=4)


def blue_white_red_cmap():
    n = 256
    half = n // 2
    r = np.concatenate([np.linspace(0, 1, half), np.ones(n - half)])
    g = np.concatenate([np.linspace(0, 1, half), np.linspace(1, 0, n - half)])
    b = np.concatenate([np.ones(half), np.linspace(1, 0, n - half)])
    from matplotlib.colors import ListedColormap

    return ListedColormap(np.column_stack([r, g, b]))


def add_panel_background(fig: plt.Figure, xy: tuple[float, float], width: float, height: float, color: str) -> None:
    fig.add_artist(
        Rectangle(
            xy,
            width,
            height,
            transform=fig.transFigure,
            facecolor=color,
            edgecolor="none",
            zorder=-10,
        )
    )


def resolve_map(scan_dir: Path, contrast: str) -> Path:
  patterns = {
      "MTsat": "*MTsat_in_mean_space.nii*",
      "R1": "*R1_in_mean_space.nii*",
      "R2star": "*R2star_in_mean_space.nii*",
      "PD": "*PD_in_mean_space.nii*",
  }
  matches = sorted(scan_dir.glob(patterns[contrast]))
  if not matches:
      raise FileNotFoundError(f"No map for {contrast} in {scan_dir}")
  return matches[0]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path(__file__).resolve().parent / "trio_prisma_comparison",
    )
    args = parser.parse_args()
    out_dir = args.out_dir
    trio_dir = out_dir / "trio"
    prisma_dir = out_dir / "prisma"
    tc_dir = out_dir / "tissue_classes"
    mat_path = out_dir / "trio_prisma_voxel_data.mat"
    stats_path = out_dir / "trio_prisma_tissue_stats.csv"

    stats = pd.read_csv(stats_path)
    stats = add_median_pct_diff(stats)
    stats.to_csv(out_dir / "trio_prisma_tissue_stats.csv", index=False)

    voxel_data = load_voxel_data(mat_path)
    ref = load_nii(resolve_map(trio_dir, "MTsat"))
    masks = load_tissue_masks(tc_dir, ref.shape)
    brain_mask = masks["cGM"] | masks["dGM"] | masks["WM"]
    slice_idx = pick_brain_slice(brain_mask, axis=2)
    gray_cmap = plt.get_cmap("gray").copy()
    gray_cmap.set_bad("black")
    diff_cmap = blue_white_red_cmap()
    diff_cmap.set_bad("black")

    fig = plt.figure(figsize=(19, 11), facecolor="white")
    add_panel_background(fig, (0.015, 0.05), 0.49, 0.91, "black")
    add_panel_background(fig, (0.515, 0.05), 0.47, 0.91, "#f2f2f2")
    outer = GridSpec(1, 2, figure=fig, width_ratios=[1.18, 1.0], wspace=0.13)

    qual = outer[0].subgridspec(len(CONTRASTS), 3, wspace=0.05, hspace=0.10)
    fig.text(0.03, 0.955, "A  Registered MPM maps (mean-template space)", fontsize=FONT_SIZE, va="top", color="white", fontweight="bold")
    col_titles = ["Trio", "Prisma", "Δ (%)"]
    shared_diff_im = None

    for r, contrast in enumerate(CONTRASTS):
        trio_vol = load_nii(resolve_map(trio_dir, contrast))
        prisma_vol = load_nii(resolve_map(prisma_dir, contrast))
        diff_vol = symmetric_percent_difference(trio_vol, prisma_vol)
        trio_sl = extract_slice(trio_vol, 2, slice_idx)
        prisma_sl = extract_slice(prisma_vol, 2, slice_idx)
        diff_sl = extract_slice(diff_vol, 2, slice_idx)
        mask_sl = extract_slice(brain_mask, 2, slice_idx)
        trio_sl = np.where(mask_sl, trio_sl, np.nan)
        prisma_sl = np.where(mask_sl, prisma_sl, np.nan)
        diff_sl = np.where(mask_sl, diff_sl, np.nan)
        pair = np.concatenate([trio_sl[np.isfinite(trio_sl)], prisma_sl[np.isfinite(prisma_sl)]])
        vmin, vmax = np.percentile(pair, [2, 98]) if pair.size else (0, 1)

        gray_im = None
        diff_im = None
        for c in range(3):
            ax = fig.add_subplot(qual[r, c])
            ax.set_facecolor("black")
            if c == 2:
                im = ax.imshow(
                    diff_sl,
                    cmap=diff_cmap,
                    vmin=-DIFF_PERCENT_LIMIT,
                    vmax=DIFF_PERCENT_LIMIT,
                )
                diff_im = im
                shared_diff_im = im
            else:
                img = trio_sl if c == 0 else prisma_sl
                im = ax.imshow(img, cmap=gray_cmap, vmin=vmin, vmax=vmax)
                gray_im = im
            ax.axis("off")
            if r == 0:
                ax.set_title(col_titles[c], fontsize=FONT_SIZE, color="white")
            if c == 0:
                ax.text(
                    -0.08,
                    0.5,
                    contrast,
                    transform=ax.transAxes,
                    rotation=90,
                    ha="center",
                    va="center",
                    color="white",
                    fontsize=FONT_SIZE,
                    fontweight="bold",
                )
        if gray_im is not None:
            cbar = fig.colorbar(gray_im, ax=fig.axes[-2], fraction=0.046, pad=0.02)
            cbar.ax.tick_params(labelsize=SMALL_FONT_SIZE - 2, colors="white")
            cbar.outline.set_edgecolor("white")
    if shared_diff_im is not None:
        diff_cax = fig.add_axes([0.492, 0.18, 0.010, 0.62])
        cbar = fig.colorbar(
            shared_diff_im,
            cax=diff_cax,
            ticks=[-DIFF_PERCENT_LIMIT, 0, DIFF_PERCENT_LIMIT],
        )
        cbar.ax.tick_params(labelsize=SMALL_FONT_SIZE, colors="white")
        cbar.outline.set_edgecolor("white")

    violins = outer[1].subgridspec(2, 2, wspace=0.28, hspace=0.38)
    fig.text(0.53, 0.955, "B  Tissue-wise distributions and symmetric median difference", fontsize=FONT_SIZE, va="top", color="black", fontweight="bold")

    for i, contrast in enumerate(CONTRASTS):
        ax = fig.add_subplot(violins[i // 2, i % 2])
        offsets = (-0.12, 0.12)
        for ti, tissue in enumerate(TISSUES):
            for si, scanner in enumerate(["Trio", "Prisma"]):
                key = f"{scanner}_{contrast}_{tissue}"
                vals = voxel_data[key]
                if vals.size > 8000:
                    vals = np.random.default_rng(0).choice(vals, 8000, replace=False)
                plot_violin(ax, vals, ti + 1 + offsets[si], TRIO_COLOR if si == 0 else PRISMA_COLOR)
        for tissue in TISSUES:
            pct = stats.loc[(stats.Contrast == contrast) & (stats.Tissue == tissue), "MedianPctDiff"].iloc[0]
            if np.isfinite(pct):
                xpos = TISSUES.index(tissue) + 1
                ax.text(
                    xpos,
                    0.97,
                    f"{pct:+.1f}%",
                    transform=ax.get_xaxis_transform(),
                    ha="center",
                    va="top",
                    fontsize=SMALL_FONT_SIZE,
                    fontweight="bold",
                    color=(0.1, 0.1, 0.1),
                    bbox={"facecolor": "white", "edgecolor": "0.8", "boxstyle": "round,pad=0.15", "alpha": 0.85},
                )
        ax.set_xticks(range(1, len(TISSUES) + 1))
        ax.set_xticklabels(TISSUES, fontsize=SMALL_FONT_SIZE)
        ax.set_title(contrast, fontsize=FONT_SIZE)
        ax.grid(True, alpha=0.3)
        ax.tick_params(axis="both", labelsize=SMALL_FONT_SIZE)
        if i == 0:
            ax.legend(
                handles=[
                    plt.Line2D([0], [0], color=TRIO_COLOR, lw=6, alpha=0.45),
                    plt.Line2D([0], [0], color=PRISMA_COLOR, lw=6, alpha=0.45),
                ],
                labels=["Trio", "Prisma"],
                loc="lower left",
                frameon=False,
                fontsize=SMALL_FONT_SIZE,
            )
        if i % 2 == 0:
            ax.set_ylabel("Map value", fontsize=FONT_SIZE)

    fig.suptitle("Same-subject Siemens Trio vs Prisma MPM scanner-platform check", fontsize=FONT_SIZE, y=0.99)
    svg_path = out_dir / "trio_prisma_supplementary_S4.svg"
    png_path = out_dir / "trio_prisma_supplementary_S4.png"
    fig.savefig(svg_path, format="svg", bbox_inches="tight")
    fig.savefig(png_path, dpi=300, bbox_inches="tight")
    plt.close(fig)
    print(f"Wrote {svg_path}")
    print(f"Wrote {png_path}")


if __name__ == "__main__":
    main()
