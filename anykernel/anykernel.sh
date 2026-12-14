# AnyKernel3 Ramdisk Mod Script
# osm0sis @ xda-developers

## AnyKernel setup
# begin properties
properties() { '
kernel.string=Flavenz Kernel (v2.0.0-rc.1 ack-clean) by ZxAlif-ID
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=peridot
device.name2=peridot_global
'; } # end properties

## AnyKernel install
block=boot;
is_slot_device=auto;
ramdisk_compression=auto;
patch_vbmeta_flag=auto;
no_magisk_check=1;

. tools/ak3-core.sh;

ui_print " ";
ui_print "+================================================+";
ui_print "|                                                |";
ui_print "|   FLAVENZ KERNEL  //  POCO F6  //  Peridot    |";
ui_print "|   by ZxAlif-ID   //  ACK 6.1  //  SM8635     |";
ui_print "|                                                |";
ui_print "+================================================+";
ui_print "|   Flavor : ack-clean  |  Droidspaces GKI 6.1   |";
ui_print "|   Version: 2.0.0-rc.1 |  No built-in root      |";
ui_print "+================================================+";
ui_print " ";
split_boot;
ui_print ">> Flashing Flavenz Kernel (ack-clean)...";
flash_boot;
ui_print " ";
ui_print "[DONE] Flash selesai. Wipe Dalvik/Cache lalu reboot.";
ui_print " ";
