#!/bin/bash
# The IDE drive of the MiST scheme (tb_hdd_mist.v) with Icarus Verilog: gayle / ide / ide_fifo of
# MinimigAGA-MiST, kg_mcu2 with the HDD target, a model of hdd.c on the link and of scsi.device on the
# bus. Seconds. Prints "tb_hdd_mist: 0 errors".
set -e
cd "$(dirname "$0")"
M=$(cd ../../modules && pwd)
R=$(cd ../rtl && pwd)
mkdir -p build/hdd_mist
cd build/hdd_mist
K="$M/rtl/mcu/kg_mcu2.v $M/rtl/mcu/kg_l2_link.v $M/rtl/mcu/kg_l2_sys.v $M/rtl/mcu/kg_l2_hid.v $M/rtl/mcu/kg_l2_load.v $M/rtl/mcu/kg_l2_osd.v $M/rtl/mcu/kg_l2_img.v $M/rtl/mcu/kg_l2_port.v $M/rtl/mcu/kg_l2_rtc.v $M/rtl/mcu/kg_l2_aux.v $M/rtl/mcu/kg_l2_rpc.v $M/rtl/mcu/kg_l2_hdd.v $M/rtl/mem/kg_sdpram.v $M/rtl/mem/kg_tdpram.v $M/rtl/mem/kg_dist_sdpram.v"
G="$R/minimig-aga/gayle.v $R/minimig-aga/ide.v $R/minimig-aga/ide_fifo.v"
iverilog -g2001 -Wall -Wno-timescale -o tb_hdd_mist.vvp ../../tb_hdd_mist.v $G $K 2>&1 \
	| grep -v -e 'warning: Port' -e 'warning: .* implicitly' -e 'dangling input port' -e 'timescale' || true
vvp -n tb_hdd_mist.vvp > tb_hdd_mist.log
grep -E "ERROR|tb_hdd_mist:" tb_hdd_mist.log | head -30
grep -q "tb_hdd_mist: 0 errors" tb_hdd_mist.log
