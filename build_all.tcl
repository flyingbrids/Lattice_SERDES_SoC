set project_root [file dirname [file normalize [info script]]]

proc get_install_root {environment_name default_path} {
    if {[info exists ::env($environment_name)] && $::env($environment_name) ne ""} {
        return [file normalize $::env($environment_name)]
    }
    return [file normalize $default_path]
}

proc require_file {path description} {
    if {![file isfile $path]} {
        error "$description not found: $path"
    }
}

proc run_tool {description executable script} {
    puts "\n=== $description ==="
    flush stdout
    if {[catch {exec $executable $script >@stdout 2>@stderr} message options]} {
        puts stderr "$description failed: $message"
        return -options $options $message
    }
}

proc write_xcf_file {xcf_path bitstream_path} {
    set bit_norm [file normalize $bitstream_path]
    set bit_time [clock format [file mtime $bit_norm] -format "%m/%d/%y %H:%M:%S"]

    set ch [open $xcf_path w]
    puts $ch "<?xml version='1.0' encoding='utf-8' ?>"
    puts $ch "<!DOCTYPE\t\tispXCF\tSYSTEM\t\"IspXCF.dtd\" >"
    puts $ch "<ispXCF version=\"R2025.2\">"
    puts $ch "\t<Comment></Comment>"
    puts $ch "\t<Chain>"
    puts $ch "\t\t<Comm>JTAG</Comm>"
    puts $ch "\t\t<Device>"
    puts $ch "\t\t\t<SelectedProg value=\"TRUE\"/>"
    puts $ch "\t\t\t<Pos>1</Pos>"
    puts $ch "\t\t\t<Vendor>Lattice</Vendor>"
    puts $ch "\t\t\t<Family>LIFCL</Family>"
    puts $ch "\t\t\t<Name>LIFCL-17</Name>"
    puts $ch "\t\t\t<IDCode>0x010f0043</IDCode>"
    puts $ch "\t\t\t<Package>All</Package>"
    puts $ch "\t\t\t<PON>LIFCL-17</PON>"
    puts $ch "\t\t\t<Bypass>"
    puts $ch "\t\t\t\t<InstrLen>8</InstrLen>"
    puts $ch "\t\t\t\t<InstrVal>11111111</InstrVal>"
    puts $ch "\t\t\t\t<BScanLen>1</BScanLen>"
    puts $ch "\t\t\t\t<BScanVal>0</BScanVal>"
    puts $ch "\t\t\t</Bypass>"
    puts $ch "\t\t\t<File>$bit_norm</File>"
    puts $ch "\t\t\t<FileTime>$bit_time</FileTime>"
    puts $ch "\t\t\t<MemoryType>Static Random Access Memory (SRAM)</MemoryType>"
    puts $ch "\t\t\t<Operation>Fast Configuration</Operation>"
    puts $ch "\t\t\t<Option>"
    puts $ch "\t\t\t\t<SVFVendor>JTAG STANDARD</SVFVendor>"
    puts $ch "\t\t\t\t<IOState>HighZ</IOState>"
    puts $ch "\t\t\t\t<PreloadLength>362</PreloadLength>"
    puts $ch "\t\t\t\t<IOVectorData>0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF</IOVectorData>"
    puts $ch "\t\t\t\t<SVFProcessor>SVF Processor</SVFProcessor>"
    puts $ch "\t\t\t\t<Usercode>0x00000000</Usercode>"
    puts $ch "\t\t\t\t<AccessMode>Direct Programming</AccessMode>"
    puts $ch "\t\t\t</Option>"
    puts $ch "\t\t</Device>"
    puts $ch "\t</Chain>"
    puts $ch "\t<ProjectOptions>"
    puts $ch "\t\t<Program>SEQUENTIAL</Program>"
    puts $ch "\t\t<Process>ENTIRED CHAIN</Process>"
    puts $ch "\t\t<OperationOverride>No Override</OperationOverride>"
    puts $ch "\t\t<StartTAP>TLR</StartTAP>"
    puts $ch "\t\t<EndTAP>TLR</EndTAP>"
    puts $ch "\t\t<VerifyUsercode value=\"FALSE\"/>"
    puts $ch "\t\t<TCKDelay>3</TCKDelay>"
    puts $ch "\t</ProjectOptions>"
    puts $ch "\t<CableOptions>"
    puts $ch "\t\t<CableName>USB2</CableName>"
    puts $ch "\t\t<PortAdd>FTUSB-0</PortAdd>"
    puts $ch "\t\t</CableOptions>"
    puts $ch "</ispXCF>"
    close $ch
}

set skip_program 0
foreach arg $argv {
    if {$arg eq "--no-program"} {
        set skip_program 1
    }
}

set propel_home [get_install_root PROPEL_HOME "C:/lscc/propel/2025.1"]
set radiant_home [get_install_root RADIANT_HOME "C:/lscc/radiant/2025.2"]
set sdk_root [file join $propel_home sdk]
set make_executable [file join $sdk_root build_tools bin make.exe]
set propel_executable [file join $propel_home builder rtf bin nt64 propelbldc.exe]
set radiant_executable [file join $radiant_home bin nt64 radiantc.exe]
set pgr_executable [file join $radiant_home programmer bin nt64 pgrcmd.exe]
set firmware_project [file join $project_root riscv_mc_helloworld]
set firmware_makefile [file join $firmware_project Makefile]
set propel_script [file join $project_root propel_rebuild.tcl]
set radiant_script [file join $project_root radiant_rebuild.tcl]

require_file $make_executable "Propel SDK make utility"
require_file $propel_executable "Propel Builder console"
require_file $radiant_executable "Radiant console"
require_file $firmware_makefile "Firmware Makefile"
require_file $propel_script "Propel recreation script"
require_file $radiant_script "Radiant build script"

set ::env(PROPEL_HOME) $propel_home
set ::env(RADIANT_HOME) $radiant_home
cd $project_root

puts "\n=== RISC-V firmware build ==="
flush stdout
set original_directory [pwd]
cd $firmware_project
set make_status [catch {exec $make_executable all >@stdout 2>@stderr} make_message make_options]
cd $original_directory
if {$make_status} {
    puts stderr "RISC-V firmware build failed: $make_message"
    return -options $make_options $make_message
}

set firmware_mem [file join $firmware_project build riscv_mc_helloworld.mem]
require_file $firmware_mem "Generated SDK memory image"

run_tool "Propel design recreation and RTL generation" $propel_executable $propel_script

set generated_project [file join $project_root build propel TPM_CPU]
set generated_design [file join $generated_project TPM_CPU TPM_CPU.sbx]
set generated_rtl [file join $generated_project TPM_CPU TPM_CPU.v]
set generated_marker [file join $generated_project .generated_by_propel_rebuild]
foreach generated_file [list $generated_design $generated_rtl $generated_marker] {
    require_file $generated_file "Expected Propel output"
}

run_tool "Radiant synthesis through bitstream generation" $radiant_executable $radiant_script

set bitstream [file join $project_root TPM_CPU impl_1 TPM_CPU_impl_1.bit]
require_file $bitstream "Radiant bitstream"
puts "\nBuild completed successfully: $bitstream"

if {$skip_program} {
    puts "\n=== FPGA programming skipped (--no-program) ==="
    return
}

set xcf_file ""
foreach xcf_candidate [list \
    [file join $project_root TPM_CPU source impl_1.xcf] \
    [file join $project_root TPM_CPU impl_1 impl_1.xcf]] {
    if {[file isfile $xcf_candidate]} {
        set xcf_file $xcf_candidate
        break
    }
}

if {$xcf_file eq ""} {
    set xcf_file [file join $project_root TPM_CPU impl_1 TPM_CPU_impl_1.xcf]
    write_xcf_file $xcf_file $bitstream
    puts "\nGenerated XCF programming file: $xcf_file"
}

if {![file isfile $pgr_executable]} {
    puts "\n=== FPGA programming skipped ==="
    puts "Radiant Programmer executable not found: $pgr_executable"
} else {
    set pgr_log [file join $project_root TPM_CPU impl_1 TPM_CPU_pgr.log]
    puts "\n=== FPGA programming ==="
    puts "Using XCF file: $xcf_file"
    flush stdout
    if {[catch {exec $pgr_executable -infile $xcf_file -logfile $pgr_log >@stdout 2>@stderr} pgr_message]} {
        puts stderr "FPGA programming did not complete (FPGA or cable may be unavailable): $pgr_message"
        if {[file isfile $pgr_log]} {
            puts stderr "Programmer log: $pgr_log"
        }
    } else {
        puts "FPGA programmed successfully using: $xcf_file"
    }
}
