/* The stock glibc loader requires adjacent dynamic/PLT relocation tables. Executables
 * that use libc data (stdout/stderr) also get copy relocations in .rel.bss, which must
 * stay inside .rel.dyn so DT_REL..DT_RELSZ ends where DT_JMPREL starts. */
SECTIONS { .rel.dyn : { *(.rel.init) *(.rel.text .rel.text.*) *(.rel.rodata .rel.rodata.*) *(.rel.data.rel.ro .rel.data.rel.ro.*) *(.rel.data .rel.data.*) *(.rel.tdata .rel.tdata.*) *(.rel.tbss .rel.tbss.*) *(.rel.got) *(.rel.bss .rel.bss.*) *(.rel.dyn) *(.rel.iplt) } .rel.plt : { *(.rel.plt) } } INSERT AFTER .dynstr;
