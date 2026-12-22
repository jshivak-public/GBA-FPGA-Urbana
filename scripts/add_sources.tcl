# Source from an open Vivado project. Original IP and constraints are required.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength [get_projects -quiet]] == 0} {
    error "Open an Urbana Vivado project before sourcing this script."
}
set bios [file join $root rtl core gba_bios.vhd]
if {![file isfile $bios]} {
    error "Missing local gba_bios.vhd; see docs/build.md."
}
set mem_files [list SyncFifo.vhd SyncRam.vhd SyncRamDual.vhd SyncRamDualByteEnable.vhd SyncRamDualNotPow2.vhd]
set core [glob -nocomplain [file join $root rtl core *.vhd]]
set platform [concat [glob -nocomplain [file join $root rtl platform *.sv]] [glob -nocomplain [file join $root rtl platform *.vhd]]]
foreach path [concat $core $platform] {
    if {[llength [get_files -quiet $path]] == 0} {
        add_files -norecurse $path
    }
    set file_obj [get_files $path]
    set name [file tail $path]
    if {[lsearch -exact $mem_files $name] >= 0} {
        set_property library MEM $file_obj
    } elseif {$name in {Common.vhd SDCard.vhd}} {
        set_property library XESS $file_obj
    } elseif {[file extension $path] eq ".vhd"} {
        set_property library xil_defaultlib $file_obj
    }
}
set_property top gba_urbana_top [current_fileset]
update_compile_order -fileset sources_1
puts "Imported GBA HDL. Confirm required IP and constraints before synthesis."
