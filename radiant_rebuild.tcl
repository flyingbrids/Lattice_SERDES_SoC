set project_root [file dirname [file normalize [info script]]]
set radiant_dir [file join $project_root TPM_CPU]
set radiant_project [file join $radiant_dir TPM_CPU.rdf]
set builder_design_dir [file join $project_root build propel TPM_CPU TPM_CPU]
set device "LIFCL-17-9SG72C"
set performance "9_Low-Power_1.0V"

set propel_sources [list \
    [file join $builder_design_dir lib latticesemi.com ip ADC_rst 1.8.1 ADC_rst.ipx] \
    [file join $builder_design_dir lib rapiscan ip APB2Fabric 1.0.3 APB2Fabric.ipx] \
    [file join $builder_design_dir lib latticesemi.com module ahbl0 1.4.0 ahbl0.ipx] \
    [file join $builder_design_dir lib latticesemi.com module ahbl2apb0 1.2.0 ahbl2apb0.ipx] \
    [file join $builder_design_dir lib latticesemi.com module apb0 1.3.0 apb0.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip cpu0 2.8.0 cpu0.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip gpio0 1.8.1 gpio0.ipx] \
    [file join $builder_design_dir lib latticesemi.com module pll0 1.9.1 pll0.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip sync_handshake 1.8.1 sync_handshake.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip system0 2.4.0 system0.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip timer 1.4.0 timer.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip uart0 1.4.0 uart0.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip uart1 1.4.0 uart1.ipx] \
    [file join $builder_design_dir lib latticesemi.com ip uart_drive_en 1.8.1 uart_drive_en.ipx] \
    [file join $builder_design_dir TPM_CPU.v] \
    [file join $radiant_dir TPM_CPU TPM_CPU_Top.v]]

foreach source_file $propel_sources {
    if {![file isfile $source_file]} {
        error "Required Radiant source file not found: $source_file"
    }
}

set registered_sources {}
if {[file isfile $radiant_project]} {
    set project_channel [open $radiant_project r]
    set project_xml [read $project_channel]
    close $project_channel

    foreach {element source_name} [regexp -all -inline {<Source[^>]*name="([^"]+)"[^>]*>} $project_xml] {
        set normalized_registered [file normalize [file join $radiant_dir $source_name]]
        lappend registered_sources $normalized_registered
    }
}

cd $radiant_dir
if {[file isfile $radiant_project]} {
    prj_open $radiant_project
    prj_set_device -part $device -performance $performance
} else {
    error "Radiant project not found: $radiant_project"
}

set normalized_sources {}
foreach source_file $propel_sources {
    lappend normalized_sources [file normalize $source_file]
}

set legacy_lib_prefix [file normalize [file join $radiant_dir TPM_CPU lib]]
set generated_prefix [file normalize [file join $project_root build propel]]
foreach registered_source $registered_sources {
    set is_propel_generated 0
    if {[file tail $registered_source] eq "TPM_CPU.v"} {
        set is_propel_generated 1
    } elseif {[string first "$legacy_lib_prefix/" $registered_source] == 0} {
        set is_propel_generated 1
    } elseif {[string first "$generated_prefix/" $registered_source] == 0} {
        set is_propel_generated 1
    }
    if {$is_propel_generated && [lsearch -exact $normalized_sources $registered_source] < 0} {
        prj_remove_source $registered_source
    }
}

foreach source_file $propel_sources {
    set normalized_source [file normalize $source_file]
    if {[lsearch -exact $normalized_sources $normalized_source] >= 0 && [lsearch -exact $registered_sources $normalized_source] < 0} {
        prj_add_source $source_file
    }
}

prj_save

set build_ts_hex [clock format [clock seconds] -format "%m%d"] ;# 16-bit BCD MMDD (use "%H%M" for HHMM or "%d%H" for DDHH)
set ts_file [file join $radiant_dir TPM_CPU build_timestamp.vh]
set ts_channel [open $ts_file w]
puts $ts_channel "`define BUILD_TIMESTAMP 16'h$build_ts_hex"
close $ts_channel
puts "Generated build timestamp header ($build_ts_hex): $ts_file"

puts "Running synthesis, map, place-and-route, and bitstream generation..."
prj_run_bitstream -forceAll

set bitstream [file join $radiant_dir impl_1 TPM_CPU_impl_1.bit]
if {![file isfile $bitstream]} {
    error "Radiant completed without producing the expected bitstream: $bitstream"
}
puts "Bitstream generated: $bitstream"
