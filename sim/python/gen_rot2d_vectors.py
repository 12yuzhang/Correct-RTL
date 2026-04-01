#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate full-frame stimuli and fixed-point golden vectors for rot2d_top.

Coverage goals:
- A01..A05: base functional patterns.
- B06..B12: border and coordinate alignment patterns.
- C13..C16: high-frequency / detail patterns.
- D17..D19: random patterns and error-distribution basis.
- E20..E24: exercised in TB as continuous multi-frame using mixed pattern.

All generated files are 1280x1024 full-frame vectors.
"""

from __future__ import annotations

import argparse
import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Dict, List, Tuple

import numpy as np

PIX_W = 16
IMG_W = 1280
IMG_H = 1024
IMG_PIX = IMG_W * IMG_H

ANGLE_DEG = 2.0
LINEBUF_LINES = 64

COEFF_FRAC = 16
COORD_FRAC = 12
COORD_ACC_FRAC = 16
WEIGHT_FRAC = 12

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
TEST_ROOT = DATA_DIR / "tests"
REPORT_JSON = DATA_DIR / "rot2d_golden_report.json"
MANIFEST_JSON = DATA_DIR / "test_manifest.json"

ROOT_STIM = DATA_DIR / "stimulus_frame.mem"
ROOT_GOLD_POS = DATA_DIR / "golden_p2deg.mem"
ROOT_GOLD_NEG = DATA_DIR / "golden_n2deg.mem"
ROOT_MASK_POS = DATA_DIR / "mask_p2deg.mem"
ROOT_MASK_NEG = DATA_DIR / "mask_n2deg.mem"

LEGACY_INPUT = DATA_DIR / "rot_input_u16.mem"
LEGACY_GOLD_POS = DATA_DIR / "rot_pos2_golden_u16.mem"
LEGACY_GOLD_NEG = DATA_DIR / "rot_neg2_golden_u16.mem"
LEGACY_MASK_POS = DATA_DIR / "rot_pos2_mask.mem"
LEGACY_MASK_NEG = DATA_DIR / "rot_neg2_mask.mem"

COS_Q4_16 = int(round(math.cos(math.radians(ANGLE_DEG)) * (1 << COEFF_FRAC)))
SIN_Q4_16 = int(round(math.sin(math.radians(ANGLE_DEG)) * (1 << COEFF_FRAC)))
CX_Q12_12 = int(round(639.5 * (1 << COORD_FRAC)))
CY_Q12_12 = int(round(511.5 * (1 << COORD_FRAC)))
CX_Q12_16 = CX_Q12_12 << (COORD_ACC_FRAC - COORD_FRAC)
CY_Q12_16 = CY_Q12_12 << (COORD_ACC_FRAC - COORD_FRAC)

U16_MAX = (1 << PIX_W) - 1


@dataclass(frozen=True)
class CaseDef:
    name: str
    desc: str
    coverage_items: Tuple[int, ...]
    gen: Callable[[], np.ndarray]


def write_u16_hex(path: Path, arr: np.ndarray) -> None:
    flat = arr.reshape(-1)
    tmp_path = path.with_suffix(path.suffix + ".tmp")
    with tmp_path.open("w", encoding="ascii") as f:
        for value in flat:
            f.write(f"{int(value) & 0xFFFF:04x}\n")
    tmp_path.replace(path)


def write_mask_hex(path: Path, arr: np.ndarray) -> None:
    flat = arr.reshape(-1)
    tmp_path = path.with_suffix(path.suffix + ".tmp")
    with tmp_path.open("w", encoding="ascii") as f:
        for value in flat:
            f.write(f"{int(value) & 0x1:x}\n")
    tmp_path.replace(path)


def build_mixed_input() -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    y = np.arange(IMG_H, dtype=np.int32)[:, None]

    grad_h = x * 24000 // max(1, IMG_W - 1)
    grad_v = y * 22000 // max(1, IMG_H - 1)
    checker = (((x // 16 + y // 16) & 1) * 7000).astype(np.int32)
    img = grad_h + grad_v + checker

    diag_main = np.abs(y - (x * (IMG_H - 1) // max(1, IMG_W - 1))) <= 1
    diag_anti = np.abs((y + (x * (IMG_H - 1) // max(1, IMG_W - 1))) - (IMG_H - 1)) <= 1
    img[diag_main] = 65535
    img[diag_anti] = np.maximum(img[diag_anti], 52000)

    img[:, IMG_W // 2 - 1 : IMG_W // 2 + 2] = 48000
    img[IMG_H // 2 - 1 : IMG_H // 2 + 2, :] = 50000

    rectangles = [
        (80, 120, 160, 220, 61000),
        (220, 780, 170, 260, 9000),
        (420, 300, 260, 340, 42000),
        (640, 920, 180, 180, 30000),
        (760, 120, 210, 480, 56000),
        (860, 1010, 120, 180, 14000),
    ]
    for top, left, height, width, value in rectangles:
        img[top : top + height, left : left + width] = value

    hotspot_specs = [
        (64, 64, 65535),
        (128, 960, 62000),
        (320, 540, 64000),
        (512, 640, 65535),
        (700, 1100, 60000),
        (900, 200, 58000),
        (980, 1230, 65535),
    ]
    for cy, cx, value in hotspot_specs:
        img[max(0, cy - 1) : min(IMG_H, cy + 2), max(0, cx - 1) : min(IMG_W, cx + 2)] = value

    cold_spots = [
        (160, 320, 1000),
        (560, 880, 2000),
        (840, 520, 3000),
    ]
    for cy, cx, value in cold_spots:
        img[max(0, cy - 2) : min(IMG_H, cy + 3), max(0, cx - 2) : min(IMG_W, cx + 3)] = value

    return np.clip(img, 0, U16_MAX).astype(np.uint16)


def gen_zero() -> np.ndarray:
    return np.zeros((IMG_H, IMG_W), dtype=np.uint16)


def gen_const(value: int) -> np.ndarray:
    return np.full((IMG_H, IMG_W), value & U16_MAX, dtype=np.uint16)


def gen_grad_h() -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    img = x * U16_MAX // max(1, IMG_W - 1)
    return np.repeat(img.astype(np.uint16), IMG_H, axis=0)


def gen_grad_v() -> np.ndarray:
    y = np.arange(IMG_H, dtype=np.int32)[:, None]
    img = y * U16_MAX // max(1, IMG_H - 1)
    return np.repeat(img.astype(np.uint16), IMG_W, axis=1)


def gen_ramp_2d() -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    y = np.arange(IMG_H, dtype=np.int32)[:, None]
    img = (x * 11 + y * 17) % (U16_MAX + 1)
    return img.astype(np.uint16)


def gen_corner_hotspots() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[0, 0] = U16_MAX
    img[0, IMG_W - 1] = U16_MAX
    img[IMG_H - 1, 0] = U16_MAX
    img[IMG_H - 1, IMG_W - 1] = U16_MAX
    return img


def gen_center_impulse() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[IMG_H // 2, IMG_W // 2] = U16_MAX
    return img


def gen_hline() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[IMG_H // 2, :] = U16_MAX
    return img


def gen_vline() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[:, IMG_W // 2] = U16_MAX
    return img


def gen_last_row() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[IMG_H - 1, :] = 50000
    return img


def gen_last_col() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    img[:, IMG_W - 1] = 50000
    return img


def gen_border_clamp() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.int32)
    img[0, :] = 65535
    img[IMG_H - 1, :] = 65535
    img[:, 0] = 65535
    img[:, IMG_W - 1] = 65535
    for off in range(1, 8):
        img[off, :] = max(0, 50000 - off * 4000)
        img[IMG_H - 1 - off, :] = max(0, 50000 - off * 4000)
        img[:, off] = np.maximum(img[:, off], max(0, 50000 - off * 3000))
        img[:, IMG_W - 1 - off] = np.maximum(img[:, IMG_W - 1 - off], max(0, 50000 - off * 3000))
    return np.clip(img, 0, U16_MAX).astype(np.uint16)


def gen_checkerboard(period: int) -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    y = np.arange(IMG_H, dtype=np.int32)[:, None]
    img = (((x // period + y // period) & 1) * U16_MAX).astype(np.uint16)
    return img


def gen_stripe(period: int, vertical: bool) -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    y = np.arange(IMG_H, dtype=np.int32)[:, None]
    base = x if vertical else y
    img = ((base // period) & 1) * U16_MAX
    if vertical:
        img = np.repeat(img.astype(np.uint16), IMG_H, axis=0)
    else:
        img = np.repeat(img.astype(np.uint16), IMG_W, axis=1)
    return img


def gen_sparse_grid() -> np.ndarray:
    img = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    ys = np.arange(0, IMG_H, 37)
    xs = np.arange(0, IMG_W, 53)
    for y in ys:
        for x in xs:
            img[y, x] = 60000
    return img


def gen_stress_combo() -> np.ndarray:
    x = np.arange(IMG_W, dtype=np.int32)[None, :]
    y = np.arange(IMG_H, dtype=np.int32)[:, None]

    base = ((x * 181 + y * 313) & U16_MAX).astype(np.int32) // 2
    hf_checker = (((x + y) & 1) * 12000).astype(np.int32)
    v_stripe = (((x // 2) & 1) * 7000).astype(np.int32)
    h_stripe = (((y // 3) & 1) * 5000).astype(np.int32)
    quad_bias = np.zeros((IMG_H, IMG_W), dtype=np.int32)
    quad_bias[: IMG_H // 2, : IMG_W // 2] = 3000
    quad_bias[: IMG_H // 2, IMG_W // 2 :] = 12000
    quad_bias[IMG_H // 2 :, : IMG_W // 2] = 22000
    quad_bias[IMG_H // 2 :, IMG_W // 2 :] = 32000

    img = base + hf_checker + v_stripe + h_stripe + quad_bias

    for off in range(0, 12):
        val = U16_MAX if (off & 1) == 0 else 0
        img[off, :] = val
        img[IMG_H - 1 - off, :] = val
        img[:, off] = val
        img[:, IMG_W - 1 - off] = val

    img[IMG_H // 2 - 2 : IMG_H // 2 + 3, :] = U16_MAX
    img[:, IMG_W // 2 - 2 : IMG_W // 2 + 3] = 0

    diag_main = np.abs(y - (x * (IMG_H - 1) // max(1, IMG_W - 1))) <= 1
    diag_anti = np.abs((y + (x * (IMG_H - 1) // max(1, IMG_W - 1))) - (IMG_H - 1)) <= 1
    img[diag_main] = 65535
    img[diag_anti] = 2000

    for cy in range(24, IMG_H, 79):
        for cx in range(16, IMG_W, 97):
            value = 65535 if ((cx + cy) // 7) & 1 else 800
            img[max(0, cy - 1) : min(IMG_H, cy + 2), max(0, cx - 1) : min(IMG_W, cx + 2)] = value

    img[96:224, 96:224] = 65535
    img[96:224, 256:420] = 0
    img[420:700, 880:1180] = 48000
    img[640:900, 160:420] = 1200

    return np.clip(img, 0, U16_MAX).astype(np.uint16)


def gen_random(seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    return rng.integers(0, U16_MAX + 1, size=(IMG_H, IMG_W), dtype=np.uint16)


def build_cases() -> List[CaseDef]:
    return [
        CaseDef("A01_zero", "all zeros", (1,), gen_zero),
        CaseDef("A02_const255", "all constant 255", (2,), lambda: gen_const(255)),
        CaseDef("A03_grad_h", "horizontal linear gradient", (3,), gen_grad_h),
        CaseDef("A04_grad_v", "vertical linear gradient", (4,), gen_grad_v),
        CaseDef("A05_ramp2d", "2D ramp gradient", (5,), gen_ramp_2d),
        CaseDef("B06_corner_hotspots", "4-corner impulses", (6,), gen_corner_hotspots),
        CaseDef("B07_center_impulse", "single center impulse", (7,), gen_center_impulse),
        CaseDef("B08_hline", "single horizontal bright line", (8,), gen_hline),
        CaseDef("B09_vline", "single vertical bright line", (9,), gen_vline),
        CaseDef("B10_last_row", "last row highlighted", (10,), gen_last_row),
        CaseDef("B11_last_col", "last column highlighted", (11,), gen_last_col),
        CaseDef("B12_border_clamp", "border clamp stress", (12,), gen_border_clamp),
        CaseDef("C13_checkerboard", "checkerboard pattern", (13,), lambda: gen_checkerboard(8)),
        CaseDef("C14_stripe_1px", "1-pixel period stripe", (14,), lambda: gen_stripe(1, True)),
        CaseDef("C15_stripe_2px", "2-pixel period stripe", (15,), lambda: gen_stripe(2, False)),
        CaseDef("C16_sparse_grid", "sparse impulse lattice", (16,), gen_sparse_grid),
        CaseDef("D17_random_seed11", "random image seed 11", (17,), lambda: gen_random(11)),
        CaseDef("D18_random_seed29", "random image seed 29", (18,), lambda: gen_random(29)),
        CaseDef("D19_random_seed47", "random image seed 47", (19,), lambda: gen_random(47)),
        CaseDef("S20_stress_combo", "dense edge/high-frequency stress image", (25,), gen_stress_combo),
        CaseDef("REF_mixed_composite", "mixed reference image", tuple(), build_mixed_input),
    ]


def build_channel_coeffs(rot_sign: int) -> Dict[str, int]:
    a = COS_Q4_16
    b = SIN_Q4_16 if rot_sign > 0 else -SIN_Q4_16
    d = -SIN_Q4_16 if rot_sign > 0 else SIN_Q4_16
    e = COS_Q4_16
    c = CX_Q12_16 - ((a * CX_Q12_16) >> COEFF_FRAC) - ((b * CY_Q12_16) >> COEFF_FRAC)
    f = CY_Q12_16 - ((d * CX_Q12_16) >> COEFF_FRAC) - ((e * CY_Q12_16) >> COEFF_FRAC)
    return {
        "rot_sign": rot_sign,
        "a_q4_16": a,
        "b_q4_16": b,
        "c_q12_16": c,
        "d_q4_16": d,
        "e_q4_16": e,
        "f_q12_16": f,
    }


def bilinear_fixed_model(img: np.ndarray, coeffs: Dict[str, int]) -> Tuple[np.ndarray, np.ndarray]:
    img_i64 = img.astype(np.int64)
    out = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    mask = np.zeros((IMG_H, IMG_W), dtype=np.uint8)

    x_idx = np.arange(IMG_W, dtype=np.int64)
    a = int(coeffs["a_q4_16"])
    b = int(coeffs["b_q4_16"])
    c = int(coeffs["c_q12_16"])
    d = int(coeffs["d_q4_16"])
    e = int(coeffs["e_q4_16"])
    f = int(coeffs["f_q12_16"])

    x_term_xs = a * x_idx
    x_term_ys = d * x_idx

    x_valid_limit = (IMG_W - 1) << COORD_FRAC
    y_valid_limit = (IMG_H - 1) << COORD_FRAC
    one_q = 1 << WEIGHT_FRAC

    for yo in range(IMG_H):
        xs_acc = x_term_xs + (b * yo) + c
        ys_acc = x_term_ys + (e * yo) + f

        xs_q12_12 = xs_acc >> (COORD_ACC_FRAC - COORD_FRAC)
        ys_q12_12 = ys_acc >> (COORD_ACC_FRAC - COORD_FRAC)

        row_valid = (
            (xs_q12_12 >= 0)
            & (ys_q12_12 >= 0)
            & (xs_q12_12 < x_valid_limit)
            & (ys_q12_12 < y_valid_limit)
        )

        if not np.any(row_valid):
            continue

        xi = xs_q12_12[row_valid] >> COORD_FRAC
        yi = ys_q12_12[row_valid] >> COORD_FRAC
        dx = xs_q12_12[row_valid] & ((1 << COORD_FRAC) - 1)
        dy = ys_q12_12[row_valid] & ((1 << COORD_FRAC) - 1)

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

        out_row = out[yo]
        mask_row = mask[yo]
        out_row[row_valid] = np.clip(pix, 0, U16_MAX).astype(np.uint16)
        mask_row[row_valid] = 1

    return out, mask


def bilinear_float_model(img: np.ndarray, rot_sign: int) -> Tuple[np.ndarray, np.ndarray]:
    img_f = img.astype(np.float64)
    out = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
    mask = np.zeros((IMG_H, IMG_W), dtype=np.uint8)

    angle = math.radians(ANGLE_DEG * rot_sign)
    cos_v = math.cos(angle)
    sin_v = math.sin(angle)
    cx = 639.5
    cy = 511.5

    a = cos_v
    b = sin_v
    d = -sin_v
    e = cos_v
    c = cx - a * cx - b * cy
    f = cy - d * cx - e * cy

    xo = np.arange(IMG_W, dtype=np.float64)

    for yo in range(IMG_H):
        xs = a * xo + b * yo + c
        ys = d * xo + e * yo + f

        row_valid = (xs >= 0.0) & (ys >= 0.0) & (xs < IMG_W - 1) & (ys < IMG_H - 1)
        if not np.any(row_valid):
            continue

        xs_v = xs[row_valid]
        ys_v = ys[row_valid]
        xi = np.floor(xs_v).astype(np.int32)
        yi = np.floor(ys_v).astype(np.int32)
        dx = xs_v - xi
        dy = ys_v - yi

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

        out_row = out[yo]
        mask_row = mask[yo]
        out_row[row_valid] = np.clip(np.floor(pix + 0.5), 0, U16_MAX).astype(np.uint16)
        mask_row[row_valid] = 1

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


def emit_case(case: CaseDef, img: np.ndarray, pos_coeffs: Dict[str, int], neg_coeffs: Dict[str, int]) -> Dict[str, object]:
    case_dir = TEST_ROOT / case.name
    case_dir.mkdir(parents=True, exist_ok=True)

    pos_fixed, pos_mask = bilinear_fixed_model(img, pos_coeffs)
    neg_fixed, neg_mask = bilinear_fixed_model(img, neg_coeffs)

    pos_float, pos_float_mask = bilinear_float_model(img, +1)
    neg_float, neg_float_mask = bilinear_float_model(img, -1)

    write_u16_hex(case_dir / "stimulus_frame.mem", img)
    write_u16_hex(case_dir / "golden_p2deg.mem", pos_fixed)
    write_u16_hex(case_dir / "golden_n2deg.mem", neg_fixed)
    write_mask_hex(case_dir / "mask_p2deg.mem", pos_mask)
    write_mask_hex(case_dir / "mask_n2deg.mem", neg_mask)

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
        "pos2_vs_float": compare_models(pos_fixed, pos_float, pos_mask),
        "neg2_vs_float": compare_models(neg_fixed, neg_float, neg_mask),
        "mask_diffs": {
            "pos2": int(np.count_nonzero(pos_mask ^ pos_float_mask)),
            "neg2": int(np.count_nonzero(neg_mask ^ neg_float_mask)),
        },
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--only-case",
        default="",
        help="Generate only one case by exact name, empty means all.",
    )
    args = parser.parse_args()

    DATA_DIR.mkdir(parents=True, exist_ok=True)
    TEST_ROOT.mkdir(parents=True, exist_ok=True)

    pos_coeffs = build_channel_coeffs(+1)
    neg_coeffs = build_channel_coeffs(-1)

    all_cases = build_cases()
    selected = [c for c in all_cases if (not args.only_case or c.name == args.only_case)]
    if not selected:
        raise SystemExit(f"[rot2d] no case matched --only-case={args.only_case!r}")

    case_reports = []
    mixed_bundle = None

    for case in selected:
        img = case.gen()
        assert img.shape == (IMG_H, IMG_W)
        info = emit_case(case, img, pos_coeffs, neg_coeffs)
        case_reports.append(info)
        print(f"[rot2d] generated case: {case.name}")
        if case.name == "REF_mixed_composite":
            mixed_bundle = img

    if mixed_bundle is None:
        mixed_dir = TEST_ROOT / "REF_mixed_composite"
        if mixed_dir.exists():
            mixed_bundle = np.zeros((IMG_H, IMG_W), dtype=np.uint16)
        else:
            mixed_bundle = None

    if mixed_bundle is not None:
        src = TEST_ROOT / "REF_mixed_composite"
        ROOT_STIM.write_text((src / "stimulus_frame.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_GOLD_POS.write_text((src / "golden_p2deg.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_GOLD_NEG.write_text((src / "golden_n2deg.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_MASK_POS.write_text((src / "mask_p2deg.mem").read_text(encoding="ascii"), encoding="ascii")
        ROOT_MASK_NEG.write_text((src / "mask_n2deg.mem").read_text(encoding="ascii"), encoding="ascii")

        LEGACY_INPUT.write_text(ROOT_STIM.read_text(encoding="ascii"), encoding="ascii")
        LEGACY_GOLD_POS.write_text(ROOT_GOLD_POS.read_text(encoding="ascii"), encoding="ascii")
        LEGACY_GOLD_NEG.write_text(ROOT_GOLD_NEG.read_text(encoding="ascii"), encoding="ascii")
        LEGACY_MASK_POS.write_text(ROOT_MASK_POS.read_text(encoding="ascii"), encoding="ascii")
        LEGACY_MASK_NEG.write_text(ROOT_MASK_NEG.read_text(encoding="ascii"), encoding="ascii")

    manifest = {
        "image": {
            "pix_w": PIX_W,
            "img_w": IMG_W,
            "img_h": IMG_H,
            "linebuf_lines": LINEBUF_LINES,
        },
        "fixed_constants": {
            "cos_2deg_q4_16": COS_Q4_16,
            "sin_2deg_q4_16": SIN_Q4_16,
            "cx_q12_12": CX_Q12_12,
            "cy_q12_12": CY_Q12_12,
            "pos2": pos_coeffs,
            "neg2": neg_coeffs,
        },
        "cases": [
            {
                "name": c.name,
                "desc": c.desc,
                "coverage_items": list(c.coverage_items),
                "dir": f"tests/{c.name}",
                "files": {
                    "stimulus": "stimulus_frame.mem",
                    "golden_pos": "golden_p2deg.mem",
                    "golden_neg": "golden_n2deg.mem",
                    "mask_pos": "mask_p2deg.mem",
                    "mask_neg": "mask_n2deg.mem",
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
        "generator": "gen_rot2d_vectors.py",
        "reports": case_reports,
    }

    with MANIFEST_JSON.open("w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    with REPORT_JSON.open("w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)

    print(f"[rot2d] wrote manifest: {MANIFEST_JSON}")
    print(f"[rot2d] wrote report  : {REPORT_JSON}")


if __name__ == "__main__":
    main()
