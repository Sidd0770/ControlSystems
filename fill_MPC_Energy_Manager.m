function fill_MPC_Energy_Manager(modelName)
    % Ensure that Ts_MPC and Ts_PCC are defined in the workspace
    % Define Ts_MPC and Ts_PCC in the workspace before running the function
    
    % Your code to configure the MPC subsystem
    sub = [modelName, '/MPC_Energy_Manager'];
    
    % Open the subsystem
    open_system(sub);
    
    % Clear existing connections and blocks
    Simulink.SubSystem.deleteContents(sub);
    
    % Recreate input/output ports
    add_block('simulink/Ports & Subsystems/In1', [sub '/EV_Ref_Data'], 'Position', [50 40 80 60]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/P_PV_Forecast'], 'Position', [50 90 80 110]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/SOC_b_meas'], 'Position', [50 140 80 160]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/BESS_Degradation_State'], 'Position', [50 190 80 210]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/P_grid_out_meas'], 'Position', [50 240 80 260]);
    
    add_block('simulink/Ports & Subsystems/Out1', [sub '/P_ref_out'], 'Position', [500 140 530 160]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/Q_ref_out'], 'Position', [500 220 530 240]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/P_grid_ref'], 'Position', [500 80 530 100]);
    
    % --- Constants & gains (tunable placeholders) ---
    add_block('simulink/Sources/Constant', [sub '/K_cost'], 'Value', '0.8', 'Position', [120 40 150 60]);
    add_block('simulink/Sources/Constant', [sub '/K_soc'], 'Value', '0.4', 'Position', [120 90 150 110]);
    add_block('simulink/Sources/Constant', [sub '/K_pv'], 'Value', '0.6', 'Position', [120 140 150 160]);
    add_block('simulink/Sources/Constant', [sub '/K_degrad'], 'Value', '0.2', 'Position', [120 190 150 210]);
    add_block('simulink/Sources/Constant', [sub '/Pmax'], 'Value', '2e5', 'Position', [120 240 150 260]); % 200 kW cap
    
    % --- Basic "objective": encourage PV usage, meet EV req, penalize low SOC ---
    add_block('simulink/Math Operations/Sum', [sub '/Sum_Pref'], 'Inputs', '+---', 'Position', [220 120 245 180]);
    add_block('simulink/Discontinuities/Saturation', [sub '/Sat_P'], 'UpperLimit', 'Pmax', 'LowerLimit', '-Pmax', 'Position', [280 140 320 170]);
    
    % Q reference -> simple VAR support: keep V by countering P/V coupling (placeholder)
    add_block('simulink/Sources/Constant', [sub '/Kq'], 'Value', '0.1', 'Position', [220 220 245 240]);
    add_block('simulink/Math Operations/Gain', [sub '/Gain_Q'], 'Gain', 'Kq', 'Position', [280 220 320 240]);
    
    % ZOH to enforce slow rate on all three outputs
    add_block('simulink/Discrete/Zero-Order Hold', [sub '/ZOH_P'], 'SampleTime', 'Ts_MPC', 'Position', [360 145 410 165]);
    add_block('simulink/Discrete/Zero-Order Hold', [sub '/ZOH_Q'], 'SampleTime', 'Ts_MPC', 'Position', [360 225 410 245]);
    
    % Creating additional blocks for SOC calculation
    add_block('simulink/Sources/Constant', [sub '/One'], 'Value', '1', 'Position', [120 300 150 320]);
    add_block('simulink/Math Operations/Subtract', [sub '/OneMinusSOC'], 'Position', [180 310 210 330]);
    
    % Wire objective
    add_line(sub, 'EV_Ref_Data/1', 'Sum_Pref/1');            % +
    add_line(sub, 'P_PV_Forecast/1', 'Sum_Pref/2');          % -
    add_line(sub, 'One/1', 'OneMinusSOC/1');
    add_line(sub, 'SOC_b_meas/1', 'OneMinusSOC/2');
    add_line(sub, 'OneMinusSOC/1', 'Sum_Pref/3');            % -(1-SOC)
    add_line(sub, 'BESS_Degradation_State/1', 'Sum_Pref/4'); % -
    
    % Routing and connecting for P reference output
    add_line(sub, 'Sum_Pref/1', 'Sat_P/1');
    add_line(sub, 'Sat_P/1', 'ZOH_P/1');
    add_line(sub, 'ZOH_P/1', 'P_ref_out/1');
    
    % Q path: use P_grid_out_meas to set small reactive support
    add_line(sub, 'P_grid_out_meas/1', 'Gain_Q/1');
    add_line(sub, 'Gain_Q/1', 'ZOH_Q/1');
    add_line(sub, 'ZOH_Q/1', 'Q_ref_out/1');
    
    % Also expose P_grid_ref (same as P_ref_out here; can differ in full MPC)
    add_block('simulink/Signal Routing/Goto', [sub '/gotoP'], 'GotoTag', 'Pref', 'Position', [430 140 460 160]);
    add_block('simulink/Signal Routing/From', [sub '/fromP'], 'GotoTag', 'Pref', 'Position', [430 80 460 100]);
    add_line(sub, 'ZOH_P/1', 'gotoP/1');
    add_line(sub, 'fromP/1', 'P_grid_ref/1');
    
    % Arrange the system blocks
    Simulink.BlockDiagram.arrangeSystem(sub);
    
    disp('MPC Energy Manager filled.');
end
