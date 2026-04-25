# Cell-to-Pack (C2P) Active Battery Balancing System

## Overview
This repository contains the MATLAB/Simulink simulation model (`Active_Cell_Balancing.slx`) and the associated data processing script (`Data_Extraction_Visualization_V3.m`) for an optimal active battery balancing system designed for electric vehicle (EV) applications. 

The architecture utilizes a **Cell-to-Pack (C2P)** energy transfer topology driven by four independent isolated flyback converters operating strictly in **Discontinuous Conduction Mode (DCM)**. The project evaluates a traditional rule-based "bang-bang" logic against a proposed **Non-Negative Least Squares (NNLS)** optimization algorithm to minimize thermal degradation and mathematical instability.

## Repository Contents

* `Active_Cell_Balancing.slx`: The primary Simulink model containing the battery pack plant, flyback converter hardware, the High-Level Balancing Control Algorithm (H-LBCA), and the Low-Level Balancing Control Algorithm (L-LBCA).
* `Data_Extraction_Visualization_V3.m`: The MATLAB post-processing script. It reads the raw micro-simulation outputs (`out_soc`, `out_ctrl`) from the workspace, mathematically scales them to macroscopic timeframes, calculates physical stresses, and generates analytical plots.

## System Architecture

### 1. Hardware Topology (Flyback Converters)
* **Configuration:** 4 dedicated flyback transformers (one per cell).
* **Transfer Path:** Energy is extracted from an individual overcharged cell (~3.2V) and injected directly into the total series battery pack (~12.8V).
* **Advantages:** Simultaneous multi-cell balancing, elimination of lossy routing switch matrices, and distributed thermal load.

### 2. Control Strategies
* **Baseline - Rule-Based Control (Bang-Bang):** A discrete logic controller commanding maximum current (10A) when a cell exceeds the average + 1% threshold. Known to cause continuous-time solver crashes (`NaN` zero-crossing faults) in Simulink due to high-frequency boundary chatter.
* **Proposed - NNLS Proportional Control:** Utilizes MATLAB's `lsqnonneg` solver to compute an optimal, physically realizable target current matrix. Smoothly decelerates balancing current as cells approach the pack average, eliminating boundary chatter.

### 3. Low-Level Balancing Control Algorithm (L-LBCA)
* **Function:** Translates the target current vector into physical Pulse Width Modulation (PWM) duty cycles for the primary MOSFETs.
* **DCM Formulation:** Operates open-loop using the derived algebraic transfer function: `D = sqrt((2 * Lm * fs * I_target) / V_cell)`
* **Safety Constraints:** Enforces a hard saturation limit (D_max = 0.45) to guarantee magnetic core demagnetization and prevent Continuous Conduction Mode (CCM) crossover. Applies a deadband (< 0.01 A) to prevent micro-switching errors.

### 4. Advanced Algorithm Switching Architectures
To facilitate comparative testing and optimize computational efficiency, the model supports algorithm-switching mechanisms:
* **Manual Switching (A/B Testing):** A Simulink `Manual Switch` block allows the user to toggle between the Rule-Based and NNLS control algorithms prior to running a simulation, routing the chosen target current matrix directly to the L-LBCA.
* **Hybrid Control (Dynamic Auto-Switching):** A logical `Switch` block dynamically transitions between algorithms mid-simulation based on pack equilibrium. When the maximum cell error is high (> 2%), the system utilizes the fast, low-compute Rule-Based algorithm for coarse balancing. Once the pack converges within the 2% threshold, it automatically switches to the precise NNLS algorithm for smooth, low-heat fine-tuning, entirely avoiding the continuous solver `NaN` crash.

## Post-Processing & Visualization (`Data_Extraction_Visualization_V3.m`)
Because high-frequency PWM switching (2500Hz) requires incredibly small simulation time-steps, running a full battery discharge in real-time is computationally prohibitive. 

The provided V3 script bridges this gap by:
1. **Time Scaling:** Taking a highly detailed micro-simulation (e.g., 0.036 seconds) and extrapolating it to a macroscopic timeframe (applying a 100,000x scale factor) to project total
