function create_improved_ev_model_v7()
% Programmatically creates the improved Simulink model architecture (R2025a)
% correcting port counts, signal mapping, and adding necessary scopes for validation.

    % --- 1. Model Setup and Parameters ---
    modelName = 'Improved_EV_Charging_Station_V7_Final';
    
    if bdIsLoaded(modelName)
        close_system(modelName, 0); 
    end

    new_system(modelName, 'Model');
    open_system(modelName);

    % Define time-related parameters in the base workspace
    assignin('base', 'Ts_MPC', 833 * 1e-5); % 5 minutes in hours (for schedule)
    assignin('base', 'Ts_PCC', 1e-5);     % 100 microseconds (for control)
    assignin('base', 'Eb_max', 100);      % BESS capacity (for SOC calculation)

    % Set global model parameters for fixed-step discrete simulation
    set_param(modelName, 'SolverType', 'Fixed-step');
    set_param(modelName, 'Solver', 'FixedStepDiscrete');
    set_param(modelName, 'FixedStep', 'Ts_PCC'); 
    set_param(modelName, 'StopTime', '10'); % Short time for initial test

    SUBSYSTEM_PATH = 'simulink/Ports & Subsystems/Subsystem';


    % --- 2. Create and Configure the MPC Energy Manager (Blue Block) ---
    mpc_block_name = 'MPC_Energy_Manager';
    mpc_path = [modelName, '/', mpc_block_name];
    
    add_block(SUBSYSTEM_PATH, mpc_path, ... 
        'BackgroundColor', 'blue', 'Position', [50 150 150 350]);
    set_param(mpc_path, 'Name', mpc_block_name);
    set_param(mpc_path, 'TreatAsAtomicUnit', 'on'); 
    
    % I/O Ports
    add_block('simulink/Sources/In1', [mpc_path, '/P_grid_out_meas'], 'Port', '1', 'Position', [20 50 40 70]);
    add_block('simulink/Sources/In1', [mpc_path, '/SOC_b_meas'], 'Port', '2', 'Position', [20 100 40 120]);
    add_block('simulink/Sources/In1', [mpc_path, '/EV_Ref_Data'], 'Port', '3', 'Position', [20 150 40 170]);
    add_block('simulink/Sources/In1', [mpc_path, '/P_PV_Forecast'], 'Port', '4', 'Position', [20 200 40 220]);
    add_block('simulink/Sources/In1', [mpc_path, '/BESS_Degradation_State'], 'Port', '5', 'Position', [20 250 40 270]);
    
    % Enforce Slow Rate (MPC Logic)
    add_block('simulink/Discrete/Unit Delay', [mpc_path, '/MPC_Rate_Enforcer'], ...
        'Position', [80 20 110 50], 'SampleTime', 'Ts_MPC');

    % Outputs (P_ref, Q_ref, P_grid_ref)
    p_ref_out = add_block('simulink/Sinks/Out1', [mpc_path, '/P_ref_out'], 'Port', '1', 'Position', [250 50 270 70]);
    q_ref_out = add_block('simulink/Sinks/Out1', [mpc_path, '/Q_ref_out'], 'Port', '2', 'Position', [250 100 270 120]);
    p_grid_ref_out = add_block('simulink/Sinks/Out1', [mpc_path, '/P_grid_ref'], 'Port', '3', 'Position', [250 150 270 170]);

    % Rate Transition to PCC
    rt_p = add_block('simulink/Signal Attributes/Rate Transition', [mpc_path, '/RT_P_ref'], ...
        'Position', [170 50 200 70], 'OutPortSampleTime', 'Ts_PCC');
    rt_q = add_block('simulink/Signal Attributes/Rate Transition', [mpc_path, '/RT_Q_ref'], ...
        'Position', [170 100 200 120], 'OutPortSampleTime', 'Ts_PCC');

    % Connect Rate Transitions to MPC Outputs
    add_line(mpc_path, [get_param(rt_p, 'Name'), '/1'], 'P_ref_out/1');
    add_line(mpc_path, [get_param(rt_q, 'Name'), '/1'], 'Q_ref_out/1');
    
    Simulink.BlockDiagram.arrangeSystem(mpc_path); 


    % --- 3. Reference Adjustment (Orange Block) ---
    ref_adj_block_name = 'Reference_Adjustment';
    ref_adj_path = [modelName, '/', ref_adj_block_name];
    
    add_block(SUBSYSTEM_PATH, ref_adj_path, ...
        'BackgroundColor', 'orange', 'Position', [200 150 300 350]);
    set_param(ref_adj_path, 'Name', ref_adj_block_name);

    % I/O Ports for Reference Adjustment (Input from MPC outputs)
    add_block('simulink/Sources/In1', [ref_adj_path, '/P_ref_in'], 'Port', '1', 'Position', [10 50 30 70]);
    add_block('simulink/Sources/In1', [ref_adj_path, '/Q_ref_in'], 'Port', '2', 'Position', [10 100 30 120]);
    add_block('simulink/Sinks/Out1', [ref_adj_path, '/P_ref_out_fast'], 'Port', '1', 'Position', [200 50 220 70]);
    add_block('simulink/Sinks/Out1', [ref_adj_path, '/Q_ref_out_fast'], 'Port', '2', 'Position', [200 100 220 120]);

    Simulink.BlockDiagram.arrangeSystem(ref_adj_path); 


    % --- 4. PCC Current Controller (Green Block) ---
    pcc_block_name = 'PCC_Current_Controller';
    pcc_path = [modelName, '/', pcc_block_name];
    
    add_block(SUBSYSTEM_PATH, pcc_path, ... 
        'BackgroundColor', 'green', 'Position', [550 100 750 400]);
    
    % Set parameters 
    set_param(pcc_path, 'Name', pcc_block_name);
    set_param(pcc_path, 'TreatAsAtomicUnit', 'on'); 

    % PCC Inputs (7 TOTAL INPUTS: 2 Refs + 4 Meas + 1 VDC) - CORRECTED
    add_block('simulink/Sources/In1', [pcc_path, '/P_ref_fast'], 'Port', '1', 'Position', [50 50 70 70]);
    add_block('simulink/Sources/In1', [pcc_path, '/Q_ref_fast'], 'Port', '2', 'Position', [50 100 70 120]);
    add_block('simulink/Sources/In1', [pcc_path, '/I_alpha_meas'], 'Port', '3', 'Position', [50 150 70 170]);
    add_block('simulink/Sources/In1', [pcc_path, '/I_beta_meas'], 'Port', '4', 'Position', [50 200 70 220]);
    add_block('simulink/Sources/In1', [pcc_path, '/V_alpha_meas'], 'Port', '5', 'Position', [50 250 70 270]);
    add_block('simulink/Sources/In1', [pcc_path, '/V_beta_meas'], 'Port', '6', 'Position', [50 300 70 320]);
    add_block('simulink/Sources/In1', [pcc_path, '/DC_Link_Voltage'], 'Port', '7', 'Position', [50 350 70 370]); % NEW VDC INPUT

    % PCC Output
    add_block('simulink/Sinks/Out1', [pcc_path, '/Switching_Vector_S_opt'], 'Port', '1', 'Position', [650 200 670 220]); 

    Simulink.BlockDiagram.arrangeSystem(pcc_path); 


    % --- 5. Inverter (Gray Block Modification) ---
    inverter_block_name = 'Inverter_Model';
    inverter_path = [modelName, '/', inverter_block_name];
    
    add_block(SUBSYSTEM_PATH, inverter_path, ... 
        'BackgroundColor', 'gray', 'Position', [800 100 950 400]);
    set_param(inverter_path, 'Name', inverter_block_name);
    
    % Inverter Inputs
    add_block('simulink/Sources/In1', [inverter_path, '/Switching_Vector'], 'Port', '1', 'Position', [20 200 40 220]);
    add_block('simulink/Sources/In1', [inverter_path, '/DC_Link_Voltage'], 'Port', '2', 'Position', [20 250 40 270]); 
    
    % Inverter Outputs (Measured to PCC + Power/SOC validation)
    add_block('simulink/Sinks/Out1', [inverter_path, '/I_alpha_beta'], 'Port', '1', 'Position', [200 100 220 120]);
    add_block('simulink/Sinks/Out1', [inverter_path, '/V_alpha_beta'], 'Port', '2', 'Position', [200 150 220 170]);
    add_block('simulink/Sinks/Out1', [inverter_path, '/P_grid_output'], 'Port', '3', 'Position', [200 50 220 70]); % New for scope
    add_block('simulink/Sinks/Out1', [inverter_path, '/SOC_b_output'], 'Port', '4', 'Position', [200 250 220 270]); % New for scope

    Simulink.BlockDiagram.arrangeSystem(inverter_path);

    % --- 6. Main Model Interconnections and Dummy Inputs ---
    
    % Dummy Input for MPC (PCC requires 5 inputs)
    mpc_input_const = add_block('simulink/Sources/Constant', [modelName, '/MPC_Input_Data'], ...
        'Value', '[10; 0.5; 0.9; 10; 0.1]', 'Position', [10 240 40 280]);
    
    % Demux to split the constant vector into individual input lines
    mpc_demux = add_block('simulink/Signal Routing/Demux', [modelName, '/Demux_MPC_Inputs'], ...
        'Outputs', '5', 'Position', [45 200 55 320]);
    add_line(modelName, 'MPC_Input_Data/1', 'Demux_MPC_Inputs/1');

    % Connect Demux to MPC Block (ORDERING CHECKED)
    add_line(modelName, 'Demux_MPC_Inputs/1', [mpc_block_name, '/1']); % 1. P_grid_out_meas
    add_line(modelName, 'Demux_MPC_Inputs/2', [mpc_block_name, '/2']); % 2. SOC_b_meas
    add_line(modelName, 'Demux_MPC_Inputs/3', [mpc_block_name, '/3']); % 3. EV_Ref_Data
    add_line(modelName, 'Demux_MPC_Inputs/4', [mpc_block_name, '/4']); % 4. P_PV_Forecast
    add_line(modelName, 'Demux_MPC_Inputs/5', [mpc_block_name, '/5']); % 5. BESS_Degradation_State

    % Connect MPC Outputs to Reference Adjustment Inputs
    add_line(modelName, [mpc_block_name, '/1'], [ref_adj_block_name, '/1']); 
    add_line(modelName, [mpc_block_name, '/2'], [ref_adj_block_name, '/2']); 
    
    % Connect Reference Adjustment Outputs to PCC Inputs
    add_line(modelName, [ref_adj_block_name, '/1'], [pcc_block_name, '/1']); 
    add_line(modelName, [ref_adj_block_name, '/2'], [pcc_block_name, '/2']); 
    
    % --- PCC Measurements Setup (7 inputs total) ---
    
    % Mux the 4 measurements (I_alpha, I_beta, V_alpha, V_beta) from the Inverter model
    meas_mux = add_block('simulink/Signal Routing/Mux', [modelName, '/PCC_Input_Mux_Measurements'], 'Inputs', '4', 'Position', [500 200 510 320]);
    
    % Connect Inverter Outputs to Mux Inputs (Dummy connection for I and V)
    add_block('simulink/Sources/Constant', [modelName, '/Dummy_I_alpha'], 'Value', '0', 'Position', [450 180 480 200]);
    add_block('simulink/Sources/Constant', [modelName, '/Dummy_I_beta'], 'Value', '0', 'Position', [450 220 480 240]);
    add_block('simulink/Sources/Constant', [modelName, '/Dummy_V_alpha'], 'Value', '400', 'Position', [450 260 480 280]);
    add_block('simulink/Sources/Constant', [modelName, '/Dummy_V_beta'], 'Value', '0', 'Position', [450 300 480 320]);

    add_line(modelName, 'Dummy_I_alpha/1', 'PCC_Input_Mux_Measurements/1');
    add_line(modelName, 'Dummy_I_beta/1', 'PCC_Input_Mux_Measurements/2');
    add_line(modelName, 'Dummy_V_alpha/1', 'PCC_Input_Mux_Measurements/3');
    add_line(modelName, 'Dummy_V_beta/1', 'PCC_Input_Mux_Measurements/4');
    
    % Demux to connect the 4-signal Mux output to PCC ports 3, 4, 5, 6
    meas_demux = add_block('simulink/Signal Routing/Demux', [modelName, '/Demux_PCC_Measurements'], ...
        'Outputs', '4', 'Position', [545 200 555 320]);
    add_line(modelName, 'PCC_Input_Mux_Measurements/1', 'Demux_PCC_Measurements/1');
    
    % Connect Demux to PCC inputs (PCC ports 3 to 6)
    add_line(modelName, 'Demux_PCC_Measurements/1', [pcc_block_name, '/3']); % I_alpha_meas
    add_line(modelName, 'Demux_PCC_Measurements/2', [pcc_block_name, '/4']); % I_beta_meas
    add_line(modelName, 'Demux_PCC_Measurements/3', [pcc_block_name, '/5']); % V_alpha_meas
    add_line(modelName, 'Demux_PCC_Measurements/4', [pcc_block_name, '/6']); % V_beta_meas

    % Connect DC Link Voltage (Port 7) - CORRECTED
    dc_const = add_block('simulink/Sources/Constant', [modelName, '/DC_Link_Voltage_Const'], 'Value', '800', 'Position', [500 350 530 380]);
    add_line(modelName, 'DC_Link_Voltage_Const/1', [pcc_block_name, '/7']); % Connects to the new Port 7

    % Connect PCC Output (Switching Vector) to Inverter Input
    add_line(modelName, [pcc_block_name, '/1'], [inverter_block_name, '/1']); 

    % Connect DC Link Voltage Constant to Inverter DC-Link Input
    add_line(modelName, 'DC_Link_Voltage_Const/1', [inverter_block_name, '/2'], 'autorouting', 'on');

    % --- 7. Scope Placement (Validation) ---
    
    % Scope 1: Switching Vector (Current validation scope)
    scope1 = add_block('simulink/Sinks/Scope', [modelName, '/PCC_Switch_Output_Scope'], 'Position', [760 250 790 280]);
    add_line(modelName, [pcc_block_name, '/1'], 'PCC_Switch_Output_Scope/1');

    % Scope 2: Power Tracking (End-to-end performance validation)
    scope2 = add_block('simulink/Sinks/Scope', [modelName, '/Power_Tracking_Scope'], 'Position', [350 50 380 80], 'NumInputPorts', '2');
    add_line(modelName, [mpc_block_name, '/3'], 'Power_Tracking_Scope/1'); % P_grid_ref
    % This scope requires the Inverter to output power. We'll use a dummy output line from the Inverter for now.
    add_line(modelName, [inverter_block_name, '/3'], 'Power_Tracking_Scope/2'); % P_grid_output

    % Scope 3: SOC Evolution (Energy Management validation)
    scope3 = add_block('simulink/Sinks/Scope', [modelName, '/SOC_Evolution_Scope'], 'Position', [350 200 380 230], 'NumInputPorts', '2');
    add_line(modelName, [mpc_block_name, '/2'], 'SOC_Evolution_Scope/1'); % SOC_b_meas (Input to MPC, should be BESS SOC)
    add_line(modelName, [inverter_block_name, '/4'], 'SOC_Evolution_Scope/2'); % SOC_b_output

    % Final arrangement and save
    Simulink.BlockDiagram.arrangeSystem(modelName);
    save_system(modelName, [modelName, '.slx']);
    disp(['Successfully created the improved model architecture: "', modelName, '.slx"']);

end