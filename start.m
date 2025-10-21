% Define all workspace variables first
Ts_MPC = 833 * 1e-5;   
Ts_PCC = 1e-5;         
Kq = 0.1;              
Pmax = 2e5;            
Pmin = -2e5;           
Eb_max = 100e3;        

modelName = 'Improved_EV_Charging_Station_V7_Final'; 

% Open existing model (don't delete it)
open_system(modelName);

% Only update the subsystem internals
fill_MPC_Energy_Manager(modelName);
fill_Reference_Adjustment(modelName);
fill_Inverter_Model(modelName);


disp('✅ Model updated with inputs!');
