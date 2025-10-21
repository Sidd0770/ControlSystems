function fill_Reference_Adjustment(modelName)
    sub = [modelName '/Reference_Adjustment'];
    open_system(sub); 
    Simulink.SubSystem.deleteContents(sub);
    
    % ✅ RECREATE INPUT/OUTPUT PORTS FIRST
    add_block('simulink/Ports & Subsystems/In1', [sub '/P_ref_in'], 'Position', [30 40 60 60]);
    add_block('simulink/Ports & Subsystems/In1', [sub '/Q_ref_in'], 'Position', [30 110 60 130]);
    
    add_block('simulink/Ports & Subsystems/Out1', [sub '/P_ref_out_fast'], 'Position', [350 40 380 60]);
    add_block('simulink/Ports & Subsystems/Out1', [sub '/Q_ref_out_fast'], 'Position', [350 110 380 130]);
    
    % Rate transition to fast domain
    rtP = add_block('simulink/Signal Attributes/Rate Transition',[sub '/RT_P'],...
        'OutPortSampleTime','Ts_PCC','Position',[90 40 140 60]);
    rtQ = add_block('simulink/Signal Attributes/Rate Transition',[sub '/RT_Q'],...
        'OutPortSampleTime','Ts_PCC','Position',[90 110 140 130]);
    
    % Saturation and slew rate limiting
    satP = add_block('simulink/Discontinuities/Saturation',[sub '/Sat_P'],...
        'UpperLimit','2e5','LowerLimit','-2e5','Position',[170 40 210 60]);
    satQ = add_block('simulink/Discontinuities/Saturation',[sub '/Sat_Q'],...
        'UpperLimit','2e5','LowerLimit','-2e5','Position',[170 110 210 130]);
    
    % Simple low-pass (discrete) to smooth
    alpha = add_block('simulink/Sources/Constant',[sub '/alpha'],'Value','0.98',...
        'Position',[240 10 270 30]);
    lpfP = add_block('simulink/Discrete/Discrete Filter',[sub '/LPF_P'],...
        'Numerator','[1-0.98]','Denominator','[1 -0.98]','SampleTime','Ts_PCC','Position',[240 40 310 60]);
    lpfQ = add_block('simulink/Discrete/Discrete Filter',[sub '/LPF_Q'],...
        'Numerator','[1-0.98]','Denominator','[1 -0.98]','SampleTime','Ts_PCC','Position',[240 110 310 130]);
    
    % Connect
    add_line(sub,'P_ref_in/1','RT_P/1'); 
    add_line(sub,'RT_P/1','Sat_P/1');
    add_line(sub,'Sat_P/1','LPF_P/1');   
    add_line(sub,'LPF_P/1','P_ref_out_fast/1');
    
    add_line(sub,'Q_ref_in/1','RT_Q/1'); 
    add_line(sub,'RT_Q/1','Sat_Q/1');
    add_line(sub,'Sat_Q/1','LPF_Q/1');   
    add_line(sub,'LPF_Q/1','Q_ref_out_fast/1');
    
    Simulink.BlockDiagram.arrangeSystem(sub);
    
    disp('Reference Adjustment filled.');
end
