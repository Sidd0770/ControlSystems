function fill_Inverter_Model(modelName)
    sub = [modelName '/Inverter_Model'];
    open_system(sub); 
    Simulink.SubSystem.deleteContents(sub);
    
    % ✅ RECREATE INPUT/OUTPUT PORTS FIRST
    add_block('simulink/Ports & Subsystems/In1', [sub '/Switching_Vector'], 'Position', [30 180 60 200]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/DC_Link_Voltage'], 'Position', [30 240 60 260]);
    
    add_block('simulink/Ports & Subsystems/Out1', [sub '/I_alpha_beta'], 'Position', [420 180 450 200]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/V_alpha_beta'], 'Position', [420 300 450 320]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/P_grid_output'], 'Position', [540 190 570 210]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/SOC_b_output'], 'Position', [680 185 710 205]);
    
    % Parameters
    Lgrid = '2e-3';   % H
    Rgrid = '0.2';    % Ohm
    Ts    = 'Ts_PCC';
    
    % Split inputs
    dem = add_block('simulink/Signal Routing/Demux',[sub '/Demux_S'],...
        'Outputs','2','Position',[80 180 90 230]);
    
    % Build simple voltage synthesis: V = (Vdc/2)*S
    gainV = add_block('simulink/Math Operations/Product',[sub '/V_synth'],...
        'Position',[140 190 175 210]);
    half  = add_block('simulink/Math Operations/Gain',[sub '/Half'],...
        'Gain','0.5','Position',[110 240 135 260]);
    
    % Discrete RL grid for each axis
    % α-axis
    intA = add_block('simulink/Discrete/Discrete-Time Integrator',[sub '/Int_i_alpha'],...
        'gainval',['Ts_PCC/(' Lgrid ')'],'InitialCondition','0','SampleTime',Ts,...
        'Position',[260 150 320 180]);
    subA = add_block('simulink/Math Operations/Sum',[sub '/Sum_alpha'],...
        'Inputs','+-','Position',[210 155 235 175]);
    gainRA= add_block('simulink/Math Operations/Gain',[sub '/R_i_alpha'],...
        'Gain',Rgrid,'Position',[170 120 200 140]);
    
    % β-axis
    intB = add_block('simulink/Discrete/Discrete-Time Integrator',[sub '/Int_i_beta'],...
        'gainval',['Ts_PCC/(' Lgrid ')'],'InitialCondition','0','SampleTime',Ts,...
        'Position',[260 230 320 260]);
    subB = add_block('simulink/Math Operations/Sum',[sub '/Sum_beta'],...
        'Inputs','+-','Position',[210 235 235 255]);
    gainRB= add_block('simulink/Math Operations/Gain',[sub '/R_i_beta'],...
        'Gain',Rgrid,'Position',[170 200 200 220]);
    
    % Outputs I,V mux
    muxI = add_block('simulink/Signal Routing/Mux',[sub '/Mux_I'],'Inputs','2',...
        'Position',[360 180 380 230]);
    muxV = add_block('simulink/Signal Routing/Mux',[sub '/Mux_V'],'Inputs','2',...
        'Position',[200 300 220 350]);
    
    % Power p = vα iα + vβ iβ
    prodA= add_block('simulink/Math Operations/Product',[sub '/pA'],...
        'Position',[420 160 450 180]);
    prodB= add_block('simulink/Math Operations/Product',[sub '/pB'],...
        'Position',[420 220 450 240]);
    sumP = add_block('simulink/Math Operations/Sum',[sub '/pSum'],...
        'Inputs','++','Position',[480 190 505 210]);
    
    % ✅ Add negative gain BEFORE integrator for SOC depletion
    negGain = add_block('simulink/Math Operations/Gain',[sub '/Neg_P'],...
        'Gain','-1','Position',[515 188 535 212]);
    
    % SOC integrator: SOC(k+1)=SOC(k) - Ts * P / Eb_max
    % Use positive gain value, negation handled by Neg_P block
    socInt= add_block('simulink/Discrete/Discrete-Time Integrator',[sub '/SOC_Int'],...
        'gainval','Ts_PCC/Eb_max','InitialCondition','0.6','SampleTime',Ts,...
        'Position',[560 185 600 215]);
    satSOC= add_block('simulink/Discontinuities/Saturation',[sub '/Sat_SOC'],...
        'UpperLimit','1','LowerLimit','0','Position',[620 185 660 215]);
    
    % Wire inputs
    add_line(sub,'Switching_Vector/1','Demux_S/1');
    add_line(sub,'DC_Link_Voltage/1','Half/1');
    add_line(sub,'Half/1','V_synth/1');
    add_line(sub,'Demux_S/1','V_synth/2');
    
    % α path
    add_line(sub,'V_synth/1','Sum_alpha/1');
    add_line(sub,'Sum_alpha/1','Int_i_alpha/1');
    add_line(sub,'Int_i_alpha/1','R_i_alpha/1');
    add_line(sub,'R_i_alpha/1','Sum_alpha/2');
    add_line(sub,'Int_i_alpha/1','Mux_I/1');
    
    % β path
    vdup = add_block('simulink/Signal Routing/Goto',[sub '/Vgoto'],'GotoTag','Vs',...
        'Position',[190 185 210 205]);
    vfrm = add_block('simulink/Signal Routing/From',[sub '/Vfrom'],'GotoTag','Vs',...
        'Position',[140 260 160 280]);
    add_line(sub,'V_synth/1','Vgoto/1');
    add_line(sub,'Vfrom/1','Sum_beta/1');
    add_line(sub,'Sum_beta/1','Int_i_beta/1');
    add_line(sub,'Int_i_beta/1','R_i_beta/1');
    add_line(sub,'R_i_beta/1','Sum_beta/2');
    add_line(sub,'Int_i_beta/1','Mux_I/2');
    
    % V output
    add_line(sub,'V_synth/1','Mux_V/1'); 
    add_line(sub,'Vfrom/1','Mux_V/2');
    
    % Power calculation
    add_line(sub,'V_synth/1','pA/1');   
    add_line(sub,'Int_i_alpha/1','pA/2');
    add_line(sub,'Vfrom/1','pB/1');   
    add_line(sub,'Int_i_beta/1','pB/2');
    add_line(sub,'pA/1','pSum/1');    
    add_line(sub,'pB/1','pSum/2');
    
    % ✅ SOC path with negative gain block
    add_line(sub,'pSum/1','Neg_P/1');
    add_line(sub,'Neg_P/1','SOC_Int/1'); 
    add_line(sub,'SOC_Int/1','Sat_SOC/1');
    
    % Expose ports
    add_line(sub,'Mux_I/1','I_alpha_beta/1');
    add_line(sub,'Mux_V/1','V_alpha_beta/1');
    add_line(sub,'pSum/1','P_grid_output/1');
    add_line(sub,'Sat_SOC/1','SOC_b_output/1');
    
    Simulink.BlockDiagram.arrangeSystem(sub);
    
    disp('Inverter Model filled.');
end
