# FPGA-Based Low-Power 16-Bit Approximate Booth Multiplier for Diverse Error-Tolerant Applications


## Overview

This repository implements a **16-bit signed approximate Booth multiplier (FABM)** in Verilog, targeting Xilinx FPGA platforms for low-power, error-tolerant applications. The multiplier design is directly inspired by and implements the techniques proposed in:

> Y. Guo, X. Li, X. Luo, H. Sun, H. Waris, and W. Liu, **"FPGA-Based Low-Power Signed Approximate Multipliers for Diverse Error-Resilient Applications,"** *IEEE Transactions on VLSI Systems*, vol. 34, no. 3, pp. 1029–1042, Mar. 2026.

The key idea is **approximate computing**: by intentionally introducing controlled, bounded inaccuracies into the least-significant bits of the multiplication, we can significantly reduce LUT usage, power, and critical-path delay on FPGA — with negligible quality loss for error-tolerant workloads like image processing.

---

## What Is Approximate Computing?

Standard exact multipliers compute every bit of the product precisely, consuming substantial hardware resources. For applications like image processing or signal filtering — where small numeric errors are imperceptible — **approximate multipliers** trade a tiny, bounded amount of accuracy for large gains in power and area efficiency.

The approximation level is controlled by a single parameter `f` (the `approximate_bit` in the Verilog). Lower `f` means higher accuracy with modest savings; higher `f` means more aggressive approximation with greater hardware benefits.

---

## Multiplier Architecture (from the Research Paper)

The FABM is built around two main innovations from Guo et al. [2026]:

### 1. Approximate Hybrid Radix-8 / Radix-16 Partial Product Generators (PPGs)

Standard Booth multipliers encode the multiplier in groups and generate *partial products* that are later summed. High-radix encoding (e.g., radix-16) generates fewer partial products but requires many logic variables — more than fit in a single FPGA LUT6, forcing slow, cascaded LUT chains.

The paper solves this with two complementary PPG designs:

- **Approximate Radix-8 PPG** — Uses the *bit-repetition principle*: the LSB of one encoding set is the MSB of the adjacent set. The PPG deliberately assigns opposite error signs to adjacent sets, so their errors partially cancel out. The maximum error distance is bounded at `±7A` (better than the `±9A` of prior unidirectional designs). Crucially, the logic for one partial product bit fits in a single LUT6 (`INIT = 64'h0E4C2A6816543270`), eliminating cascading entirely.

- **Approximate Radix-16 PPG** — Groups multiple partial product cases so the entire computation fits in one LUT6. The maximum per-set error is `2A`, with the same adjacent error-opposite cancellation property.

- **LUT-Reused Exact Radix-8 PPG** — For the significant (high-order) bits, an optimised exact PPG is used that merges encoding and decoding logic into fewer LUTs via a shared selector structure, reducing LUT6_2 usage by half versus the conventional design.

The 16-bit multiplier uses a *significance-driven hybrid* strategy: radix-16 encoding for the least-significant set and radix-8 for the remaining four sets, generating 5 rows of partial products total.

### 2. Overlap-Parallel Partial Product Accumulation (PPAs)

Conventional Wallace trees compress partial products in multiple steps and do not efficiently exploit LUT6 inputs. The paper proposes an **overlap-parallel scheme** where adjacent PPAs share one overlapping column. This allows each PPA to precompute carry signals and generate `Prop`/`Gen` signals for a carry-lookahead chain — all PPAs then operate in **parallel**, eliminating one accumulation step.

Three PPA types are used:

| Type | LUTs | Description |
|------|------|-------------|
| Type-A | 2× LUT6 | Exact; computes `Prop` and `Gen` for a full 6-input column |
| Type-B | 1× LUT6_2 | Exact; for columns with fewer than 6 inputs |
| Type-A* | 1× LUT6 | **Approximate**; replaces `Gen` with a direct input wire, halving LUT use. Symmetric ±1 errors with a low error rate of 1/8 |

The configurable partition factor `f` divides the product bits: lower bits use approximate PPGs + Type-A* PPAs; upper bits use exact PPGs + Type-A/B PPAs. This allows flexible precision–hardware trade-offs.

---

## Repository Structure

```
low_power_1/
├── sources/
│   ├── multiplier_modules/         # Core approximate multiplier hardware
│   │   ├── Approxi_Multi.v         # Top-level configurable approximate multiplier (FABM)
│   │   ├── Acc_Radix8.v            # Exact radix-8 PPG cell (for significant bits)
│   │   ├── Triple_A_Generation.v   # Generates 3A via carry chain (needed for Booth encoding)
│   │   ├── Carry_Chains_1.v        # Carry-lookahead chain for accumulation step 1
│   │   ├── Carry_Chains_2.v        # Carry-lookahead chain for accumulation step 2
│   │   └── top.v                   # Multiplier wrapper / top-level
│   └── Application_modules/        # Image processing application
│       ├── imageProcessTop.v       # Top-level AXI-Stream image processing pipeline
│       ├── imageControl.v          # Input pixel buffering and 3×3 window assembly
│       ├── lineBuffer.v            # Line buffer for sliding window extraction
│       ├── conv.v                  # 3×3 convolution using EXACT multiplier (reference)
│       └── conv3.v                 # 3×3 convolution using APPROXIMATE multiplier (FABM)
├── sim/
│   └── tb.v                        # Testbench: reads lena_gray.bmp, writes blurred BMP
├── FPGA-Based_Low-Power_Signed_Approximate_Multipliers_...pdf   # Source IEEE paper
├── FPGA Based Low Power Signed Approximate Multipliers.pptx     # Project presentation
└── README.md
```

---

## Synthesis Results (Xilinx XC7Z010, Zynq-7000)

All designs are purely combinational (no pipelining). Post-synthesis results from Vivado:

| Configuration | LUTs | Delay (ns) | Power (mW) | PDP (mW·ns) | PDP Reduction | MRED |
|---------------|------|-----------|------------|-------------|---------------|------|
| Exact (f = 0) | 235  | 12.844    | 2794       | 35,887      | —             | 0%   |
| FABM f = 14   | 220  | 12.844    | 2569       | 32,986      | **−8.1%**     | 0.047% |
| FABM f = 20   | 184  | 12.217    | 2069       | 25,285      | **−29.5%**    | 1.703% |

- **f = 14** (low approximation): only the 14 least-significant product bits use approximate logic. The error is essentially invisible — MRED below 0.05%.
- **f = 20** (high approximation): 21.7% fewer LUTs, 29.5% lower power–delay product, with 1.7% MRED still within acceptable bounds for many error-tolerant applications.

---

## Application: Image Processing (Convolution / Blurring)

To validate the multiplier in a real-world scenario, a **3×3 average-blur convolution** was implemented and tested on the classic 512×512 Lena grayscale image.

### How It Works

The image processing pipeline (`imageProcessTop.v`) accepts pixel data over an AXI-Stream interface. `imageControl.v` and `lineBuffer.v` assemble a sliding 3×3 window of pixels. The convolution module multiplies each of the 9 pixels by the kernel coefficient (1/9, implemented as a fixed-point multiply by `1 × 2^14 = 16384`, then right-shifting) and sums the results.

- **`conv.v`** — uses the exact multiplier as the reference baseline.
- **`conv3.v`** — uses `Approxi_Multi` (the FABM) with configurable `APPROX_BIT`.

The testbench (`sim/tb.v`) reads `lena_gray.bmp`, streams it pixel-by-pixel through the pipeline, and writes the blurred output as a new BMP file.

### Results

**3×3 Average Blur (Lena 512×512)**:

At f = 14, both the exact and approximate outputs preserve overall spatial structure, edge contours, and skin tones. The approximate output shows only a mild brightness shift in high-contrast regions (hat rim, shoulder edges) due to cumulative rounding across the nine kernel multiplications. The blur effect itself is faithfully reproduced.

These results confirm that **f = 14 is well-suited for image filtering**, delivering an 8.1% power reduction with imperceptible quality loss, while f = 20 is appropriate for highly error-tolerant tasks where aggressive power saving matters more than pixel fidelity.

---

## Key Parameters

The `approximate_bit` parameter in `Approxi_Multi.v` is the single knob that controls the accuracy–hardware trade-off:

```verilog
module Approxi_Multi #(parameter approximate_bit = 10'd14)(
    input  wire [15:0] a,
    input  wire [15:0] b,
    output wire [31:0] product
);
```

- Bits `[0 .. approximate_bit-1]` of the partial products use approximate PPGs and Type-A* PPAs.
- Bits `[approximate_bit .. MSB]` use the exact radix-8 PPG and Type-A/B PPAs.
- Valid range: roughly 4–30. Recommended operating points: **f = 14** (near-exact quality) and **f = 20** (aggressive savings).

---

## Documentation

| File | Description |
|------|-------------|
| `FPGA-Based_Low-Power_Signed_Approximate_Multipliers_...pdf` | The IEEE TVLSI 2026 source paper by Guo et al. — full theory, design methodology, and comprehensive benchmarks |
| `FPGA Based Low Power Signed Approximate Multipliers.pptx` | Project presentation summarising the architecture, implementation, and results |

---

## Target Platform

- **FPGA:** Xilinx XC7Z010 (Zynq-7000 series)
- **Toolchain:** Xilinx Vivado
- **Design style:** Purely combinational (no pipelining) for fair comparison
- **LUT type:** 6-input LUTs (LUT6 / LUT6_2) with carry chain primitives — fully exploits Xilinx CLB architecture
