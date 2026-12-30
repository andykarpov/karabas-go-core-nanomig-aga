#!/bin/bash
# Command line build of the Karabas Go core (the same steps as the ISE 14.7 project navigator).
# nanomig-aga: map with -global_opt area -lc area (AGA + 68020: 14.7k LUTs without, 13.7k with on Mini G)
# Usage: ./build_go.sh [xst|impl|core]   (default: all steps)
# MAP_T=n: the map cost table (default 4, build 26123002: -t 3 not routed in 28 min, -t 2 and -t 1 left nets unrouted;
#   26120301 / 26120303 used 3)
set -e
cd "$(dirname "$0")"
STEP=${1:-all}
set --
source /opt/Xilinx/14.7/ISE_DS/settings64.sh > /dev/null

TOP=karabas_go
PART=xc6slx25-ftg256-2

if [ "$STEP" = all ] || [ "$STEP" = xst ]; then
	mkdir -p xst/projnav.tmp
	xst -intstyle ise -ifn $TOP.xst -ofn $TOP.syr
fi

if [ "$STEP" = all ] || [ "$STEP" = impl ]; then
	ngdbuild -intstyle ise -dd _ngo -nt timestamp -uc $TOP.ucf -p $PART $TOP.ngc $TOP.ngd
	map -intstyle ise -p $PART -w -logic_opt off -ol high -xe n -t ${MAP_T:-4} -xt 0 -register_duplication off -r 4 -global_opt area -mt 2 -detail -ir off -pr b -lc area -power off -o ${TOP}_map.ncd $TOP.ngd $TOP.pcf
	par -w -intstyle ise -ol high -xe n -mt 4 ${TOP}_map.ncd $TOP.ncd $TOP.pcf
	trce -intstyle ise -v 3 -s 2 -n 3 -fastpaths -xml $TOP.twx $TOP.ncd -o $TOP.twr $TOP.pcf -ucf $TOP.ucf
	bitgen -intstyle ise -f $TOP.ut $TOP.ncd
fi

if [ "$STEP" = all ] || [ "$STEP" = core ]; then
	python3 make_core.py core.json nanomig_aga.kg --boards go
fi
