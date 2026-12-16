# Source-controlled SoC build (`TPM_CPU`)

The checked-in Tcl first builds `riscv_mc_helloworld` with the Propel SDK `Makefile`, then recreates the `TPM_CPU` Propel Builder design with that firmware image loaded into `system0`, and finally runs Radiant through bitstream generation.

Keep `.gitignore`, this document, `build_all.tcl`, `propel_rebuild.tcl`, `radiant_rebuild.tcl`, custom IP under `propel_ip_local/rapiscan_ip_APB_register_1.0.3/`, `TPM_CPU/.socproject`, `TPM_CPU/TPM_CPU.rdf`, `TPM_CPU/TPM_CPU1.sty`, `TPM_CPU/TPM_CPU/TPM_CPU_Top.v`, the HDL/IP/constraints/Reveal/simulation sources under `TPM_CPU/source/`, the simulation scripts under `TPM_CPU/SoC_simulation/` (`run_sim.ps1`, `SOC_simulation.f`, `sim_para.tcl`, `wave.do`, `SOC_simulation.spf`), and the SDK project metadata and sources under `riscv_mc_helloworld/`. Do not check in `.sbx` files, `build/`, `propel_ip_local/latticesemi.com_*/`, `TPM_CPU/impl_1/`, `TPM_CPU/sge/`, `TPM_CPU/verification/`, `TPM_CPU/TPM_CPU_tcr.dir/`, `TPM_CPU/SoC_simulation/qrun.out/`, `*.wlf`, `*.log`, `transcript`, generated `TPM_CPU/TPM_CPU/lib/` outputs, or SDK `Debug/` / `build/` outputs.

`propel_rebuild.tcl` uses the built-in `riscv_mc`, `system_memory`, and `pll` IPs shipped with Propel Builder (`2025.1`). The Lattice catalog IPs (`gpio` `1.8.0`, `gp_timer` `1.4.0`, `uart` `1.4.0`, `ahb_lite_interconnect` `1.4.0`, `ahb_lite_to_apb_bridge` `1.2.0`, and `apb_interconnect` `1.3.0`) are excluded from source control; `propel_rebuild.tcl` checks if each one is available locally and automatically downloads any missing IP from Lattice's remote IP repository (`ip_catalog_install`) into `PropelIPLocal`, then references them via `-meta_vlnv`. Only the project's custom IP (`rapiscan_ip_APB_register_1.0.3`) is kept under `propel_ip_local/` and referenced via `-meta_loc`.

## Run the build

From PowerShell, run `build_all.tcl` with the Tcl interpreter shipped with Propel:

```powershell
& 'C:\lscc\propel\2025.1\builder\rtf\tcltk\windows\bin\tclsh.exe' 'C:\path\to\SoC_Dev\build_all.tcl'
```

Pass `--no-program` after `build_all.tcl` to skip JTAG programming after bitstream generation. If Propel or Radiant is installed elsewhere, set `PROPEL_HOME` and/or `RADIANT_HOME` before running the command.

The runner builds the SDK firmware ELF, binary, and 32-bit-word memory image in `riscv_mc_helloworld\build`, recreates the Propel Builder project under `build\propel\TPM_CPU` with `riscv_mc_helloworld.mem` configured for `system0`, updates `TPM_CPU\TPM_CPU.rdf` to reference the generated Propel sources, and runs Radiant to produce `TPM_CPU\impl_1\TPM_CPU_impl_1.bit`.

You can also build the firmware alone with:

```powershell
& 'C:\lscc\propel\2025.1\sdk\build_tools\bin\make.exe' -C 'C:\path\to\SoC_Dev\riscv_mc_helloworld'
```

On later runs, `propel_rebuild.tcl` replaces only its marked generated project directory under `build\propel\TPM_CPU`; close that generated project in Propel Builder before rebuilding, and do not put user-authored files inside `build\propel\TPM_CPU`.

## Run RTL simulation (QuestaSim)

`system0` loads its LRAM initialization from `INIT_VALUE_*` parameters baked into `build\propel\TPM_CPU\TPM_CPU\lib\latticesemi.com\ip\system0\2.4.0\rtl\system0.v` from `riscv_mc_helloworld\build\riscv_mc_helloworld.mem` when Propel generates the IP. Before simulating updated RISC-V firmware:

1. Rebuild the firmware (which outputs `riscv_mc_helloworld.elf`, `.bin`, and `.mem` directly into `riscv_mc_helloworld\build\`; if using an external `.mem` file, place it at `riscv_mc_helloworld\build\riscv_mc_helloworld.mem`):

```powershell
& 'C:\lscc\propel\2025.1\sdk\build_tools\bin\make.exe' -C 'C:\path\to\SoC_Dev\riscv_mc_helloworld' all
```

2. Regenerate the Propel RTL so `system0.v` picks up the updated `.mem` image (close `build\propel\TPM_CPU` in Propel Builder GUI first; `radiant_rebuild.tcl` is not needed for RTL simulation alone):

```powershell
$env:PROPEL_HOME = 'C:/lscc/propel/2025.1'
& 'C:\lscc\propel\2025.1\builder\rtf\bin\nt64\propelbldc.exe' 'C:\path\to\SoC_Dev\propel_rebuild.tcl'
```

3. Run the QuestaSim simulation helper (`run_sim.ps1` stops lingering QuestaSim processes, cleans `qrun.out`, and launches `qrun -clean -f SOC_simulation.f` without needing `SOC_simulation.vdo`):

```powershell
powershell -ExecutionPolicy Bypass -File 'C:\path\to\SoC_Dev\TPM_CPU\SoC_simulation\run_sim.ps1'
```
