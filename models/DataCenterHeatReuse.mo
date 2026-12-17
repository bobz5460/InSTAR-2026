within ;
model DataCenterHeatReuse
  "Heat recovery network with four district heating branches"
  import SI = Modelica.Units.SI;
  package Medium = Buildings.Media.Water;

  model DistrictBranch
    "Two transmission pipes, a circulation pump and a district heating substation"
    import SI = Modelica.Units.SI;
    package Medium = Buildings.Media.Water;

    parameter SI.Length pipe_length_m(min=0) "One-way route length";
    parameter SI.HeatFlowRate design_peak_demand_W(min=0) "District peak heating load";
    parameter SI.HeatFlowRate heat_pump_capacity_W(min=0)=design_peak_demand_W;
    parameter SI.HeatFlowRate backup_heater_capacity_W(min=0)=design_peak_demand_W;
    parameter Real nominal_COP(min=1, unit="1");
    parameter SI.Efficiency backup_heater_efficiency(min=0, max=1)=0.90;
    parameter SI.Efficiency circulation_pump_efficiency(min=0, max=1)=0.70
      "Combined pump and motor efficiency";
    parameter SI.AbsolutePressure district_pressure_Pa=800000;
    parameter SI.PressureDifference condenser_pressure_drop_Pa=30000;
    parameter SI.PressureDifference evaporator_pressure_drop_Pa=30000;
    parameter SI.PressureDifference recovery_exchanger_pressure_drop_Pa=30000
      "Design pressure drop on the shared exchanger's transmission side";

    parameter SI.Temperature nominal_evaporator_outlet_K=296.15;
    parameter SI.Temperature nominal_district_supply_K=343.15;
    parameter SI.TemperatureDifference nominal_evaporator_drop_K(min=0)=14;
    parameter SI.TemperatureDifference nominal_condenser_rise_K(min=0)=25;
    parameter SI.SpecificHeatCapacity design_water_cp_J_kgK=4184
      "Water heat capacity used to size nominal flows";
    parameter SI.MassFlowRate nominal_recovery_flow_kg_s=
      heat_pump_capacity_W*(1 - 1/nominal_COP)/
      (design_water_cp_J_kgK*nominal_evaporator_drop_K);
    parameter SI.MassFlowRate nominal_district_flow_kg_s=
      heat_pump_capacity_W/(design_water_cp_J_kgK*nominal_condenser_rise_K);

    parameter SI.Velocity nominal_pipe_velocity_m_s=1.5
      "Velocity used to size the default pipe diameter";
    parameter SI.Density design_water_density_kg_m3=1000;
    parameter SI.Diameter pipe_inner_diameter_m=
      sqrt(4*nominal_recovery_flow_kg_s/
        (Modelica.Constants.pi*design_water_density_kg_m3*nominal_pipe_velocity_m_s));
    parameter SI.Length pipe_insulation_thickness_m=0.10;
    parameter SI.ThermalConductivity pipe_insulation_conductivity_W_mK=0.026;
    parameter SI.Length pipe_roughness_m=2.5e-5;

    input SI.Temperature ground_temperature_K;
    input SI.MassFlowRate recovery_mass_flow_kg_s(min=0);
    input SI.MassFlowRate district_mass_flow_kg_s(min=0);
    input SI.Temperature return_temperature_K;
    input Real heat_pump_command(min=0, max=1, unit="1");
    input Real backup_heat_command(min=0, max=1, unit="1");

    Modelica.Fluid.Interfaces.FluidPort_a sourceIn(redeclare package Medium=Medium)
      annotation (Placement(transformation(extent={{-126,-6},{-114,6}}),
        iconTransformation(extent={{-106,38},{-94,50}})));
    Modelica.Fluid.Interfaces.FluidPort_b sourceOut(redeclare package Medium=Medium)
      annotation (Placement(transformation(extent={{-126,-76},{-114,-64}}),
        iconTransformation(extent={{-106,-50},{-94,-38}})));

    Buildings.Fluid.Movers.FlowControlled_m_flow circulationPump(
      redeclare package Medium=Medium,
      m_flow_nominal=nominal_recovery_flow_kg_s,
      m_flow_in=recovery_mass_flow_kg_s,
      dp_nominal=supplyPipe.dp_nominal + returnPipe.dp_nominal
        + evaporator_pressure_drop_Pa + recovery_exchanger_pressure_drop_Pa,
      per(
        powerOrEfficiencyIsHydraulic=false,
        etaHydMet=Buildings.Fluid.Movers.BaseClasses.Types.HydraulicEfficiencyMethod.Efficiency_VolumeFlowRate,
        efficiency(V_flow={0}, eta={circulation_pump_efficiency})),
      energyDynamics=Modelica.Fluid.Types.Dynamics.SteadyState,
      allowFlowReversal=false,
      addPowerToMedium=false,
      use_riseTime=false)
      annotation (Placement(transformation(extent={{-102,-10},{-82,10}})));

    // Stored heat lets the pipes exchange heat with the ground during zero flow.
    Buildings.Fluid.FixedResistances.Pipe supplyPipe(
      redeclare package Medium=Medium,
      length=pipe_length_m,
      diameter=pipe_inner_diameter_m,
      roughness=pipe_roughness_m,
      thicknessIns=pipe_insulation_thickness_m,
      lambdaIns=pipe_insulation_conductivity_W_mK,
      m_flow_nominal=nominal_recovery_flow_kg_s,
      nSeg=1,
      energyDynamics=Modelica.Fluid.Types.Dynamics.FixedInitial,
      allowFlowReversal=false)
      annotation (Placement(transformation(extent={{-64,-10},{-44,10}})));

    Buildings.Fluid.FixedResistances.Pipe returnPipe(
      redeclare package Medium=Medium,
      length=pipe_length_m,
      diameter=pipe_inner_diameter_m,
      roughness=pipe_roughness_m,
      thicknessIns=pipe_insulation_thickness_m,
      lambdaIns=pipe_insulation_conductivity_W_mK,
      m_flow_nominal=nominal_recovery_flow_kg_s,
      nSeg=1,
      energyDynamics=Modelica.Fluid.Types.Dynamics.FixedInitial,
      allowFlowReversal=false)
      annotation (Placement(transformation(extent={{-44,-80},{-64,-60}})));

    Modelica.Thermal.HeatTransfer.Sources.PrescribedTemperature ground(
      T=ground_temperature_K)
      annotation (Placement(transformation(extent={{-96,-44},{-76,-24}})));

    Buildings.Fluid.HeatPumps.Carnot_y heatPump(
      redeclare package Medium1=Medium,
      redeclare package Medium2=Medium,
      use_eta_Carnot_nominal=false,
      COP_nominal=nominal_COP,
      P_nominal=heat_pump_capacity_W/nominal_COP,
      TCon_nominal=nominal_district_supply_K,
      TEva_nominal=nominal_evaporator_outlet_K,
      dTCon_nominal=nominal_condenser_rise_K,
      dTEva_nominal=-nominal_evaporator_drop_K,
      m1_flow_nominal=nominal_district_flow_kg_s,
      m2_flow_nominal=nominal_recovery_flow_kg_s,
      dp1_nominal=condenser_pressure_drop_Pa,
      dp2_nominal=evaporator_pressure_drop_Pa,
      allowFlowReversal1=false,
      allowFlowReversal2=false,
      y=heat_pump_command)
      "Water-to-water heat pump containing the district evaporator and condenser"
      annotation (Placement(transformation(extent={{0,-10},{20,10}})));

    Buildings.Fluid.Sources.MassFlowSource_T districtReturn(
      redeclare package Medium=Medium,
      nPorts=1,
      use_m_flow_in=true,
      use_T_in=true,
      m_flow_in=district_mass_flow_kg_s,
      T_in=return_temperature_K)
      annotation (Placement(transformation(extent={{-58,26},{-38,46}})));

    Buildings.Fluid.HeatExchangers.HeaterCooler_u backupHeater(
      redeclare package Medium=Medium,
      Q_flow_nominal=backup_heater_capacity_W,
      m_flow_nominal=nominal_district_flow_kg_s,
      dp_nominal=0,
      energyDynamics=Modelica.Fluid.Types.Dynamics.SteadyState,
      allowFlowReversal=false,
      u=backup_heat_command)
      annotation (Placement(transformation(extent={{42,26},{62,46}})));

    Buildings.Fluid.Sources.Boundary_pT districtSupply(
      redeclare package Medium=Medium,
      nPorts=1,
      p=district_pressure_Pa)
      annotation (Placement(transformation(extent={{108,26},{88,46}})));

    output SI.HeatFlowRate supply_pipe_heat_loss_W=-supplyPipe.heatPort.Q_flow;
    output SI.HeatFlowRate return_pipe_heat_loss_W=-returnPipe.heatPort.Q_flow;
    output SI.HeatFlowRate recovered_heat_W=-heatPump.QEva_flow;
    output SI.HeatFlowRate data_center_heat_extracted_W=
      recovered_heat_W + supply_pipe_heat_loss_W + return_pipe_heat_loss_W;
    output SI.Power backup_input_power_W=backupHeater.Q_flow/backup_heater_efficiency;
    output SI.Temperature district_supply_temperature_K=
      Medium.temperature(Medium.setState_phX(
        districtSupply.ports[1].p, inStream(districtSupply.ports[1].h_outflow), Medium.X_default));

  equation
    connect(sourceIn, circulationPump.port_a)
      annotation (Line(points={{-120,0},{-102,0}}, color={0,127,255}));
    connect(circulationPump.port_b, supplyPipe.port_a)
      annotation (Line(points={{-82,0},{-64,0}}, color={0,127,255}));
    connect(supplyPipe.port_b, heatPump.port_a2)
      annotation (Line(points={{-44,0},{-27,0},{-27,-24},{32,-24},{32,-6},{20,-6}}, color={0,127,255}));
    connect(heatPump.port_b2, returnPipe.port_a)
      annotation (Line(points={{0,-6},{-14,-6},{-14,-70},{-44,-70}}, color={0,127,255}));
    connect(returnPipe.port_b, sourceOut)
      annotation (Line(points={{-64,-70},{-120,-70}}, color={0,127,255}));
    connect(supplyPipe.heatPort, ground.port)
      annotation (Line(points={{-54,5},{-54,16},{-73,16},{-73,-34},{-76,-34}}, color={191,0,0}));
    connect(returnPipe.heatPort, ground.port)
      annotation (Line(points={{-54,-65},{-54,-34},{-76,-34}}, color={191,0,0}));
    connect(districtReturn.ports[1], heatPump.port_a1)
      annotation (Line(points={{-38,36},{-7,36},{-7,6},{0,6}}, color={0,127,255}));
    connect(heatPump.port_b1, backupHeater.port_a)
      annotation (Line(points={{20,6},{37,6},{37,36},{42,36}}, color={0,127,255}));
    connect(backupHeater.port_b, districtSupply.ports[1])
      annotation (Line(points={{62,36},{88,36}}, color={0,127,255}));

    annotation (
      Icon(graphics={
        Rectangle(extent={{-100,70},{100,-70}}, lineColor={0,127,255},
          fillColor={235,245,252}, fillPattern=FillPattern.Solid),
        Text(extent={{-100,112},{100,78}}, textString="%name"),
        Text(extent={{-88,28},{88,-28}}, textString="Heat pump substation")}),
      Diagram(coordinateSystem(extent={{-130,-84},{120,58}}, preserveAspectRatio=false)));
  end DistrictBranch;

  parameter SI.Power data_center_electrical_capacity_W=60e6 "Data center design electrical load";
  parameter Real recoverable_heat_fraction(min=0, max=1, unit="1")=0.80;
  parameter SI.HeatFlowRate recoverable_heat_capacity_W=
    data_center_electrical_capacity_W*recoverable_heat_fraction
    "Design limit for external allocation";
  parameter Real nominal_COP(min=1, unit="1")=4;
  parameter SI.AbsolutePressure data_center_pressure_Pa=800000;
  parameter SI.AbsolutePressure transmission_pressure_Pa=800000;
  parameter SI.Efficiency heat_exchanger_effectiveness(min=0, max=1)=0.8;
  parameter SI.PressureDifference coolant_exchanger_pressure_drop_Pa=30000;
  parameter SI.PressureDifference transmission_exchanger_pressure_drop_Pa=30000;
  parameter SI.TemperatureDifference nominal_coolant_temperature_drop_K(min=0)=14;
  parameter SI.MassFlowRate nominal_coolant_flow_kg_s=
    recoverable_heat_capacity_W/(4184*nominal_coolant_temperature_drop_K)
    "Nominal server coolant flow derived from recoverable heat and the coolant temperature drop";

  // District index order: office/commercial, schools/institutions, residential, mixed.
  parameter SI.Length pipe_length_m[4]={500,1000,2000,4000};
  parameter SI.HeatFlowRate design_peak_demand_W[4]={12e6,14e6,18e6,12e6};

  input SI.Temperature coolant_return_temperature_K(start=310.15)
    "Warm coolant returning from servers and entering the recovery exchanger";
  input SI.MassFlowRate coolant_mass_flow_kg_s(min=0, start=0)
    "Server coolant flow through the recovery exchanger";
  input SI.Temperature ground_temperature_K(start=285.15);
  input SI.MassFlowRate recovery_mass_flow_kg_s[4](each min=0, each start=0)
    "Transmission pump flow commands";
  input SI.MassFlowRate district_mass_flow_kg_s[4](each min=0, each start=0)
    "Flow supplied by each district return boundary";
  input SI.Temperature return_temperature_K[4](each start=318.15)
    "District heating return water temperatures";
  input Real heat_pump_command[4](each min=0, each max=1, each unit="1", each start=0)
    "Fractions of nominal compressor power";
  input Real backup_heat_command[4](each min=0, each max=1, each unit="1", each start=0)
    "Fractions of nominal backup heating capacity";

  Buildings.Fluid.Sources.MassFlowSource_T warmServerCoolant(
    redeclare package Medium=Medium,
    nPorts=1,
    use_m_flow_in=true,
    use_T_in=true,
    m_flow_in=coolant_mass_flow_kg_s,
    T_in=coolant_return_temperature_K)
    "Warm coolant from the servers"
    annotation (Placement(transformation(extent={{-111,-40},{-91,-20}})));

  Buildings.Fluid.Sources.Boundary_pT cooledServerCoolant(
    redeclare package Medium=Medium,
    nPorts=1,
    p=data_center_pressure_Pa)
    "Cooled water returning to the servers"
    annotation (Placement(transformation(extent={{-111,20},{-91,40}})));

  Buildings.Fluid.HeatExchangers.ConstantEffectiveness heatRecoveryExchanger(
    redeclare package Medium1=Medium,
    redeclare package Medium2=Medium,
    eps=heat_exchanger_effectiveness,
    m1_flow_nominal=nominal_coolant_flow_kg_s,
    m2_flow_nominal=officeAndCommercial.nominal_recovery_flow_kg_s
      + schoolsAndInstitutions.nominal_recovery_flow_kg_s
      + residential.nominal_recovery_flow_kg_s
      + hotelsHealthcareAndResidential.nominal_recovery_flow_kg_s,
    dp1_nominal=coolant_exchanger_pressure_drop_Pa,
    dp2_nominal=transmission_exchanger_pressure_drop_Pa,
    allowFlowReversal1=false,
    allowFlowReversal2=false)
    "Water-to-water exchanger between server coolant and the transmission loop"
    annotation (Placement(transformation(origin={-56,0}, extent={{-15,-15},{15,15}}, rotation=90)));

  Buildings.Fluid.Sources.Boundary_pT transmissionPressureReference(
    redeclare package Medium=Medium,
    nPorts=1,
    p=transmission_pressure_Pa)
    "Pressure reference for the closed transmission water loop"
    annotation (Placement(transformation(extent={{-37,-114},{-17,-94}})));

  DistrictBranch officeAndCommercial(
    pipe_length_m=pipe_length_m[1],
    design_peak_demand_W=design_peak_demand_W[1],
    nominal_COP=nominal_COP,
    recovery_exchanger_pressure_drop_Pa=transmission_exchanger_pressure_drop_Pa,
    ground_temperature_K=ground_temperature_K,
    recovery_mass_flow_kg_s=recovery_mass_flow_kg_s[1],
    district_mass_flow_kg_s=district_mass_flow_kg_s[1],
    return_temperature_K=return_temperature_K[1],
    heat_pump_command=heat_pump_command[1],
    backup_heat_command=backup_heat_command[1])
    annotation (Placement(transformation(extent={{45,68},{77,100}})));

  DistrictBranch schoolsAndInstitutions(
    pipe_length_m=pipe_length_m[2],
    design_peak_demand_W=design_peak_demand_W[2],
    nominal_COP=nominal_COP,
    recovery_exchanger_pressure_drop_Pa=transmission_exchanger_pressure_drop_Pa,
    ground_temperature_K=ground_temperature_K,
    recovery_mass_flow_kg_s=recovery_mass_flow_kg_s[2],
    district_mass_flow_kg_s=district_mass_flow_kg_s[2],
    return_temperature_K=return_temperature_K[2],
    heat_pump_command=heat_pump_command[2],
    backup_heat_command=backup_heat_command[2])
    annotation (Placement(transformation(extent={{45,12},{77,44}})));

  DistrictBranch residential(
    pipe_length_m=pipe_length_m[3],
    design_peak_demand_W=design_peak_demand_W[3],
    nominal_COP=nominal_COP,
    recovery_exchanger_pressure_drop_Pa=transmission_exchanger_pressure_drop_Pa,
    ground_temperature_K=ground_temperature_K,
    recovery_mass_flow_kg_s=recovery_mass_flow_kg_s[3],
    district_mass_flow_kg_s=district_mass_flow_kg_s[3],
    return_temperature_K=return_temperature_K[3],
    heat_pump_command=heat_pump_command[3],
    backup_heat_command=backup_heat_command[3])
    annotation (Placement(transformation(extent={{45,-44},{77,-12}})));

  DistrictBranch hotelsHealthcareAndResidential(
    pipe_length_m=pipe_length_m[4],
    design_peak_demand_W=design_peak_demand_W[4],
    nominal_COP=nominal_COP,
    recovery_exchanger_pressure_drop_Pa=transmission_exchanger_pressure_drop_Pa,
    ground_temperature_K=ground_temperature_K,
    recovery_mass_flow_kg_s=recovery_mass_flow_kg_s[4],
    district_mass_flow_kg_s=district_mass_flow_kg_s[4],
    return_temperature_K=return_temperature_K[4],
    heat_pump_command=heat_pump_command[4],
    backup_heat_command=backup_heat_command[4])
    annotation (Placement(transformation(extent={{45,-100},{77,-68}})));

  output SI.HeatFlowRate heat_exchanger_heat_W=heatRecoveryExchanger.Q2_flow
    "Net heat transferred from server coolant to the transmission loop";
  output SI.HeatFlowRate data_center_heat_extracted_W[4]=
    {officeAndCommercial.data_center_heat_extracted_W,
     schoolsAndInstitutions.data_center_heat_extracted_W,
     residential.data_center_heat_extracted_W,
     hotelsHealthcareAndResidential.data_center_heat_extracted_W}
    "Heat drawn from the data center, including net pipe losses";
  output SI.HeatFlowRate recovered_heat_W[4]=
    {officeAndCommercial.recovered_heat_W,
     schoolsAndInstitutions.recovered_heat_W,
     residential.recovered_heat_W,
     hotelsHealthcareAndResidential.recovered_heat_W}
    "Heat extracted at the heat pump evaporators";
  output SI.HeatFlowRate heat_pump_heat_W[4]=
    {officeAndCommercial.heatPump.QCon_flow,
     schoolsAndInstitutions.heatPump.QCon_flow,
     residential.heatPump.QCon_flow,
     hotelsHealthcareAndResidential.heatPump.QCon_flow}
    "Heat added to the district water by the heat pumps";
  output SI.HeatFlowRate supply_pipe_heat_loss_W[4]=
    {officeAndCommercial.supply_pipe_heat_loss_W,
     schoolsAndInstitutions.supply_pipe_heat_loss_W,
     residential.supply_pipe_heat_loss_W,
     hotelsHealthcareAndResidential.supply_pipe_heat_loss_W}
    "Heat flowing from the supply pipes to ground";
  output SI.HeatFlowRate return_pipe_heat_loss_W[4]=
    {officeAndCommercial.return_pipe_heat_loss_W,
     schoolsAndInstitutions.return_pipe_heat_loss_W,
     residential.return_pipe_heat_loss_W,
     hotelsHealthcareAndResidential.return_pipe_heat_loss_W}
    "Heat flowing from the return pipes to ground";
  output SI.HeatFlowRate backup_heat_W[4]=
    {officeAndCommercial.backupHeater.Q_flow,
     schoolsAndInstitutions.backupHeater.Q_flow,
     residential.backupHeater.Q_flow,
     hotelsHealthcareAndResidential.backupHeater.Q_flow}
    "Heat added to the district water by the backup heaters";
  output SI.Power backup_input_power_W[4]=
    {officeAndCommercial.backup_input_power_W,
     schoolsAndInstitutions.backup_input_power_W,
     residential.backup_input_power_W,
     hotelsHealthcareAndResidential.backup_input_power_W}
    "Fuel or electrical input to the backup heaters";
  output SI.Power heat_pump_power_W[4]=
    {officeAndCommercial.heatPump.P,
     schoolsAndInstitutions.heatPump.P,
     residential.heatPump.P,
     hotelsHealthcareAndResidential.heatPump.P}
    "Heat pump compressor electric power";
  output SI.Power circulation_power_W[4]=
    {officeAndCommercial.circulationPump.P,
     schoolsAndInstitutions.circulationPump.P,
     residential.circulationPump.P,
     hotelsHealthcareAndResidential.circulationPump.P}
    "Transmission circulation pump electric power";
  output Real heat_pump_COP[4]=
    {officeAndCommercial.heatPump.COP,
     schoolsAndInstitutions.heatPump.COP,
     residential.heatPump.COP,
     hotelsHealthcareAndResidential.heatPump.COP}
    "Temperature-dependent heat pump COP";
  output SI.Temperature district_supply_temperature_K[4]=
    {officeAndCommercial.district_supply_temperature_K,
     schoolsAndInstitutions.district_supply_temperature_K,
     residential.district_supply_temperature_K,
     hotelsHealthcareAndResidential.district_supply_temperature_K}
    "Water temperature delivered at each district";

equation
  connect(warmServerCoolant.ports[1], heatRecoveryExchanger.port_a1)
    annotation (Line(points={{-91,-30},{-65,-30},{-65,-15}}, color={0,127,255}));
  connect(heatRecoveryExchanger.port_b1, cooledServerCoolant.ports[1])
    annotation (Line(points={{-65,15},{-65,30},{-91,30}}, color={0,127,255}));
  connect(transmissionPressureReference.ports[1], heatRecoveryExchanger.port_a2)
    annotation (Line(points={{-17,-104},{14,-104},{14,48},{-47,48},{-47,15}}, color={0,127,255}));
  connect(heatRecoveryExchanger.port_b2, officeAndCommercial.sourceIn)
    annotation (Line(points={{-47,-15},{-12,-15},{-12,91},{45,91}}, color={0,127,255}));
  connect(officeAndCommercial.sourceOut, heatRecoveryExchanger.port_a2)
    annotation (Line(points={{45,77},{14,77},{14,48},{-47,48},{-47,15}}, color={0,127,255}));
  connect(heatRecoveryExchanger.port_b2, schoolsAndInstitutions.sourceIn)
    annotation (Line(points={{-47,-15},{-12,-15},{-12,35},{45,35}}, color={0,127,255}));
  connect(schoolsAndInstitutions.sourceOut, heatRecoveryExchanger.port_a2)
    annotation (Line(points={{45,21},{14,21},{14,48},{-47,48},{-47,15}}, color={0,127,255}));
  connect(heatRecoveryExchanger.port_b2, residential.sourceIn)
    annotation (Line(points={{-47,-15},{-12,-15},{-12,-21},{45,-21}}, color={0,127,255}));
  connect(residential.sourceOut, heatRecoveryExchanger.port_a2)
    annotation (Line(points={{45,-35},{14,-35},{14,48},{-47,48},{-47,15}}, color={0,127,255}));
  connect(heatRecoveryExchanger.port_b2, hotelsHealthcareAndResidential.sourceIn)
    annotation (Line(points={{-47,-15},{-12,-15},{-12,-77},{45,-77}}, color={0,127,255}));
  connect(hotelsHealthcareAndResidential.sourceOut, heatRecoveryExchanger.port_a2)
    annotation (Line(points={{45,-91},{14,-91},{14,48},{-47,48},{-47,15}}, color={0,127,255}));

  annotation (
    uses(Modelica(version="4.1.0"), Buildings(version="14.0.0")),
    Diagram(coordinateSystem(extent={{-122,-128},{108,126}}, preserveAspectRatio=false),
      graphics={Text(extent={{-88,-40},{-24,-52}}, textString="Heat recovery exchanger")}),
    Documentation(info="<html>
<p>The server coolant and transmission water exchange heat through the shared
<code>heatRecoveryExchanger</code> in the top-level diagram. Ideal water
boundaries represent the server coolant system and district loads. Each district
branch has one supply pipe, one return pipe, a transmission pump, a heat pump
with an internal evaporator and condenser, and a prescribed-output backup heater.</p>
<p>District array order is office/commercial, schools/institutions, residential,
then hotels/healthcare/residential. The available data center heat and district
heating demand are external constraints. Compare
<code>heat_exchanger_heat_W</code> with available heat when allocating
recovery. Match district heating demand using <code>heat_pump_heat_W</code>
and <code>backup_heat_W</code>. Command positive water flow on the affected sides
whenever a heater or heat pump transfers heat.</p>
</html>"));
end DataCenterHeatReuse;
