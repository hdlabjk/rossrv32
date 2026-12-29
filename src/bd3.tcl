
################################################################
# This is a generated script based on design: bd3
#
# Though there are limitations about the generated script,
# the main purpose of this utility is to make learning
# IP Integrator Tcl commands easier.
################################################################

namespace eval _tcl {
proc get_script_folder {} {
   set script_path [file normalize [info script]]
   set script_folder [file dirname $script_path]
   return $script_folder
}
}
variable script_folder
set script_folder [_tcl::get_script_folder]

################################################################
# Check if script is running in correct Vivado version.
################################################################
set scripts_vivado_version 2025.2
set current_vivado_version [version -short]

if { [string first $scripts_vivado_version $current_vivado_version] == -1 } {
   puts ""
   if { [string compare $scripts_vivado_version $current_vivado_version] > 0 } {
      catch {common::send_gid_msg -ssname BD::TCL -id 2042 -severity "ERROR" " This script was generated using Vivado <$scripts_vivado_version> and is being run in <$current_vivado_version> of Vivado. Sourcing the script failed since it was created with a future version of Vivado."}

   } else {
     catch {common::send_gid_msg -ssname BD::TCL -id 2041 -severity "ERROR" "This script was generated using Vivado <$scripts_vivado_version> and is being run in <$current_vivado_version> of Vivado. Please run the script in Vivado <$scripts_vivado_version> then open the design in Vivado <$current_vivado_version>. Upgrade the design by running \"Tools => Report => Report IP Status...\", then run write_bd_tcl to create an updated script."}

   }

   return 1
}

################################################################
# START
################################################################

# To test this script, run the following commands from Vivado Tcl console:
# source bd3_script.tcl


# The design that will be created by this Tcl script contains the following 
# module references:
# picorv32_wrap, glue_reset_inv, glue_mem_dec, picorv32_axi_adapter_wrap

# Please add the sources of those modules before sourcing this Tcl script.

# If there is no project opened, this script will create a
# project, but make sure you do not have an existing project
# <./myproj/project_1.xpr> in the current working folder.

set list_projs [get_projects -quiet]
if { $list_projs eq "" } {
   create_project project_1 myproj -part xc7a100tcsg324-1
   set_property BOARD_PART digilentinc.com:arty-a7-100:part0:1.1 [current_project]
}


# CHANGE DESIGN NAME HERE
variable design_name
set design_name bd3

# If you do not already have an existing IP Integrator design open,
# you can create a design using the following command:
#    create_bd_design $design_name

# Creating design if needed
set errMsg ""
set nRet 0

set cur_design [current_bd_design -quiet]
set list_cells [get_bd_cells -quiet]

if { ${design_name} eq "" } {
   # USE CASES:
   #    1) Design_name not set

   set errMsg "Please set the variable <design_name> to a non-empty value."
   set nRet 1

} elseif { ${cur_design} ne "" && ${list_cells} eq "" } {
   # USE CASES:
   #    2): Current design opened AND is empty AND names same.
   #    3): Current design opened AND is empty AND names diff; design_name NOT in project.
   #    4): Current design opened AND is empty AND names diff; design_name exists in project.

   if { $cur_design ne $design_name } {
      common::send_gid_msg -ssname BD::TCL -id 2001 -severity "INFO" "Changing value of <design_name> from <$design_name> to <$cur_design> since current design is empty."
      set design_name [get_property NAME $cur_design]
   }
   common::send_gid_msg -ssname BD::TCL -id 2002 -severity "INFO" "Constructing design in IPI design <$cur_design>..."

} elseif { ${cur_design} ne "" && $list_cells ne "" && $cur_design eq $design_name } {
   # USE CASES:
   #    5) Current design opened AND has components AND same names.

   set errMsg "Design <$design_name> already exists in your project, please set the variable <design_name> to another value."
   set nRet 1
} elseif { [get_files -quiet ${design_name}.bd] ne "" } {
   # USE CASES: 
   #    6) Current opened design, has components, but diff names, design_name exists in project.
   #    7) No opened design, design_name exists in project.

   set errMsg "Design <$design_name> already exists in your project, please set the variable <design_name> to another value."
   set nRet 2

} else {
   # USE CASES:
   #    8) No opened design, design_name not in project.
   #    9) Current opened design, has components, but diff names, design_name not in project.

   common::send_gid_msg -ssname BD::TCL -id 2003 -severity "INFO" "Currently there is no design <$design_name> in project, so creating one..."

   create_bd_design $design_name

   common::send_gid_msg -ssname BD::TCL -id 2004 -severity "INFO" "Making design <$design_name> as current_bd_design."
   current_bd_design $design_name

}

common::send_gid_msg -ssname BD::TCL -id 2005 -severity "INFO" "Currently the variable <design_name> is equal to \"$design_name\"."

if { $nRet != 0 } {
   catch {common::send_gid_msg -ssname BD::TCL -id 2006 -severity "ERROR" $errMsg}
   return $nRet
}

set bCheckIPsPassed 1
##################################################################
# CHECK IPs
##################################################################
set bCheckIPs 1
if { $bCheckIPs == 1 } {
   set list_check_ips "\ 
xilinx.com:ip:clk_wiz:6.0\
xilinx.com:ip:proc_sys_reset:5.0\
xilinx.com:ip:blk_mem_gen:8.4\
xilinx.com:ip:smartconnect:1.0\
xilinx.com:ip:axi_bram_ctrl:4.1\
"

   set list_ips_missing ""
   common::send_gid_msg -ssname BD::TCL -id 2011 -severity "INFO" "Checking if the following IPs exist in the project's IP catalog: $list_check_ips ."

   foreach ip_vlnv $list_check_ips {
      set ip_obj [get_ipdefs -all $ip_vlnv]
      if { $ip_obj eq "" } {
         lappend list_ips_missing $ip_vlnv
      }
   }

   if { $list_ips_missing ne "" } {
      catch {common::send_gid_msg -ssname BD::TCL -id 2012 -severity "ERROR" "The following IPs are not found in the IP Catalog:\n  $list_ips_missing\n\nResolution: Please add the repository containing the IP(s) to the project." }
      set bCheckIPsPassed 0
   }

}

##################################################################
# CHECK Modules
##################################################################
set bCheckModules 1
if { $bCheckModules == 1 } {
   set list_check_mods "\ 
picorv32_wrap\
glue_reset_inv\
glue_mem_dec\
picorv32_axi_adapter_wrap\
"

   set list_mods_missing ""
   common::send_gid_msg -ssname BD::TCL -id 2020 -severity "INFO" "Checking if the following modules exist in the project's sources: $list_check_mods ."

   foreach mod_vlnv $list_check_mods {
      if { [can_resolve_reference $mod_vlnv] == 0 } {
         lappend list_mods_missing $mod_vlnv
      }
   }

   if { $list_mods_missing ne "" } {
      catch {common::send_gid_msg -ssname BD::TCL -id 2021 -severity "ERROR" "The following module(s) are not found in the project: $list_mods_missing" }
      common::send_gid_msg -ssname BD::TCL -id 2022 -severity "INFO" "Please add source files for the missing module(s) above."
      set bCheckIPsPassed 0
   }
}

if { $bCheckIPsPassed != 1 } {
  common::send_gid_msg -ssname BD::TCL -id 2023 -severity "WARNING" "Will not continue with creation of design due to the error(s) above."
  return 3
}

##################################################################
# DESIGN PROCs
##################################################################



# Procedure to create entire design; Provide argument to make
# procedure reusable. If parentCell is "", will use root.
proc create_root_design { parentCell } {

  variable script_folder
  variable design_name

  if { $parentCell eq "" } {
     set parentCell [get_bd_cells /]
  }

  # Get object for parentCell
  set parentObj [get_bd_cells $parentCell]
  if { $parentObj == "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2090 -severity "ERROR" "Unable to find parent cell <$parentCell>!"}
     return
  }

  # Make sure parentObj is hier blk
  set parentType [get_property TYPE $parentObj]
  if { $parentType ne "hier" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2091 -severity "ERROR" "Parent <$parentObj> has TYPE = <$parentType>. Expected to be <hier>."}
     return
  }

  # Save current instance; Restore later
  set oldCurInst [current_bd_instance .]

  # Set parent object as current
  current_bd_instance $parentObj


  # Create interface ports

  # Create ports
  set sys_clock [ create_bd_port -dir I -type clk -freq_hz 100000000 sys_clock ]
  set_property -dict [ list \
   CONFIG.PHASE {0.0} \
 ] $sys_clock
  set reset [ create_bd_port -dir I -type rst reset ]
  set_property -dict [ list \
   CONFIG.POLARITY {ACTIVE_LOW} \
 ] $reset

  # Create instance: cpu, and set properties
  set block_name picorv32_wrap
  set block_cell_name cpu
  if { [catch {set cpu [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $cpu eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: clk_wiz_0, and set properties
  set clk_wiz_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz:6.0 clk_wiz_0 ]
  set_property -dict [list \
    CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {200.000} \
    CONFIG.CLK_IN1_BOARD_INTERFACE {sys_clock} \
    CONFIG.RESET_TYPE {ACTIVE_HIGH} \
    CONFIG.USE_BOARD_FLOW {true} \
    CONFIG.USE_LOCKED {true} \
    CONFIG.USE_RESET {true} \
  ] $clk_wiz_0


  # Create instance: rst_sys, and set properties
  set rst_sys [ create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst_sys ]
  set_property -dict [list \
    CONFIG.RESET_BOARD_INTERFACE {reset} \
    CONFIG.USE_BOARD_FLOW {true} \
  ] $rst_sys


  # Create instance: reset_inv, and set properties
  set block_name glue_reset_inv
  set block_cell_name reset_inv
  if { [catch {set reset_inv [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $reset_inv eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: rami, and set properties
  set rami [ create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen:8.4 rami ]
  set_property -dict [list \
    CONFIG.Coe_File {c:/cygwin64/home/kikkawa/src/rossrv32/src/rami.coe} \
    CONFIG.Enable_32bit_Address {false} \
    CONFIG.Enable_A {Use_ENA_Pin} \
    CONFIG.Fill_Remaining_Memory_Locations {true} \
    CONFIG.Load_Init_File {true} \
    CONFIG.Memory_Type {Single_Port_RAM} \
    CONFIG.Read_Width_A {32} \
    CONFIG.Register_PortA_Output_of_Memory_Core {false} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
    CONFIG.Remaining_Memory_Locations {0000006f} \
    CONFIG.Use_Byte_Write_Enable {false} \
    CONFIG.Use_RSTA_Pin {false} \
    CONFIG.Write_Depth_A {1024} \
    CONFIG.Write_Width_A {32} \
    CONFIG.use_bram_block {Stand_Alone} \
  ] $rami


  # Create instance: ramd, and set properties
  set ramd [ create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen:8.4 ramd ]
  set_property -dict [list \
    CONFIG.Byte_Size {8} \
    CONFIG.Coe_File {c:/cygwin64/home/kikkawa/src/rossrv32/src/ramd.coe} \
    CONFIG.Enable_32bit_Address {false} \
    CONFIG.Enable_A {Use_ENA_Pin} \
    CONFIG.Fill_Remaining_Memory_Locations {true} \
    CONFIG.Load_Init_File {true} \
    CONFIG.Memory_Type {Single_Port_RAM} \
    CONFIG.Read_Width_A {32} \
    CONFIG.Register_PortA_Output_of_Memory_Core {false} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
    CONFIG.Remaining_Memory_Locations {00000000} \
    CONFIG.Use_Byte_Write_Enable {true} \
    CONFIG.Use_RSTA_Pin {false} \
    CONFIG.Write_Depth_A {1024} \
    CONFIG.Write_Width_A {32} \
    CONFIG.use_bram_block {Stand_Alone} \
  ] $ramd


  # Create instance: mem_dec, and set properties
  set block_name glue_mem_dec
  set block_cell_name mem_dec
  if { [catch {set mem_dec [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $mem_dec eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: axi_adapter, and set properties
  set block_name picorv32_axi_adapter_wrap
  set block_cell_name axi_adapter
  if { [catch {set axi_adapter [create_bd_cell -type module -reference $block_name $block_cell_name] } errmsg] } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   } elseif { $axi_adapter eq "" } {
     catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
     return 1
   }
  
  # Create instance: axi_smc, and set properties
  set axi_smc [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 axi_smc ]
  set_property -dict [list \
    CONFIG.NUM_MI {7} \
    CONFIG.NUM_SI {1} \
  ] $axi_smc


  # Create instance: rama_ctrl, and set properties
  set rama_ctrl [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl:4.1 rama_ctrl ]
  set_property -dict [list \
    CONFIG.PROTOCOL {AXI4LITE} \
    CONFIG.SINGLE_PORT_BRAM {1} \
  ] $rama_ctrl


  # Create instance: rama, and set properties
  set rama [ create_bd_cell -type ip -vlnv xilinx.com:ip:blk_mem_gen:8.4 rama ]
  set_property -dict [list \
    CONFIG.Memory_Type {Single_Port_RAM} \
    CONFIG.Register_PortA_Output_of_Memory_Core {false} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {false} \
    CONFIG.use_bram_block {BRAM_Controller} \
  ] $rama


  # Create interface connections
  connect_bd_intf_net -intf_net axi_adapter_M_AXI [get_bd_intf_pins axi_adapter/M_AXI] [get_bd_intf_pins axi_smc/S00_AXI]
  connect_bd_intf_net -intf_net axi_smc_M00_AXI [get_bd_intf_pins axi_smc/M00_AXI] [get_bd_intf_pins rama_ctrl/S_AXI]
  connect_bd_intf_net -intf_net rama_ctrl_BRAM_PORTA [get_bd_intf_pins rama_ctrl/BRAM_PORTA] [get_bd_intf_pins rama/BRAM_PORTA]

  # Create port connections
  connect_bd_net -net axi_adapter_mem_rdata  [get_bd_pins axi_adapter/mem_rdata] \
  [get_bd_pins mem_dec/axi_mem_rdata]
  connect_bd_net -net axi_adapter_mem_ready  [get_bd_pins axi_adapter/mem_ready] \
  [get_bd_pins mem_dec/axi_mem_ready]
  connect_bd_net -net clk_wiz_0_clk_out1  [get_bd_pins clk_wiz_0/clk_out1] \
  [get_bd_pins rst_sys/slowest_sync_clk] \
  [get_bd_pins axi_smc/aclk] \
  [get_bd_pins rama_ctrl/s_axi_aclk] \
  [get_bd_pins rami/clka] \
  [get_bd_pins ramd/clka] \
  [get_bd_pins axi_adapter/clk] \
  [get_bd_pins cpu/clk] \
  [get_bd_pins mem_dec/clk]
  connect_bd_net -net clk_wiz_0_locked  [get_bd_pins clk_wiz_0/locked] \
  [get_bd_pins rst_sys/dcm_locked]
  connect_bd_net -net cpu_mem_addr  [get_bd_pins cpu/mem_addr] \
  [get_bd_pins axi_adapter/mem_addr] \
  [get_bd_pins mem_dec/mem_addr]
  connect_bd_net -net cpu_mem_instr  [get_bd_pins cpu/mem_instr] \
  [get_bd_pins axi_adapter/mem_instr]
  connect_bd_net -net cpu_mem_la_addr  [get_bd_pins cpu/mem_la_addr] \
  [get_bd_pins mem_dec/mem_la_addr]
  connect_bd_net -net cpu_mem_la_read  [get_bd_pins cpu/mem_la_read] \
  [get_bd_pins mem_dec/mem_la_read]
  connect_bd_net -net cpu_mem_la_wdata  [get_bd_pins cpu/mem_la_wdata] \
  [get_bd_pins mem_dec/mem_la_wdata]
  connect_bd_net -net cpu_mem_la_write  [get_bd_pins cpu/mem_la_write] \
  [get_bd_pins mem_dec/mem_la_write]
  connect_bd_net -net cpu_mem_la_wstrb  [get_bd_pins cpu/mem_la_wstrb] \
  [get_bd_pins mem_dec/mem_la_wstrb]
  connect_bd_net -net cpu_mem_valid  [get_bd_pins cpu/mem_valid] \
  [get_bd_pins mem_dec/mem_valid]
  connect_bd_net -net cpu_mem_wdata  [get_bd_pins cpu/mem_wdata] \
  [get_bd_pins axi_adapter/mem_wdata]
  connect_bd_net -net cpu_mem_wstrb  [get_bd_pins cpu/mem_wstrb] \
  [get_bd_pins axi_adapter/mem_wstrb]
  connect_bd_net -net mem_dec_axi_mem_valid  [get_bd_pins mem_dec/axi_mem_valid] \
  [get_bd_pins axi_adapter/mem_valid]
  connect_bd_net -net mem_dec_mem_rdata  [get_bd_pins mem_dec/mem_rdata] \
  [get_bd_pins cpu/mem_rdata]
  connect_bd_net -net mem_dec_mem_ready  [get_bd_pins mem_dec/mem_ready] \
  [get_bd_pins cpu/mem_ready]
  connect_bd_net -net mem_dec_ramd_addr  [get_bd_pins mem_dec/ramd_addr] \
  [get_bd_pins ramd/addra]
  connect_bd_net -net mem_dec_ramd_din  [get_bd_pins mem_dec/ramd_din] \
  [get_bd_pins ramd/dina]
  connect_bd_net -net mem_dec_ramd_en  [get_bd_pins mem_dec/ramd_en] \
  [get_bd_pins ramd/ena]
  connect_bd_net -net mem_dec_ramd_we  [get_bd_pins mem_dec/ramd_we] \
  [get_bd_pins ramd/wea]
  connect_bd_net -net mem_dec_rami_addr  [get_bd_pins mem_dec/rami_addr] \
  [get_bd_pins rami/addra]
  connect_bd_net -net mem_dec_rami_din  [get_bd_pins mem_dec/rami_din] \
  [get_bd_pins rami/dina]
  connect_bd_net -net mem_dec_rami_en  [get_bd_pins mem_dec/rami_en] \
  [get_bd_pins rami/ena]
  connect_bd_net -net mem_dec_rami_we  [get_bd_pins mem_dec/rami_we] \
  [get_bd_pins rami/wea]
  connect_bd_net -net ramd_douta  [get_bd_pins ramd/douta] \
  [get_bd_pins mem_dec/ramd_dout]
  connect_bd_net -net rami_douta  [get_bd_pins rami/douta] \
  [get_bd_pins mem_dec/rami_dout]
  connect_bd_net -net reset_1  [get_bd_ports reset] \
  [get_bd_pins rst_sys/ext_reset_in] \
  [get_bd_pins reset_inv/resetn_in]
  connect_bd_net -net reset_inv_reset_out  [get_bd_pins reset_inv/reset_out] \
  [get_bd_pins clk_wiz_0/reset]
  connect_bd_net -net rst_sys_peripheral_aresetn  [get_bd_pins rst_sys/peripheral_aresetn] \
  [get_bd_pins axi_smc/aresetn] \
  [get_bd_pins rama_ctrl/s_axi_aresetn] \
  [get_bd_pins axi_adapter/resetn] \
  [get_bd_pins cpu/resetn] \
  [get_bd_pins mem_dec/resetn]
  connect_bd_net -net sys_clock_1  [get_bd_ports sys_clock] \
  [get_bd_pins clk_wiz_0/clk_in1]

  # Create address segments
  assign_bd_address -offset 0x80000000 -range 0x00001000 -target_address_space [get_bd_addr_spaces axi_adapter/M_AXI] [get_bd_addr_segs rama_ctrl/S_AXI/Mem0] -force


  # Restore current instance
  current_bd_instance $oldCurInst

  save_bd_design
}
# End of create_root_design()


##################################################################
# MAIN FLOW
##################################################################

create_root_design ""


common::send_gid_msg -ssname BD::TCL -id 2053 -severity "WARNING" "This Tcl script was generated from a block design that has not been validated. It is possible that design <$design_name> may result in errors during validation."

