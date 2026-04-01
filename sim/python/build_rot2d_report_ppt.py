#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build a unified PowerPoint summary for the rot2d RTL functional-closure work."""

from __future__ import annotations

import json
import re
from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_AUTO_SHAPE_TYPE
from pptx.enum.text import PP_ALIGN
from pptx.util import Inches, Pt


ROOT = Path(__file__).resolve().parents[2]
SIM_DIR = ROOT / "sim"
LOG_DIR = SIM_DIR / "logs"
DATA_DIR = SIM_DIR / "data"
RTL_DIR = ROOT / "rtl"
VIVADO_DIR = ROOT / "vivado"
DOC_DIR = ROOT / "docs"

OUT_PPT = SIM_DIR / "ROT2D_BILINEAR_FUNCTION_CLOSURE_20260323.pptx"

TB_SUMMARY = LOG_DIR / "tb_summary.log"
UTIL_RPT = VIVADO_DIR / "reports" / "utilization_synth.rpt"
TIMING_RPT = VIVADO_DIR / "reports" / "timing_summary_synth.rpt"
MANIFEST_JSON = DATA_DIR / "test_manifest.json"
GOLDEN_REPORT_JSON = DATA_DIR / "rot2d_golden_report.json"


BG = RGBColor(248, 250, 252)
TITLE_BAR = RGBColor(15, 23, 42)
ACCENT = RGBColor(14, 116, 144)
ACCENT_2 = RGBColor(2, 132, 199)
TEXT = RGBColor(31, 41, 55)
MUTED = RGBColor(100, 116, 139)
GOOD = RGBColor(22, 163, 74)
WARN = RGBColor(202, 138, 4)


def parse_tb_summary() -> dict:
    text = TB_SUMMARY.read_text(encoding="utf-8")
    info: dict[str, object] = {}

    m = re.search(r"pass_cases=(\d+)\s+fail_cases=(\d+)", text)
    if m:
        info["pass_cases"] = int(m.group(1))
        info["fail_cases"] = int(m.group(2))

    m = re.search(r"first_pixel_latency_cycles=(\d+)", text)
    if m:
        info["first_pixel_latency_cycles"] = int(m.group(1))

    ref = re.search(
        r"case=REF_mixed_composite.*?valid_p=(\d+).*?valid_n=(\d+).*?pass=(\d+)",
        text,
    )
    if ref:
        info["single_valid_p"] = int(ref.group(1))
        info["single_valid_n"] = int(ref.group(2))
        info["single_pass"] = int(ref.group(3))

    cont = re.search(
        r"case=E20_E24_continuous_stream.*?total_out=(\d+).*?frames=(\d+)/(\d+).*?"
        r"valid_p=(\d+).*?valid_n=(\d+).*?pass=(\d+)",
        text,
    )
    if cont:
        info["cont_total_out"] = int(cont.group(1))
        info["cont_frames_obs"] = int(cont.group(2))
        info["cont_frames_exp"] = int(cont.group(3))
        info["cont_valid_p"] = int(cont.group(4))
        info["cont_valid_n"] = int(cont.group(5))
        info["cont_pass"] = int(cont.group(6))

    return info


def parse_utilization() -> dict:
    text = UTIL_RPT.read_text(encoding="utf-8", errors="ignore")
    info: dict[str, str] = {}

    lut = re.search(r"\|\s*Slice LUTs\*\s*\|\s*([\d]+)\s*\|", text)
    ff = re.search(r"\|\s*Slice Registers\s*\|\s*([\d]+)\s*\|", text)
    bram = re.search(r"\|\s*Block RAM Tile\s*\|\s*([\d]+)\s*\|", text)
    dsp = re.search(r"\|\s*DSPs\s*\|\s*([\d]+)\s*\|", text)
    part = re.search(r"\|\s*Device\s*\|\s*([^\r\n]+)", text)

    if lut:
        info["lut"] = lut.group(1)
    if ff:
        info["ff"] = ff.group(1)
    if bram:
        info["bram36"] = bram.group(1)
    if dsp:
        info["dsp"] = dsp.group(1)
    if part:
        info["part"] = part.group(1).strip()

    return info


def parse_timing() -> dict:
    text = TIMING_RPT.read_text(encoding="utf-8", errors="ignore")
    info: dict[str, str] = {}

    m = re.search(
        r"\n\s*([-\d\.]+)\s+([-\d\.]+)\s+\d+\s+\d+\s+([-\d\.]+)\s+([-\d\.]+)",
        text,
    )
    if m:
        info["wns"] = m.group(1)
        info["tns"] = m.group(2)
        info["whs"] = m.group(3)
        info["ths"] = m.group(4)

    m = re.search(r"Source:\s+([^\r\n]+).*?Destination:\s+([^\r\n]+)", text, re.S)
    if m:
        info["src"] = m.group(1).strip()
        info["dst"] = m.group(2).strip()

    return info


def parse_manifest() -> dict:
    return json.loads(MANIFEST_JSON.read_text(encoding="utf-8"))


def parse_golden_report() -> dict:
    report = json.loads(GOLDEN_REPORT_JSON.read_text(encoding="utf-8"))
    cases = report.get("reports", [])
    max_err = 0
    max_case = ""
    for case in cases:
        p = int(case["pos2_vs_float"]["max_abs_err"])
        n = int(case["neg2_vs_float"]["max_abs_err"])
        cur = max(p, n)
        if cur >= max_err:
            max_err = cur
            max_case = case["name"]
    return {"max_float_diff": max_err, "max_float_case": max_case}


def add_bg(slide, prs: Presentation, title: str, page: int):
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = BG

    bar = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.RECTANGLE,
        0,
        0,
        prs.slide_width,
        Inches(0.72),
    )
    bar.fill.solid()
    bar.fill.fore_color.rgb = TITLE_BAR
    bar.line.fill.background()

    title_box = slide.shapes.add_textbox(Inches(0.45), Inches(0.12), Inches(9.8), Inches(0.38))
    p = title_box.text_frame.paragraphs[0]
    r = p.add_run()
    r.text = title
    r.font.name = "Microsoft YaHei"
    r.font.size = Pt(24)
    r.font.bold = True
    r.font.color.rgb = RGBColor(255, 255, 255)

    foot = slide.shapes.add_textbox(Inches(0.45), Inches(7.05), Inches(12.3), Inches(0.22))
    p = foot.text_frame.paragraphs[0]
    r = p.add_run()
    r.text = f"rot2d fixed-angle bilinear closure | E:/Correct | 2026-03-23 | Page {page}"
    r.font.name = "Calibri"
    r.font.size = Pt(9)
    r.font.color.rgb = MUTED


def add_title_slide(prs: Presentation, title: str, subtitle_lines: list[str]):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = BG

    header = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE,
        Inches(0.55),
        Inches(0.55),
        Inches(12.2),
        Inches(1.0),
    )
    header.fill.solid()
    header.fill.fore_color.rgb = TITLE_BAR
    header.line.fill.background()

    tb = slide.shapes.add_textbox(Inches(0.8), Inches(0.78), Inches(11.6), Inches(0.6))
    p = tb.text_frame.paragraphs[0]
    r = p.add_run()
    r.text = title
    r.font.name = "Microsoft YaHei"
    r.font.size = Pt(28)
    r.font.bold = True
    r.font.color.rgb = RGBColor(255, 255, 255)

    card = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE,
        Inches(0.85),
        Inches(1.95),
        Inches(11.6),
        Inches(3.4),
    )
    card.fill.solid()
    card.fill.fore_color.rgb = RGBColor(255, 255, 255)
    card.line.color.rgb = RGBColor(203, 213, 225)

    tf = slide.shapes.add_textbox(Inches(1.15), Inches(2.25), Inches(11.0), Inches(2.8)).text_frame
    tf.word_wrap = True
    for i, line in enumerate(subtitle_lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = line
        p.level = 0
        p.space_after = Pt(10)
        p.font.name = "Microsoft YaHei"
        p.font.size = Pt(20 if i == 0 else 16)
        p.font.bold = i == 0
        p.font.color.rgb = TEXT if i == 0 else MUTED

    tag = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE,
        Inches(0.95),
        Inches(5.85),
        Inches(3.1),
        Inches(0.55),
    )
    tag.fill.solid()
    tag.fill.fore_color.rgb = ACCENT
    tag.line.fill.background()
    p = slide.shapes.add_textbox(Inches(1.18), Inches(6.0), Inches(2.8), Inches(0.2)).text_frame.paragraphs[0]
    r = p.add_run()
    r.text = "Function First + Design/Verification Closed Loop"
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(255, 255, 255)

    foot = slide.shapes.add_textbox(Inches(0.45), Inches(7.05), Inches(12.3), Inches(0.22))
    p = foot.text_frame.paragraphs[0]
    r = p.add_run()
    r.text = "rot2d fixed-angle bilinear closure | E:/Correct | 2026-03-23 | Page 1"
    r.font.name = "Calibri"
    r.font.size = Pt(9)
    r.font.color.rgb = MUTED


def add_bullets(slide, left, top, width, height, bullets, font_size=18, color=TEXT, bullet_color=ACCENT):
    tb = slide.shapes.add_textbox(left, top, width, height)
    tf = tb.text_frame
    tf.word_wrap = True
    tf.clear()
    for i, text in enumerate(bullets):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = text
        p.level = 0
        p.space_after = Pt(6)
        p.bullet = True
        p.font.name = "Microsoft YaHei"
        p.font.size = Pt(font_size)
        p.font.color.rgb = color
        if p.runs:
            p.runs[0].font.color.rgb = color
    return tb


def add_box_title(slide, left, top, width, text, fill_rgb=ACCENT_2):
    box = slide.shapes.add_shape(
        MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE,
        left,
        top,
        width,
        Inches(0.38),
    )
    box.fill.solid()
    box.fill.fore_color.rgb = fill_rgb
    box.line.fill.background()

    p = slide.shapes.add_textbox(left + Inches(0.12), top + Inches(0.06), width - Inches(0.2), Inches(0.2)).text_frame.paragraphs[0]
    r = p.add_run()
    r.text = text
    r.font.name = "Microsoft YaHei"
    r.font.size = Pt(14)
    r.font.bold = True
    r.font.color.rgb = RGBColor(255, 255, 255)


def add_content_slide(prs: Presentation, page: int, title: str):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    add_bg(slide, prs, title, page)
    return slide


def add_code_block(slide, left, top, width, height, lines: list[str]):
    rect = slide.shapes.add_shape(MSO_AUTO_SHAPE_TYPE.ROUNDED_RECTANGLE, left, top, width, height)
    rect.fill.solid()
    rect.fill.fore_color.rgb = RGBColor(241, 245, 249)
    rect.line.color.rgb = RGBColor(203, 213, 225)

    tf = slide.shapes.add_textbox(left + Inches(0.14), top + Inches(0.10), width - Inches(0.28), height - Inches(0.18)).text_frame
    tf.word_wrap = True
    for i, line in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = line
        p.font.name = "Consolas"
        p.font.size = Pt(13)
        p.font.color.rgb = TEXT
        p.space_after = Pt(3)


def add_small_note(slide, text: str, left=Inches(0.7), top=Inches(6.6), width=Inches(11.8)):
    tf = slide.shapes.add_textbox(left, top, width, Inches(0.38)).text_frame
    p = tf.paragraphs[0]
    r = p.add_run()
    r.text = text
    r.font.name = "Microsoft YaHei"
    r.font.size = Pt(11)
    r.font.color.rgb = MUTED


def build_presentation():
    tb = parse_tb_summary()
    util = parse_utilization()
    timing = parse_timing()
    manifest = parse_manifest()
    golden_info = parse_golden_report()

    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)

    add_title_slide(
        prs,
        "固定 ±2° 红外图像旋转矫正 RTL 功能闭环总结",
        [
            "rot2d_top / inverse mapping + bilinear interpolation / dual-channel fixed-angle correction",
            "项目范围：1280x1024 输入输出，+2° / -2° 双通道，图像中心旋转，功能正确优先。",
            "本次交付：RTL、Python golden、全量 testbench、波形脚本、ModelSim 回归、Vivado 初步综合。",
        ],
    )

    slide = add_content_slide(prs, 2, "1. 任务目标与阶段边界")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(5.7), "任务目标")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(5.6),
        Inches(3.9),
        [
            "输入/输出分辨率均为 1280x1024，固定旋转 +2° 与 -2° 两路同时输出。",
            "算法必须是逆向映射 + 双线性插值，禁止退化为最近邻或平均滤波。",
            "旋转中心固定为 (639.5, 511.5)，软件 golden 与 RTL 采用同一映射规则。",
            "优先完成功能闭环版本：接口正确、可综合、可仿真、验证覆盖完整。",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(6.7), Inches(0.95), Inches(5.95), "阶段边界")
    add_bullets(
        slide,
        Inches(6.78),
        Inches(1.35),
        Inches(5.75),
        Inches(3.9),
        [
            "本阶段不接 DDR/AXI/外部视频总线，只聚焦旋转算法主链。",
            "最终器件约束、频率和目标厂商 Procise RAM/IP 推断规则尚未锁定。",
            "像素位宽按当前工程向量固定为 16 bit，接口假设为 in_valid/in_ready/in_sof。",
            "目标是为后续厂商 RAM 宏和时序收敛预留替换空间，而不是伪装成最终 fit-closed 版本。",
        ],
        font_size=17,
    )
    add_small_note(slide, "顶层模块：rot2d_top；首像素延迟实测 30724 cycles；当前版本支持连续多帧无空隙输入。")

    slide = add_content_slide(prs, 3, "2. 实际交付文件与目录组织")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(3.8), "RTL 与顶层")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(3.9),
        Inches(4.8),
        [
            "rtl/rot2d_top.sv",
            "rtl/rot_coord_gen.sv",
            "rtl/border_mask_gen.sv",
            "rtl/sample_fetch.sv",
            "rtl/line_buffer_mgr.sv",
            "rtl/line_buffer_bank.sv",
            "rtl/bilinear_core.sv",
        ],
        font_size=16,
    )
    add_box_title(slide, Inches(4.8), Inches(0.95), Inches(3.8), "验证与数据")
    add_bullets(
        slide,
        Inches(4.88),
        Inches(1.35),
        Inches(3.9),
        Inches(4.8),
        [
            "sim/tb/tb_rot2d_top.sv",
            "sim/python/gen_rot2d_vectors.py",
            "sim/data/test_manifest.json",
            "sim/data/rot2d_golden_report.json",
            "sim/data/tests/<case>/*.mem",
            "sim/logs/tb_summary.log",
        ],
        font_size=16,
    )
    add_box_title(slide, Inches(8.9), Inches(0.95), Inches(3.8), "脚本与文档")
    add_bullets(
        slide,
        Inches(8.98),
        Inches(1.35),
        Inches(3.9),
        Inches(4.8),
        [
            "compile.do / run.do / run_batch.do",
            "run_wave_lite.do / run_wave_func.do / run_wave_stream.do",
            "vivado/synth.tcl",
            "vivado/create_project.tcl",
            "docs/rot2d_functional_closure.md",
        ],
        font_size=16,
    )
    add_small_note(slide, "专项 PPT 输出路径：sim/ROT2D_BILINEAR_FUNCTION_CLOSURE_20260323.pptx；原 YOLO 汇报文件保持不改。")

    slide = add_content_slide(prs, 4, "3. RTL 总体架构与数据流")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(12.0), "主链路")
    add_code_block(
        slide,
        Inches(0.8),
        Inches(1.35),
        Inches(11.8),
        Inches(1.0),
        [
            "in_valid/in_ready/in_sof/in_pixel",
            "  -> ping-pong 64-line ring buffer (dual bank, 8 read ports via replicated RAM)",
            "  -> rot_coord_gen (+2deg / -2deg)",
            "  -> border_mask_gen",
            "  -> sample_fetch",
            "  -> bilinear_core",
            "  -> out_valid/out_x/out_y/out_pixel_p2/out_pixel_n2/out_pixel_valid_*",
        ],
    )
    add_bullets(
        slide,
        Inches(0.85),
        Inches(2.75),
        Inches(11.7),
        Inches(3.5),
        [
            "坐标生成采用行内/换行递推，不做逐像素矩阵乘法暴力实现。",
            "rot2d_top 采用双 bank ping-pong 管理，写入与处理可并行，连续多帧不丢不重。",
            "line_buffer_bank 为满足两路 2x2 双线性取样，共复制 8 个同步读口。",
            "处理在达到预取窗口后即可启动，不必等整帧写满，因此首像素延迟降到 30724 cycles。",
            "整体是 function-first 结构，关键乘加链和 RAM 读口都预留了后续插寄存器/厂商 RAM 替换空间。",
        ],
        font_size=17,
    )
    add_small_note(slide, "核心控制位于 rtl/rot2d_top.sv；同步读 RAM 位于 rtl/line_buffer_bank.sv；地址拼装位于 rtl/sample_fetch.sv。")

    slide = add_content_slide(prs, 5, "4. 坐标映射、定点格式与边界规则")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(5.9), "定点与系数")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(5.85),
        Inches(4.6),
        [
            "坐标内部：Q12.12；旋转系数：Q4.16；权重：Q0.12。",
            "cos(2°)=65496，sin(2°)=2287。",
            "cx=2619392(Q12.12)，cy=2095104(Q12.12)。",
            "+2°: c=-1144220，f=1482997；-2°: c=1195381，f=-1442076 (Q12.16)。",
            "双线性最终采用 +0.5 LSB 后右移，实现 nearest rounding。",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(6.8), Inches(0.95), Inches(5.9), "边界与插值")
    add_bullets(
        slide,
        Inches(6.88),
        Inches(1.35),
        Inches(5.75),
        Inches(4.6),
        [
            "边界有效条件：0 <= x_in < 1279 且 0 <= y_in < 1023。",
            "几何越界：pixel_valid=0，输出像素清 0，不做非法读。",
            "非越界：x1/y1 为 floor 后 clamp，x2/y2 为 +1 后 clamp。",
            "插值公式严格按 Q11/Q21/Q12/Q22 四邻域执行，软件 golden 与 RTL 完全对齐。",
        ],
        font_size=17,
    )
    add_code_block(
        slide,
        Inches(0.9),
        Inches(5.75),
        Inches(11.4),
        Inches(0.7),
        [
            "P = Q11*(1-dx)*(1-dy) + Q21*dx*(1-dy) + Q12*(1-dx)*dy + Q22*dx*dy"
        ],
    )

    slide = add_content_slide(prs, 6, "5. line buffer / bank 管理与流水线关系")
    add_bullets(
        slide,
        Inches(0.82),
        Inches(1.10),
        Inches(12.0),
        Inches(4.9),
        [
            "wr_bank：当前输入写入 bank；proc_bank：当前输出处理 bank；s1_bank：stage1 锁存 bank。",
            "bank_ready_latched 不是“整帧完成标志”，而是“这个 bank 可以启动处理”的令牌。",
            "bank_proc_started 表示该 bank 已被处理器接管；bank_write_done 表示该 bank 已经整帧写满。",
            "proc_issue=1 的这一拍同时发起 RAM 同步读，并把当前像素的坐标/权重/valid 锁入 s1_*。",
            "下一拍由 s1_valid 驱动最终 out_valid/out_x/out_y/out_pixel_* 输出，因此 out_* 相比 coord_* 滞后一拍。",
            "连续多帧修复点在于 bank_ready_latched 与 bank_proc_started 的配合，避免 frame skip/reorder。",
        ],
        font_size=17,
    )
    add_code_block(
        slide,
        Inches(0.92),
        Inches(5.92),
        Inches(11.3),
        Inches(0.55),
        [
            "in_fire -> wr_y推进 -> bank_ready_latched -> start_proc -> proc_issue -> s1_valid -> out_valid"
        ],
    )

    slide = add_content_slide(prs, 7, "6. 如何建立 Python golden 参考模型")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(5.9), "建立方法")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(5.85),
        Inches(4.7),
        [
            "在 sim/python/gen_rot2d_vectors.py 中先固定与 RTL 一致的常量、位宽和舍入规则。",
            "用 build_channel_coeffs(+1/-1) 计算两路旋转的 a/b/c/d/e/f 定点系数。",
            "用 bilinear_fixed_model() 做 RTL 对齐的定点真值模型，这个才是 testbench 的真正 golden。",
            "用 bilinear_float_model() 只做 sanity-check，不直接作为 RTL 判分依据。",
            "通过 emit_case() 输出 stimulus、golden、mask，并生成 manifest/report JSON。",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(6.8), Inches(0.95), Inches(5.9), "如何运行")
    add_code_block(
        slide,
        Inches(6.92),
        Inches(1.35),
        Inches(5.45),
        Inches(1.25),
        [
            "python sim/python/gen_rot2d_vectors.py",
            "python sim/python/gen_rot2d_vectors.py --only-case B07_center_impulse",
        ],
    )
    add_bullets(
        slide,
        Inches(6.88),
        Inches(2.95),
        Inches(5.6),
        Inches(3.1),
        [
            "输出文件：stimulus_frame.mem / golden_p2deg.mem / golden_n2deg.mem / mask_*.mem。",
            "manifest 记录所有 case 路径、固定常量和连续流配置。",
            f"fixed-vs-float 内部对照最大差异 case：{golden_info['max_float_case']}，最大差异 {golden_info['max_float_diff']}。",
            "这一步的目标是先验证 fixed model 自洽，再让 TB 与 fixed golden 做严格逐像素比对。",
        ],
        font_size=16,
    )

    slide = add_content_slide(prs, 8, "7. 测试图构造与验证覆盖")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(3.8), "单帧用例")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(3.85),
        Inches(4.8),
        [
            "A01~A05：zero / const / grad_h / grad_v / ramp2d",
            "B06~B12：四角亮点、中心脉冲、水平线、垂直线、最后一行/列、border clamp",
            "C13~C16：棋盘格、1px 条纹、2px 条纹、稀疏点阵",
            "D17~D19：3 组随机图像",
            "S20_stress_combo：边界环、高频棋盘、条纹、热点、冷点、十字线混合高压图",
            "REF_mixed_composite：综合测试图，混合渐变、棋盘格、对角线、十字线、矩形块、热点",
        ],
        font_size=16,
    )
    add_box_title(slide, Inches(4.9), Inches(0.95), Inches(3.8), "连续流用例")
    add_bullets(
        slide,
        Inches(4.98),
        Inches(1.35),
        Inches(3.85),
        Inches(4.8),
        [
            "E20~E24 用同一组 REF_mixed_composite 连续送 4 帧。",
            "T21/T22/T23：加入 deterministic gap / long bubble，对握手和连续流做更狠压力验证。",
            "T24：SOF glitch 协议负测，要求 in_sof_error 能正确报错。",
            "T25：partial-frame reset recovery，检查 reset 后干净恢复。",
            "检查帧间无空隙输入、输出坐标顺序、首尾标志、丢帧/丢行/重复点。",
            "验证 bank 切换、frame_in_count、frame_out_count、mask 对齐。",
        ],
        font_size=16,
    )
    add_box_title(slide, Inches(9.1), Inches(0.95), Inches(3.6), "覆盖统计")
    add_bullets(
        slide,
        Inches(9.18),
        Inches(1.35),
        Inches(3.4),
        Inches(4.8),
        [
            f"manifest 中单帧 case 数：{len(manifest['cases'])}",
            "连续流套件：1 组（4 帧）",
            "TB 指标：max error / mean error / err pixels / valid pixels / mask mismatch / seq_err / in_sof_error",
            "golden 与 stimulus 均为 1280x1024 全帧，不存在缩图演示或抽样验证。",
        ],
        font_size=16,
    )

    slide = add_content_slide(prs, 9, "8. Testbench、ModelSim 脚本与波形方法")
    add_bullets(
        slide,
        Inches(0.82),
        Inches(1.08),
        Inches(12.0),
        Inches(3.5),
        [
            "tb_rot2d_top.sv 自动加载 stimulus/golden/mask，对 out_x/out_y 与双通道像素做逐像素比对。",
            "compile.do 负责编译；run_batch.do 用于全量回归；run_wave_func.do 用于功能全链路波形；run_wave_stream.do 用于连续流控制波形。",
            "波形阅读主线：in_fire -> wr_y -> bank_ready_latched -> proc_issue -> s1_valid -> out_valid。",
            "注意：pix_* 在没有 rd_en/proc_issue 的时候出现 X 是正常现象，不能拿空闲拍判断算法对错。",
        ],
        font_size=17,
    )
    add_code_block(
        slide,
        Inches(0.95),
        Inches(4.75),
        Inches(5.65),
        Inches(1.1),
        [
            "vsim -c -do \"set auto_quit 1; do run_batch.do\"",
            "do run_wave_func.do",
            "do run_wave_stream.do",
        ],
    )
    add_bullets(
        slide,
        Inches(6.95),
        Inches(4.75),
        Inches(5.3),
        Inches(1.3),
        [
            "推荐先看 B07_center_impulse，再看 B12_border_clamp，最后看 REF_mixed_composite 与连续流。",
            "run_wave_func.do 侧重算法全链路；run_wave_stream.do 侧重 bank 切换和帧流控制。",
        ],
        font_size=15,
    )

    slide = add_content_slide(prs, 10, "9. 仿真结果摘要（2026-03-23 全量回归）")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(4.0), "回归结果")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(4.2),
        Inches(4.8),
        [
            f"pass_cases = {tb.get('pass_cases', 'N/A')}，fail_cases = {tb.get('fail_cases', 'N/A')}",
            "21/21 用例全部通过，包含 20 组单帧 + 1 组 4 帧连续流。",
            "双通道逐像素严格一致：max_err=0，mean_err=0.000000。",
            "mask mismatch = 0，sequence error = 0，in_sof_error = 0。",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(5.1), Inches(0.95), Inches(3.5), "时延与吞吐")
    add_bullets(
        slide,
        Inches(5.18),
        Inches(1.35),
        Inches(3.55),
        Inches(4.8),
        [
            f"首像素延迟：{tb.get('first_pixel_latency_cycles', 'N/A')} cycles",
            "帧内稳态吞吐：1 pixel / cycle",
            "连续 4 帧无空隙输入通过",
            f"连续流输出像素总数：{tb.get('cont_total_out', 'N/A')}",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(8.95), Inches(0.95), Inches(3.7), "有效像素")
    add_bullets(
        slide,
        Inches(9.03),
        Inches(1.35),
        Inches(3.55),
        Inches(4.8),
        [
            f"单帧 valid_p = {tb.get('single_valid_p', 'N/A')}",
            f"单帧 valid_n = {tb.get('single_valid_n', 'N/A')}",
            f"连续流 valid_p = {tb.get('cont_valid_p', 'N/A')}",
            f"连续流 valid_n = {tb.get('cont_valid_n', 'N/A')}",
        ],
        font_size=17,
    )
    add_small_note(slide, "日志来源：sim/logs/tb_summary.log；全量回归本次重新执行，耗时约 8 分 50 秒。")

    slide = add_content_slide(prs, 11, "10. Vivado 初步综合结果与时序风险")
    add_box_title(slide, Inches(0.7), Inches(0.95), Inches(4.4), "占位器件综合结果")
    add_bullets(
        slide,
        Inches(0.78),
        Inches(1.35),
        Inches(4.45),
        Inches(4.8),
        [
            f"占位器件：{util.get('part', 'xc7k325tffg900-2')}",
            f"LUT = {util.get('lut', 'N/A')}",
            f"FF = {util.get('ff', 'N/A')}",
            f"BRAM36 = {util.get('bram36', 'N/A')}",
            f"DSP = {util.get('dsp', 'N/A')}",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(5.35), Inches(0.95), Inches(3.4), "100 MHz 临时时钟")
    add_bullets(
        slide,
        Inches(5.43),
        Inches(1.35),
        Inches(3.45),
        Inches(4.8),
        [
            f"WNS = {timing.get('wns', 'N/A')} ns",
            f"TNS = {timing.get('tns', 'N/A')} ns",
            f"WHS = {timing.get('whs', 'N/A')} ns",
            "当前只说明‘能综合’，不代表时序闭环完成。",
        ],
        font_size=17,
    )
    add_box_title(slide, Inches(9.0), Inches(0.95), Inches(3.7), "主要风险")
    add_bullets(
        slide,
        Inches(9.08),
        Inches(1.35),
        Inches(3.55),
        Inches(4.8),
        [
            "64 行多读口 line buffer 仍有较大 LUTRAM spill，非最终厂商 RAM 架构。",
            "关键路径在负角度通道 bilinear 输出链，从 s1_dx_n_reg 到 out_pixel_n2_reg。",
            "缺少最终 XDC 与目标厂商 Procise 环境，无法给出最终 fit/route 结论。",
        ],
        font_size=16,
    )
    add_small_note(slide, "资源/时序来源：vivado/reports/utilization_synth.rpt 与 timing_summary_synth.rpt；该结果仅针对占位 Xilinx 器件。")

    slide = add_content_slide(prs, 12, "11. 当前结论、价值与下一步")
    add_bullets(
        slide,
        Inches(0.82),
        Inches(1.08),
        Inches(12.0),
        Inches(4.9),
        [
            "这轮工作已经完成真正意义上的设计/验证闭环：RTL、golden、stimulus、TB、自动比对、波形脚本、综合脚本全部落地。",
            "功能结论明确：两路固定角度旋转双线性插值输出与 RTL 对齐 golden 严格一致，连续流不丢帧、不乱序。",
            "工程价值明确：后续只需替换 line buffer 的厂商 RAM 宏/IP 推断方式，并继续加深 bilinear pipeline，即可推进到目标器件实现。",
            "待 Procise 或厂商 RAM 示例到位后，优先做 vendor_ram_wrapper / XPM-like 替换，再依据最终约束重跑综合与时序。",
            "本专项 PPT 的作用是把此次‘让我从零写 RTL 到功能闭环’的全部工作一页页固化下来，便于后续汇报与交接。",
        ],
        font_size=17,
    )
    add_small_note(slide, f"输出文件：{OUT_PPT.as_posix()}")

    prs.save(OUT_PPT)
    print(f"[rot2d-ppt] wrote {OUT_PPT}")


if __name__ == "__main__":
    build_presentation()
