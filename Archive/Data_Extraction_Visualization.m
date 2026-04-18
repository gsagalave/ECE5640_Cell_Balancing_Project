% =========================================================================
% MASTER DATA EXTRACTION SCRIPT V2 (Corrected for Artifacts & KCL)
% Pre-requisite Workspace Variable: out
% =========================================================================

% --- 1. System Parameters ---
V_nom = 3.22;             
Capacity_Ah = 0.000023;   
R_internal = 0.02;        
Joules_per_Ah = V_nom * 3600;
deadband = 0.01;          

% --- 2. Extract & Format Data Arrays ---
time_vector = out.out_soc.Time;
step_size = mean(diff(time_vector)); 

% Squeeze and transpose to ensure consistent N x 4 matrix structure
soc_data = squeeze(out.out_soc.Data);
if size(soc_data, 2) ~= 4; soc_data = soc_data'; end

ctrl_data = squeeze(out.out_ctrl.Data);
if size(ctrl_data, 2) ~= 4; ctrl_data = ctrl_data'; end

% --- 3. Bypass Simulink Initialization Artifact ---
% Find the first index where SOC is actually populated (> 0)
start_idx = find(sum(soc_data, 2) > 0, 1, 'first');
if isempty(start_idx); start_idx = 1; end

% --- 4. Compute Table Metrics (Current & Energy) ---
avg_currents = zeros(1, 4);
peak_currents = zeros(1, 4);

for i = 1:4
    active_discharge = ctrl_data(ctrl_data(:, i) > 0.01, i); 
    if ~isempty(active_discharge)
        avg_currents(i) = mean(active_discharge);
        peak_currents(i) = max(active_discharge);
    else
        avg_currents(i) = 0;
        peak_currents(i) = 0;
    end
end

active_avg_currents = avg_currents(avg_currents > 0);
if isempty(active_avg_currents); active_avg_currents = 0; end

Max_Avg_Current = max(avg_currents);
Min_Avg_Current = min(active_avg_currents);
Peak_Current_Stress = max(peak_currents);

Total_Energy_Start = sum(soc_data(start_idx, :) * Capacity_Ah * Joules_per_Ah);
Total_Energy_End = sum(soc_data(end, :) * Capacity_Ah * Joules_per_Ah);
Total_Energy_Loss = Total_Energy_Start - Total_Energy_End;
SOC_avg_end = mean(soc_data(end, :)) * 100;

% --- 5. Compute Temporal Metrics ---
soc_spread = max(soc_data, [], 2) - min(soc_data, [], 2);

% Force pre-initialization spread to 100 to prevent false early triggers
valid_spread = soc_spread;
valid_spread(1:start_idx-1) = 100; 

balance_idx = find(valid_spread <= deadband, 1, 'first');

if isempty(balance_idx)
    T_balance = NaN;
else
    T_balance = time_vector(balance_idx);
end

% --- 6. Hardware Stress (Calculated via Control Matrix) ---
% Compute RMS current across all rows (dimension 1) for all 4 columns
RMS_Current_All = rms(ctrl_data, 1); 
Thermal_Loss_Joules = sum(sum(ctrl_data.^2) .* R_internal .* step_size);

% --- 7. Output Console Data ---
fprintf('\n=== ALGORITHM PERFORMANCE METRICS ===\n');
fprintf('Max Avg Discharging Current: %.3f A\n', Max_Avg_Current);
fprintf('Min Avg Discharging Current: %.3f A\n', Min_Avg_Current);
fprintf('Peak Discharging Current:    %.3f A\n', Peak_Current_Stress);
fprintf('SOC Average at End:          %.2f %%\n', SOC_avg_end);
fprintf('Total Balancing Time:        %.4f s\n', T_balance);
fprintf('Total Stored Energy (Start): %.4f J\n', Total_Energy_Start);
fprintf('Total Stored Energy (End):   %.4f J\n', Total_Energy_End);
fprintf('Total System Energy Loss:    %.4f J\n', Total_Energy_Loss);
fprintf('-------------------------------------\n');
fprintf('Cell 1 RMS Current (Stress): %.3f A\n', RMS_Current_All(1));
fprintf('Cell 2 RMS Current (Stress): %.3f A\n', RMS_Current_All(2));
fprintf('Cell 3 RMS Current (Stress): %.3f A\n', RMS_Current_All(3));
fprintf('Cell 4 RMS Current (Stress): %.3f A\n', RMS_Current_All(4));
fprintf('Battery I^2R Thermal Loss:   %.4f J\n', Thermal_Loss_Joules);
fprintf('=====================================\n');

% --- 8. Generate Report Visualizations ---

% Figure 1: SOC Convergence
figure('Name', 'SOC Convergence Profile', 'Color', 'w');
plot(time_vector, soc_data, 'LineWidth', 1.5);
hold on;
if ~isnan(T_balance)
    xline(T_balance, '--r', 'Convergence Achieved', 'LabelVerticalAlignment', 'bottom');
end
grid on;
title('State of Charge (SOC) Convergence Over Time');
xlabel('Time (Seconds)');
ylabel('State of Charge (Fraction)');
legend('Cell 1', 'Cell 2', 'Cell 3', 'Cell 4', 'Location', 'best');

% Figure 2: Control Command Chatter (Restored)
figure('Name', 'Control Algorithm Chatter', 'Color', 'w');
plot_limit_chatter = find(time_vector >= 0.015, 1, 'first'); 
if isempty(plot_limit_chatter); plot_limit_chatter = length(time_vector); end

stairs(time_vector(1:plot_limit_chatter), ctrl_data(1:plot_limit_chatter, 1), 'b', 'LineWidth', 1.5);
grid on;
title('Control Command Chatter (Cell 1)');
xlabel('Time (Seconds)');
ylabel('Commanded Target (Amps)');
ylim([-0.5 max(ctrl_data(:,1))+1]);