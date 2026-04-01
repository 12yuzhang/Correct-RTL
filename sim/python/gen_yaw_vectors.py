#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate full-frame stimuli and fixed-point yaw/homography golden vectors."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np

from gen_rot2d_vectors import (
    IMG_H,
    IMG_W,
    LINEBUF_LINES,
    PIX_W,
    U16_MAX,
    build_cases,
    write_mask_hex,
    write_u16_hex,
)

IMG_PIX = IMG_W * IMG_H
COEFF_FRAC = 24
COORD_FRAC = 12
WEIGHT_FRAC = 12

FX = 1200.0
FY = 1200.0
CX = 639.5
CY = 511.5
LEFT_YAW_DEG = 2.0
RIGHT_YAW_DEG = -2.0

DATA_DIR = Path(__file__).resolve().parents[1] / "data_yaw"
TEST_ROOT = DATA_DIR / "tests"
REPORT_JSON = DATA_DIR / "yaw_golden_report.json"
MANIFEST_JSON = DATA_DIR / "yaw_test_manifest.json"

ROOT_STIM = DATA_DIR / "stimulus_frame.mem"
ROOT_GOLD_LEFT = DATA_DIR / "golden_left.mem"
ROOT_GOLD_RIGHT = DATA_DIR / "golden_right.mem"
ROOT_MASK_LEFT = DATA_DIR / "mask_left.mem"
ROOT_MASK_RIGHT = DATA_DIR / "mask_right.mem"


def build_hinv(theta_deg: float) -> np.ndarray:
    theta = math.radians(theta_deg)
    cos_v = math.cos(theta)
    sin_v = math.sin(theta)

    k = np.array(
        [[FX, 0.0, CX], [0.0, FY, CY], [0.0, 0.0, 1.0]],
        dtype=np.float64,
    )
    k_inv = np.linalg.inv(k)
    r_y = np.array(
        [[cos_v, 0.0, sin_v], [0.0, 1.0, 0.0], [-sin_v, 0.0, cos_v]],
        dtype=np.float64,
    )
    return k @ r_y @ k_inv


def matrix_to_fixed_dict(mat: np.ndarray) -> Dict[str, int]:
    return {
        "h11_qcoef": int(round(mat[0, 0] * (1 << COEFF_FRAC))),
        "h12_qcoef": int(round(mat[0, 1] * (1 << COEFF_FRAC))),
        "h13_qcoef": int(round(mat[0, 2] * (1 << COEFF_FRAC))),
        "h21_qcoef": int(round(mat[1, 0] * (1 << COEFF_FRAC))),
        "h22_qcoef": int(round(mat[1, 1] * (1 << COEFF_FRAC))),
        "h23_qcoef": int(round(mat[1, 2] * (1 << COEFF_FRAC))),
        "h31_qcoef": int(round(mat[2, 0] * (1 << COEFF_FRAC))),
        "h32_qcoef": int(round(mat[2, 1] * (1 << COEFF_FRAC))),
        "h33_qcoef": int(round(mat[2, 2] * (1 << COEFF_FRAC))),
    }


def fixed_div_round(num: np.ndarray, den: np.ndarray) -> np.ndarray:
    quot = np.zeros_like(num, dtype=np.int64)
    nz = den != 0
    if not np.any(nz):
        return quot

    num_v = num[nz].astype(np.int64)
    den_v = den[nz].astype(np.int64)
    sign = (num_v < 0) ^ (den_v < 0)
    num_abs = np.abs(num_v)
    den_abs = np.abs(den_v)
    quot_abs = ((num_abs << COORD_FRAC) + (den_abs >> 1)) // den_abs
    quot_v = quot_abs.astype(np.int64)
    quot_v[sign] = -quot_v[sign]
    quot[nz] = quot_v
    return quot


def bilinear_fixed_model(img: np.ndarray, coeffs: Dict[str, int]) -> Tuple[np.ndarray, np.ndarray, Dict[str, float]]:
    img_i64 = img.astype(np.int64)
    out = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    mask = np.zeros((IMG_H, IMG_W), dtype=np.uint8)

    one_q = 1 << WEIGHT_FRAC
    x_valid_limit = (IMG_W - 1) << COORD_FRAC
    y_valid_limit = (IMG_H - 1) << COORD_FRAC
    xo = np.arange(IMG_W, dtype=np.int64)

    h11 = int(coeffs["h11_qcoef"])
    h12 = int(coeffs["h12_qcoef"])
    h13 = int(coeffs["h13_qcoef"])
    h21 = int(coeffs["h21_qcoef"])
    h22 = int(coeffs["h22_qcoef"])
    h23 = int(coeffs["h23_qcoef"])
    h31 = int(coeffs["h31_qcoef"])
    h32 = int(coeffs["h32_qcoef"])
    h33 = int(coeffs["h33_qcoef"])

    w_min = 10**18
    w_max = -10**18

    for yo in range(IMG_H):
        u_q = h11 * xo + h12 * yo + h13
        v_q = h21 * xo + h22 * yo + h23
        w_q = h31 * xo + h32 * yo + h33

        w_min = min(w_min, int(w_q.min()))
        w_max = max(w_max, int(w_q.max()))

        x_q = fixed_div_round(u_q, w_q)
        y_q = fixed_div_round(v_q, w_q)

        row_valid = (
            (w_q > 0)
            & (x_q >= 0)
            & (y_q >= 0)
            & (x_q < x_valid_limit)
            & (y_q < y_valid_limit)
        )
        if not np.any(row_valid):
            continue

        x_sel = x_q[row_valid]
        y_sel = y_q[row_valid]
        xi = x_sel >> COORD_FRAC
        yi = y_sel >> COORD_FRAC
        dx = x_sel & ((1 << COORD_FRAC) - 1)
        dy = y_sel & ((1 << COORD_FRAC) - 1)

        p00 = img_i64[yi, xi]
        p10 = img_i64[yi, xi + 1]
        p01 = img_i64[yi + 1, xi]
        p11 = img_i64[yi + 1, xi + 1]

        wx0 = one_q - dx
        wy0 = one_q - dy
        w00 = wx0 * wy0
        w10 = dx * wy0
        w01 = wx0 * dy
        w11 = dx * dy

        acc = p00 * w00 + p10 * w10 + p01 * w01 + p11 * w11
        pix = (acc + (1 << (2 * WEIGHT_FRAC - 1))) >> (2 * WEIGHT_FRAC)

        out[yo, row_valid] = np.clip(pix, 0, U16_MAX).astype(np.uint16)
        mask[yo, row_valid] = 1

    return out, mask, {"w_min_qcoef": int(w_min), "w_max_qcoef": int(w_max)}


def bilinear_float_model(img: np.ndarray, h_inv: np.ndarray) -> Tuple[np.ndarray, np.ndarray]:
    img_f = img.astype(np.float64)
    out = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    mask = np.zeros((IMG_H, IMG_W), dtype=np.uint8)

    xo = np.arange(IMG_W, dtype=np.float64)

    for yo in range(IMG_H):
        u = h_inv[0, 0] * xo + h_inv[0, 1] * yo + h_inv[0, 2]
        v = h_inv[1, 0] * xo + h_inv[1, 1] * yo + h_inv[1, 2]
        w = h_inv[2, 0] * xo + h_inv[2, 1] * yo + h_inv[2, 2]
        x = u / w
        y = v / w

        row_valid = (w > 0.0) & (x >= 0.0) & (y >= 0.0) & (x < (IMG_W - 1)) & (y < (IMG_H - 1))
        if not np.any(row_valid):
            continue

        x_v = x[row_valid]
        y_v = y[row_valid]
        xi = np.floor(x_v).astype(np.int32)
        yi = np.floor(y_v).astype(np.int32)
        dx = x_v - xi
        dy = y_v - yi

        p00 = img_f[yi, xi]
        p10 = img_f[yi, xi + 1]
        p01 = img_f[yi + 1, xi]
        p11 = img_f[yi + 1, xi + 1]

        pix = (
            p00 * (1.0 - dx) * (1.0 - dy)
            + p10 * dx * (1.0 - dy)
            + p01 * (1.0 - dx) * dy
            + p11 * dx * dy
        )

        out[yo, row_valid] = np.clip(np.floor(pix + 0.5), 0, U16_MAX).astype(np.uint16)
        mask[yo, row_valid] = 1

    return out, mask


def compare_models(fixed: np.ndarray, flt: np.ndarray, mask: np.ndarray) -> Dict[str, float]:
    valid = mask.astype(bool)
    diff = np.abs(fixed.astype(np.int32) - flt.astype(np.int32))
    if not np.any(valid):
        return {
            "valid_pixels": 0,
            "max_abs_err": 0,
            "mean_abs_err": 0.0,
            "err_le_1": 0,
            "err_gt_1": 0,
        }
    valid_diff = diff[valid]
    return {
        "valid_pixels": int(valid.sum()),
        "max_abs_err": int(valid_diff.max()),
        "mean_abs_err": float(valid_diff.mean()),
        "err_le_1": int((valid_diff <= 1).sum()),
        "err_gt_1": int((valid_diff > 1).sum()),
    }


def emit_case(case, img: np.ndarray, left_coeffs: Dict[str, int], right_coeffs: Dict[str, int], left_h_inv: np.ndarray, right_h_inv: np.ndarray) -> Dict[str, object]:
    case_dir = TEST_ROOT / case.name
    case_dir.mkdir(parents=True, exist_ok=True)

    left_fixed, left_mask, left_w_stats = bilinear_fixed_model(img, left_coeffs)
    right_fixed, right_mask, right_w_stats = bilinear_fixed_model(img, right_coeffs)
    left_float, left_float_mask = bilinear_float_model(img, left_h_inv)
    right_float, right_float_mask = bilinear_float_model(img, right_h_inv)

    write_u16_hex(case_dir / "stimulus_frame.mem", img)
    write_u16_hex(case_dir / "golden_left.mem", left_fixed)
    write_u16_hex(case_dir / "golden_right.mem", right_fixed)
    write_mask_hex(case_dir / "mask_left.mem", left_mask)
    write_mask_hex(case_dir / "mask_right.mem", right_mask)

    return {
        "name": case.name,
        "desc": case.desc,
        "coverage_items": list(case.coverage_items),
        "dir": str(case_dir.relative_to(DATA_DIR).as_posix()),
        "input_stats": {
            "min": int(img.min()),
            "max": int(img.max()),
            "mean": float(img.mean()),
        },
        "left_vs_float": compare_models(left_fixed, left_float, left_mask),
        "right_vs_float": compare_models(right_fixed, right_float, right_mask),
        "mask_diffs": {
            "left": int(np.count_nonzero(left_mask ^ left_float_mask)),
            "right": int(np.count_nonzero(right_mask ^ right_float_mask)),
        },
        "w_stats": {
            "left": left_w_stats,
            "right": right_w_stats,
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only-case", default="", help="Generate only one case by exact name.")
    args = parser.parse_args()

    DATA_DIR.mkdir(parents=True, exist_ok=True)
    TEST_ROOT.mkdir(parents=True, exist_ok=True)

    left_h_inv = build_hinv(LEFT_YAW_DEG)
    right_h_inv = build_hinv(RIGHT_YAW_DEG)
    left_coeffs = matrix_to_fixed_dict(left_h_inv)
    right_coeffs = matrix_to_fixed_dict(right_h_inv)

    all_cases = build_cases()
    selected = [c for c in all_cases if (not args.only_case or c.name == args.only_case)]
    if not selected:
        raise SystemExit(f"[yaw] no case matched --only-case={args.only_case!r}")

    case_reports: List[Dict[str, object]] = []

    for case in selected:
        img = case.gen()
        assert img.shape == (IMG_H, IMG_W)
        case_reports.append(emit_case(case, img, left_coeffs, right_coeffs, left_h_inv, right_h_inv))
        print(f"[yaw] generated case: {case.name}")

    ref_case_dir = TEST_ROOT / "REF_mixed_composite"
    if ref_case_dir.exists():
        ROOT_STIM.write_text((ref_case_dir / "stimulus_frame.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_GOLD_LEFT.write_text((ref_case_dir / "golden_left.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_GOLD_RIGHT.write_text((ref_case_dir / "golden_right.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_MASK_LEFT.write_text((ref_case_dir / "mask_left.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_MASK_RIGHT.write_text((ref_case_dir / "mask_right.mem").read_text(encoding="ascii"), encoding="ascii")

    overall_worst = {"case": "", "channel": "", "max_abs_err": -1}
    for item in case_reports:
        for channel_name in ("left_vs_float", "right_vs_float"):
            if item[channel_name]["max_abs_err"] > overall_worst["max_abs_err"]:
                overall_worst = {
                    "case": item["name"],
                    "channel": channel_name,
                    "max_abs_err": item[channel_name]["max_abs_err"],
                }

    manifest = {
        "image": {
            "pix_w": PIX_W,
            "img_w": IMG_W,
            "img_h": IMG_H,
            "linebuf_lines": LINEBUF_LINES,
        },
        "engineering_assumptions": {
            "model": "H_inv = K * R_y(theta) * K^-1",
            "fx": FX,
            "fy": FY,
            "cx": CX,
            "cy": CY,
            "left_yaw_deg": LEFT_YAW_DEG,
            "right_yaw_deg": RIGHT_YAW_DEG,
            "translation": "not modeled",
            "distortion": "not modeled",
            "baseline_parallax": "not modeled",
        },
        "fixed_constants": {
            "coeff_frac": COEFF_FRAC,
            "coord_frac": COORD_FRAC,
            "weight_frac": WEIGHT_FRAC,
            "left_h_inv_float": left_h_inv.tolist(),
            "right_h_inv_float": right_h_inv.tolist(),
            "left_h_inv_qcoef": left_coeffs,
            "right_h_inv_qcoef": right_coeffs,
        },
        "cases": [
            {
                "name": c.name,
                "desc": c.desc,
                "coverage_items": list(c.coverage_items),
                "dir": f"tests/{c.name}",
                "files": {
                    "stimulus": "stimulus_frame.mem",
                    "golden_left": "golden_left.mem",
                    "golden_right": "golden_right.mem",
                    "mask_left": "mask_left.mem",
                    "mask_right": "mask_right.mem",
                },
            }
            for c in all_cases
        ],
        "continuous_suite": {
            "name": "E20_E24_continuous_stream",
            "coverage_items": [20, 21, 22, 23, 24],
            "source_case": "REF_mixed_composite",
            "frame_count": 4,
            "gap_policy": "no_intentional_gaps_when_in_ready",
        },
    }

    report = {
        "generator": "gen_yaw_vectors.py",
        "overall_worst_fixed_vs_float": overall_worst,
        "reports": case_reports,
    }

    with MANIFEST_JSON.open("w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    with REPORT_JSON.open("w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)

    print(f"[yaw] wrote manifest: {MANIFEST_JSON}")
    print(f"[yaw] wrote report  : {REPORT_JSON}")


if __name__ == "__main__":
    main()
