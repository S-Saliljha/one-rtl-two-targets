#!/bin/sh
# Fetch upstream sources at the exact commits used in the study (nothing from them is copied into
# this repository). Usage: third_party/fetch.sh [all]
#   default : the six cores of the PPA study, CoreMark and Embench
#   all     : also the cores used for the rewriting study and the detector corpus
set -e
cd "$(dirname "$0")"
get() {
    name=$1 url=$2 rev=$3
    if [ -d "$name/.git" ]; then echo "$name: present"; return; fi
    git init -q "$name"
    git -C "$name" remote add origin "$url"
    git -C "$name" fetch -q --depth 1 origin "$rev"
    git -C "$name" checkout -q FETCH_HEAD
    echo "$name: $rev"
}
get picorv32    https://github.com/YosysHQ/picorv32.git        ef203c2b0a3fb793280f5114941416c425c5b461
get ibex        https://github.com/lowRISC/ibex.git            e4bcf74971b3eef89f1f2c85559784608d28de52
get hazard3     https://github.com/Wren6991/Hazard3.git        8af992930f71a69b0e06c38734c1094f41a05ca0
get cv32e40p    https://github.com/openhwgroup/cv32e40p.git    b353438ff469c030c89f6804f3b24a2852880e8b
get scr1        https://github.com/syntacore/scr1.git          ebb5e3551a9d93c0ee95f0b767dd878b8927e702
get cve2        https://github.com/openhwgroup/cve2.git        d7f21568028a1114be663599bd42145dccf28928
get coremark    https://github.com/eembc/coremark.git          1f483d5b8316753a742cbf5590caf5bd0a4e4777
get embench-iot https://github.com/embench/embench-iot.git     09c2ed8c3b7008c95d08b038de4a3f6dc103ed70
[ "$1" = all ] || exit 0
get serv           https://github.com/olofk/serv.git                    f200eb2ed7b69ac1c6b8eddd47654522aeee5ce8
get cv32e40x       https://github.com/openhwgroup/cv32e40x.git          d952cd63bc1b4eb58cd893c28ef8283c781e345e
get cv32e40s       https://github.com/openhwgroup/cv32e40s.git          9d9cae78b01a11458953133d1173c61933a2ba86
get snitch_cluster https://github.com/pulp-platform/snitch_cluster.git  8142c0f2da6b08dd60f2169d15fb4079a9f44a76
get common_cells   https://github.com/pulp-platform/common_cells.git    e73baaec2ca665cd80c3c384e9258e35242b829c
get cva5           https://github.com/openhwgroup/cva5.git              125fb2b3f5426e7309271018e97c86eb97eaf456
get darkriscv      https://github.com/darklife/darkriscv.git            bb6b483cc61a2886a0602c7e62b14f5995ddfbb9
get biriscv        https://github.com/ultraembedded/biriscv.git         6af9c4be5a0807d368eaad5e49af52322e31d073
get uriscv         https://github.com/ultraembedded/riscv.git           7ae6f803e30f78c6ea3121e73c3adf50ff912730
get kronos         https://github.com/SonalPinto/kronos.git             13678d47ccae4f889690ec1e0ba648299c7027d8
get steel-core     https://github.com/rafaelcalcada/steel-core.git      7af8290a770e6cb17e49dea75268a582bff5261f
get Cores-VeeR-EL2 https://github.com/chipsalliance/Cores-VeeR-EL2.git  0c928ed03805f9b45588150a071645ac9f018923
# VeeR-EL2 generates its configuration headers with a Perl script
if [ ! -f Cores-VeeR-EL2/snapshots/default/common_defines.vh ]; then
    (cd Cores-VeeR-EL2 && RV_ROOT=$PWD perl configs/veer.config -target=default > /dev/null)
    echo "Cores-VeeR-EL2: default configuration generated"
fi
