#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Python-driven strong-coupled yaw verification.

This mode keeps the existing SV testbench flow, but Python becomes the direct
reference checker:
1. Python generates the selected case input/golden files.
2. Python launches ModelSim/Questa with a DUT-output dump plusarg.
3. Python reads the DUT dump and compares it directly against the Python
   fixed-point algorithm implementation.
"""

from __future__ import annotations

import argparse
import csv
import json
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List

import numpy as np

from gen_rot2d_vectors import IMG_H, IMG_W, build_cases
from gen_yaw_vectors import (
    DATA_DIR,
    LEFT_YAW_DEG,
    RIGHT_YAW_DEG,
    bilinear_fixed_model,
    build_hinv,
    emit_case,
    matrix_to_fixed_dict,
)

ROOT = Path(__file__).resolve().parents[2]
LOG_DIR = ROOT / "sim" / "logs" / "py_coupled"
REPORT_JSON = LOG_DIR / "yaw_strong_coupled_report.json"


@dataclass
class DumpCompareResult:
    case: str
    total_out: int
    expected_out: int
    xy_errors: int
    marker_errors: int
    mask_errors_left: int
    mask_errors_right: int
    pixel_errors_left: int
    pixel_errors_right: int
    max_err_left: int
    max_err_right: int
    mean_err_left: float
    mean_err_right: float
    pass_ok: bool


def ensure_case_vectors(case_name: str) -> Path:
    left_h_inv = build_hinv(LEFT_YAW_DEG)
    right_h_inv = build_hinv(RIGHT_YAW_DEG)
    left_coeffs = matrix_to_fixed_dict(left_h_inv)
    right_coeffs = matrix_to_fixed_dict(right_h_inv)

    all_cases = {case.name: case for case in build_cases()}
    if case_name not in all_cases:
        raise SystemExit(f"[py_coupled] unknown case: {case_name}")

    case = all_cases[case_name]
    img = case.gen()
    emit_case(case, img, left_coeffs, right_coeffs, left_h_inv, right_h_inv)
    return DATA_DIR / "tests" / case_name


def build_python_reference(case_name: str) -> Dict[str, np.ndarray]:
    case_dir = ensure_case_vectors(case_name)
    all_cases = {case.name: case for case in build_cases()}
    img = all_cases[case_name].gen()

    left_h_inv = build_hinv(LEFT_YAW_DEG)
    right_h_inv = build_hinv(RIGHT_YAW_DEG)
    left_coeffs = matrix_to_fixed_dict(left_h_inv)
    right_coeffs = matrix_to_fixed_dict(right_h_inv)

    left_pix, left_mask, _ = bilinear_fixed_model(img, left_coeffs)
    right_pix, right_mask, _ = bilinear_fixed_model(img, right_coeffs)

    return {
        "case_dir": np.array([str(case_dir)]),
        "left_pix": left_pix,
        "right_pix": right_pix,
        "left_mask": left_mask,
        "right_mask": right_mask,
    }


def compile_vsim_pycmp() -> None:
    cmd = ["vsim", "-c", "-do", "do compile_yaw_pycmp.do; quit -f"]
    proc = subprocess.run(
        cmd,
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    compile_log = LOG_DIR / "compile_yaw_pycmp_stdout.log"
    compile_log.write_text(proc.stdout + "\nSTDERR\n" + proc.stderr, encoding="utf-8")
    if proc.returncode != 0:
        raise SystemExit(f"[py_coupled] compile failed, see {compile_log}")


def run_vsim_dump(case_name: str, dump_file: Path) -> Path:
    dump_file.parent.mkdir(parents=True, exist_ok=True)
    dump_file_str = dump_file.as_posix()
    wlf_file = dump_file.with_suffix(".wlf")
    run_do = "run -all; quit -f"
    cmd = [
        "vsim",
        "-c",
        "-voptargs=+acc",
        "-wlf",
        str(wlf_file),
        "work_yaw_pycmp.tb_yaw_warp_pycmp",
        f"+CASE={case_name}",
        f"+PY_OUT={dump_file_str}",
        "-do",
        run_do,
    ]
    proc = subprocess.run(
        cmd,
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    run_log = dump_file.parent / f"{case_name}_vsim_stdout.log"
    run_log.write_text(proc.stdout + "\nSTDERR\n" + proc.stderr, encoding="utf-8")
    if proc.returncode != 0:
        raise SystemExit(f"[py_coupled] vsim failed for {case_name}, see {run_log}")

    if not dump_file.exists():
        raise SystemExit(f"[py_coupled] expected DUT dump missing: {dump_file}")
    return dump_file


def compare_dump(case_name: str, dump_file: Path, ref: Dict[str, np.ndarray], tolerance: int) -> DumpCompareResult:
    left_pix = ref["left_pix"].reshape(-1)
    right_pix = ref["right_pix"].reshape(-1)
    left_mask = ref["left_mask"].reshape(-1)
    right_mask = ref["right_mask"].reshape(-1)

    rows: List[dict] = []
    with dump_file.open("r", encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        rows = list(reader)

    total_out = len(rows)
    expected_out = IMG_W * IMG_H

    xy_errors = 0
    marker_errors = 0
    mask_errors_left = 0
    mask_errors_right = 0
    pixel_errors_left = 0
    pixel_errors_right = 0
    max_err_left = 0
    max_err_right = 0
    sum_err_left = 0
    sum_err_right = 0
    valid_left = 0
    valid_right = 0

    for exp_idx, row in enumerate(rows):
        x = int(row["x"])
        y = int(row["y"])
        sof = int(row["sof"])
        eol = int(row["eol"])
        eof = int(row["eof"])
        l_valid = int(row["left_valid"])
        l_pix = int(row["left_pixel"])
        r_valid = int(row["right_valid"])
        r_pix = int(row["right_pixel"])

        exp_x = exp_idx % IMG_W
        exp_y = exp_idx // IMG_W
        exp_sof = 1 if exp_idx == 0 else 0
        exp_eol = 1 if exp_x == IMG_W - 1 else 0
        exp_eof = 1 if exp_idx == expected_out - 1 else 0

        if x != exp_x or y != exp_y:
            xy_errors += 1
        if sof != exp_sof or eol != exp_eol or eof != exp_eof:
            marker_errors += 1

        exp_lm = int(left_mask[exp_idx])
        exp_rm = int(right_mask[exp_idx])
        exp_lp = int(left_pix[exp_idx])
        exp_rp = int(right_pix[exp_idx])

        if l_valid != exp_lm:
            mask_errors_left += 1
        if r_valid != exp_rm:
            mask_errors_right += 1

        if exp_lm:
            valid_left += 1
            d = abs(l_pix - exp_lp)
            sum_err_left += d
            max_err_left = max(max_err_left, d)
            if d > tolerance:
                pixel_errors_left += 1
        elif l_pix != 0:
            pixel_errors_left += 1

        if exp_rm:
            valid_right += 1
            d = abs(r_pix - exp_rp)
            sum_err_right += d
            max_err_right = max(max_err_right, d)
            if d > tolerance:
                pixel_errors_right += 1
        elif r_pix != 0:
            pixel_errors_right += 1

    mean_err_left = 0.0 if valid_left == 0 else (sum_err_left / valid_left)
    mean_err_right = 0.0 if valid_right == 0 else (sum_err_right / valid_right)
    pass_ok = (
        total_out == expected_out
        and xy_errors == 0
        and marker_errors == 0
        and mask_errors_left == 0
        and mask_errors_right == 0
        and pixel_errors_left == 0
        and pixel_errors_right == 0
    )

    return DumpCompareResult(
        case=case_name,
        total_out=total_out,
        expected_out=expected_out,
        xy_errors=xy_errors,
        marker_errors=marker_errors,
        mask_errors_left=mask_errors_left,
        mask_errors_right=mask_errors_right,
        pixel_errors_left=pixel_errors_left,
        pixel_errors_right=pixel_errors_right,
        max_err_left=max_err_left,
        max_err_right=max_err_right,
        mean_err_left=mean_err_left,
        mean_err_right=mean_err_right,
        pass_ok=pass_ok,
    )


def run_one_case(case_name: str, tolerance: int) -> DumpCompareResult:
    ref = build_python_reference(case_name)
    dump_file = LOG_DIR / f"yaw_dump_{case_name}.csv"
    dump_file = run_vsim_dump(case_name, dump_file)
    return compare_dump(case_name, dump_file, ref, tolerance)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--case", default="B07_center_impulse")
    parser.add_argument("--all", action="store_true", help="Run all single-frame yaw cases.")
    parser.add_argument("--tolerance", type=int, default=1)
    args = parser.parse_args()

    LOG_DIR.mkdir(parents=True, exist_ok=True)
    compile_vsim_pycmp()

    if args.all:
        case_names = [case.name for case in build_cases()]
    else:
        case_names = [args.case]

    results: List[DumpCompareResult] = []
    overall_pass = True

    for case_name in case_names:
        result = run_one_case(case_name, args.tolerance)
        results.append(result)
        overall_pass &= result.pass_ok
        print("[py_coupled] case             :", result.case)
        print("[py_coupled] total_out        :", result.total_out)
        print("[py_coupled] expected_out     :", result.expected_out)
        print("[py_coupled] xy_errors        :", result.xy_errors)
        print("[py_coupled] marker_errors    :", result.marker_errors)
        print("[py_coupled] left  mask/pixel :", result.mask_errors_left, result.pixel_errors_left)
        print("[py_coupled] right mask/pixel :", result.mask_errors_right, result.pixel_errors_right)
        print("[py_coupled] left  max/mean   :", result.max_err_left, f"{result.mean_err_left:.6f}")
        print("[py_coupled] right max/mean   :", result.max_err_right, f"{result.mean_err_right:.6f}")
        print("[py_coupled] pass             :", int(result.pass_ok))
        print("[py_coupled] --------------------------------------------------")

    report = {
        "mode": "python_strong_coupled",
        "all": args.all,
        "tolerance": args.tolerance,
        "case_count": len(results),
        "pass": overall_pass,
        "results": [
            {
                "case": result.case,
                "dump_file": str(LOG_DIR / f"yaw_dump_{result.case}.csv"),
                "total_out": result.total_out,
                "expected_out": result.expected_out,
                "xy_errors": result.xy_errors,
                "marker_errors": result.marker_errors,
                "mask_errors_left": result.mask_errors_left,
                "mask_errors_right": result.mask_errors_right,
                "pixel_errors_left": result.pixel_errors_left,
                "pixel_errors_right": result.pixel_errors_right,
                "max_err_left": result.max_err_left,
                "max_err_right": result.max_err_right,
                "mean_err_left": result.mean_err_left,
                "mean_err_right": result.mean_err_right,
                "pass": result.pass_ok,
            }
            for result in results
        ],
    }
    REPORT_JSON.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("[py_coupled] report           :", REPORT_JSON)

    if not overall_pass:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
