# Open the saved raycaster project in Vivado.
# From the repository root: vivado -mode gui -source vivado/open_gui.tcl

set project_file [file join [file dirname [info script]] project hardware-raycaster-pynq.xpr]
if {![file isfile $project_file]} {
    error "Raycaster project is missing. Run build.tcl from the vivado directory first."
}
open_project $project_file
