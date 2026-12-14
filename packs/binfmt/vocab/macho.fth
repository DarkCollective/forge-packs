\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ macho: Mach-O Info. A report on a Mach-O binary (an executable, dylib, bundle, object or kext of macOS and iOS; 32 and
\ 64 bit, little and big endian) in the layout of `otool -h -l`, as `llvm-objdump --macho --private-headers` of LLVM 18
\ prints it: the Mach header and every load command with its fields (segments with their sections, LC_SYMTAB and
\ LC_DYSYMTAB, dylibs, LC_UUID, LC_MAIN, LC_BUILD_VERSION, LC_VERSION_MIN_*, the linkedit data commands and the rest). A
\ fat (universal) file lists its architectures as `llvm-objdump --universal-headers` does and then reports the slices
\ (the first 8). All FL: every count and offset is only compared with the bytes that exist, never used to allocate, and
\ the rows printed are capped (2,000 commands, sections or architectures). The names of CPUs, file types, load commands,
\ section types, platforms and tools are tables of "|key:name|" in this file, taken from llvm-objdump itself, looked up
\ with split, which runs in the host. Times are shown in UTC. The "context" of every word is the data itself (e:bytes):
\ the byte order and the word size are read from its magic number.
IN: macho

\ ---- tables ----

\ The cputype column of the Mach header, by cputype (hex), as the otool layout prints it.
MEMO: _cpu-names ( -- str )
  "|7:    I386|1000007:  X86_64|c:     ARM|100000c:   ARM64|200000c: ARM64_32|12:     PPC|1000012:   PPC64|" ;

\ The cpusubtype column by cputype and subtype (both hex).
MEMO: _sub-names ( -- str )
  "|7:3:ALL|1000007:3:ALL|1000007:8:Haswell|c:0:ALL|c:5:V4T|c:6:V6|c:7:V5TEJ|c:8:XSCALE|c:9:V7|c:b:V7S|c:c:V7K|c:e:V6M|c:f:V7M|c:10:V7EM|100000c:0:ALL|100000c:1:V8|100000c:2:E|200000c:1:V8|12:0:ALL|1000012:0:ALL|" ;

MEMO: _file-types ( -- str )
  "|1:OBJECT|2:EXECUTE|3:FVMLIB|4:CORE|5:PRELOAD|6:DYLIB|7:DYLINKER|8:BUNDLE|9:DYLIB_STUB|a:DSYM|b:KEXTBUNDLE|c:FILESET|" ;

\ The flags of the Mach header in the order the otool layout prints them: { bit name }.
MEMO: _mh-flags ( -- list )
  {
    { 1 "NOUNDEFS" } { 2 "INCRLINK" } { 4 "DYLDLINK" } { 8 "BINDATLOAD" } { 16 "PREBOUND" } { 32 "SPLIT_SEGS" }
    { 64 "LAZY_INIT" } { 128 "TWOLEVEL" } { 256 "FORCE_FLAT" } { 512 "NOMULTIDEFS" } { 1024 "NOFIXPREBINDING" }
    { 2048 "PREBINDABLE" } { 4096 "ALLMODSBOUND" } { 8192 "SUBSECTIONS_VIA_SYMBOLS" } { 16384 "CANONICAL" }
    { 32768 "WEAK_DEFINES" } { 65536 "BINDS_TO_WEAK" } { 131072 "ALLOW_STACK_EXECUTION" }
    { 4194304 "DEAD_STRIPPABLE_DYLIB" } { 2097152 "PIE" } { 1048576 "NO_REEXPORTED_DYLIBS" }
    { 8388608 "MH_HAS_TLV_DESCRIPTORS" } { 16777216 "MH_NO_HEAP_EXECUTION" } { 33554432 "APP_EXTENSION_SAFE" }
    { 67108864 "NLIST_OUTOFSYNC_WITH_DYLDINFO" }
  } ;

\ The load commands that llvm-objdump names (cmd in hex).
MEMO: _lc-names ( -- str )
  "|1:LC_SEGMENT|2:LC_SYMTAB|4:LC_THREAD|5:LC_UNIXTHREAD|b:LC_DYSYMTAB|c:LC_LOAD_DYLIB|d:LC_ID_DYLIB|e:LC_LOAD_DYLINKER|f:LC_ID_DYLINKER|11:LC_ROUTINES|12:LC_SUB_FRAMEWORK|13:LC_SUB_UMBRELLA|14:LC_SUB_CLIENT|15:LC_SUB_LIBRARY|80000018:LC_LOAD_WEAK_DYLIB|19:LC_SEGMENT_64|1a:LC_ROUTINES_64|1b:LC_UUID|8000001c:LC_RPATH|1d:LC_CODE_SIGNATURE|1e:LC_SEGMENT_SPLIT_INFO|8000001f:LC_REEXPORT_DYLIB|20:LC_LAZY_LOAD_DYLIB|21:LC_ENCRYPTION_INFO|22:LC_DYLD_INFO|80000022:LC_DYLD_INFO_ONLY|80000023:LC_LOAD_UPWARD_DYLIB|24:LC_VERSION_MIN_MACOSX|25:LC_VERSION_MIN_IPHONEOS|26:LC_FUNCTION_STARTS|27:LC_DYLD_ENVIRONMENT|80000028:LC_MAIN|29:LC_DATA_IN_CODE|2a:LC_SOURCE_VERSION|2b:LC_DYLIB_CODE_SIGN_DRS|2c:LC_ENCRYPTION_INFO_64|2d:LC_LINKER_OPTION|2e:LC_LINKER_OPTIMIZATION_HINT|2f:LC_VERSION_MIN_TVOS|30:LC_VERSION_MIN_WATCHOS|31:LC_NOTE|32:LC_BUILD_VERSION|80000033:LC_DYLD_EXPORTS_TRIE|80000034:LC_DYLD_CHAINED_FIXUPS|36:LC_ATOM_INFO|" ;

MEMO: _section-types ( -- str )
  "|0:S_REGULAR|1:S_ZEROFILL|2:S_CSTRING_LITERALS|3:S_4BYTE_LITERALS|4:S_8BYTE_LITERALS|5:S_LITERAL_POINTERS|6:S_NON_LAZY_SYMBOL_POINTERS|7:S_LAZY_SYMBOL_POINTERS|8:S_SYMBOL_STUBS|9:S_MOD_INIT_FUNC_POINTERS|a:S_MOD_TERM_FUNC_POINTERS|b:S_COALESCED|d:S_INTERPOSING|e:S_16BYTE_LITERALS|f:S_DTRACE_DOF|10:S_LAZY_DYLIB_SYMBOL_POINTERS|11:S_THREAD_LOCAL_REGULAR|12:S_THREAD_LOCAL_ZEROFILL|13:S_THREAD_LOCAL_VARIABLES|14:S_THREAD_LOCAL_VARIABLE_POINTERS|15:S_THREAD_LOCAL_INIT_FUNCTION_POINTERS|16:S_INIT_FUNC_OFFSETS|" ;

\ The section attributes { bit name } in the order they are printed.
MEMO: _section-attrs ( -- list )
  {
    { 2147483648 "PURE_INSTRUCTIONS" } { 1073741824 "NO_TOC" } { 536870912 "STRIP_STATIC_SYMS" }
    { 268435456 "NO_DEAD_STRIP" } { 134217728 "LIVE_SUPPORT" } { 67108864 "SELF_MODIFYING_CODE" }
    { 33554432 "DEBUG" } { 1024 "SOME_INSTRUCTIONS" } { 512 "EXT_RELOC" } { 256 "LOC_RELOC" }
  } ;

\ The segment flags { bit name } in the order they are printed.
MEMO: _segment-flags ( -- list )
  { { 1 "HIGHVM" } { 2 "FVMLIB" } { 4 "NORELOC" } { 8 "PROTECTED_VERSION_1" } { 16 "SG_READ_ONLY" } } ;

MEMO: _platforms ( -- str )
  "|0:unknown|1:macos|2:ios|3:tvos|4:watchos|5:bridgeos|6:macCatalyst|7:iossimulator|8:tvossimulator|9:watchossimulator|a:driverkit|b:xros|c:xrsimulator|" ;

MEMO: _tools ( -- str )
  "|1:clang|2:swift|3:ld|4:lld|" ;

MEMO: _weekdays ( -- list )
  { "Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat" } ;

MEMO: _months ( -- list )
  { "Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec" } ;

\ The names of a fat header: the architecture by cputype and subtype (hex), then the cputype and subtype constants.
MEMO: _arch-names ( -- str )
  "|7:3:i386|1000007:3:x86_64|1000007:8:x86_64h|c:5:armv4t|c:6:armv6|c:7:armv5e|c:8:xscale|c:9:armv7|c:b:armv7s|c:c:armv7k|c:e:armv6m|c:f:armv7m|c:10:armv7em|100000c:0:arm64|100000c:2:arm64e|200000c:1:arm64_32|12:0:ppc|1000012:0:ppc64|" ;

MEMO: _cpu-consts ( -- str )
  "|7:CPU_TYPE_I386|1000007:CPU_TYPE_X86_64|c:CPU_TYPE_ARM|100000c:CPU_TYPE_ARM64|200000c:CPU_TYPE_ARM64_32|" ;

MEMO: _sub-consts ( -- str )
  "|7:3:CPU_SUBTYPE_I386_ALL|1000007:3:CPU_SUBTYPE_X86_64_ALL|1000007:8:CPU_SUBTYPE_X86_64_H|c:0:CPU_SUBTYPE_ARM_ALL|c:5:CPU_SUBTYPE_ARM_V4T|c:6:CPU_SUBTYPE_ARM_V6|c:7:CPU_SUBTYPE_ARM_V5TEJ|c:8:CPU_SUBTYPE_ARM_XSCALE|c:9:CPU_SUBTYPE_ARM_V7|c:b:CPU_SUBTYPE_ARM_V7S|c:c:CPU_SUBTYPE_ARM_V7K|c:e:CPU_SUBTYPE_ARM_V6M|c:f:CPU_SUBTYPE_ARM_V7M|c:10:CPU_SUBTYPE_ARM_V7EM|100000c:0:CPU_SUBTYPE_ARM64_ALL|100000c:1:CPU_SUBTYPE_ARM64_V8|100000c:2:CPU_SUBTYPE_ARM64E|200000c:1:CPU_SUBTYPE_ARM64_32_V8|" ;

\ ---- reading ----

\ The first byte is 0xfe in the big-endian magic numbers (feedface, feedfacf) of Mach-O and 0xca in a fat header.
: _be? ( e:bytes -- bool )
  e 0 nth 254 = ;

: _64? ( e:bytes -- bool )
  e 0 4 slice #[ fe ed fa cf ] = e 0 4 slice #[ cf fa ed fe ] = or ;

\ n bytes at p as an unsigned integer in the byte order of the file; E_COERCE when the data ends first.
: _u ( e:bytes p:int n:int -- int )
  e p n "Mach-O data" util:need-bytes
  e _be? [ e p n be-bytes>int ] [ e p n le-bytes>int ] if ;

: _w ( e:bytes -- int )
  e _64? [ 8 ] [ 4 ] if ;

: _h ( v:int w:int -- str )
  v w pad-hex ;

\ The header size and the position of the load commands.
: _hdr ( e:bytes -- int )
  e _64? [ 32 ] [ 28 ] if ;

: _ncmds ( e:bytes -- int )
  e 16 4 _u ;

: _sizeofcmds ( e:bytes -- int )
  e 20 4 _u ;

\ ---- text helpers ----

\ A line of a load command: the label right-aligned to w columns, a space and the value.
: _f ( label:str w:int v:str -- str )
  label w util:pad-left " " cat v cat "\n" cat ;

: _fi ( label:str w:int n:int -- str )
  label w n int>str _f ;

\ The text up to the first NUL of the 16 bytes at p.
: _name16 ( e:bytes p:int -- str )
  e p p 16 + slice bytes>latin1 "\x00" split 0 nth ;

\ The text up to the first NUL of e from `from` to `to` (to is at most the end of the command).
: _cut ( e:bytes from:int to:int -- str )
  from to >= [ "" ] [
    e from to slice bytes>latin1 "\x00" split 0 nth ] if ;

\ ctime as llvm-objdump prints it for a time stamp: Thu Jan  1 00:00:02 1970, in UTC.
: _ctime ( t:int -- str )
  t 86400 div :> days
  t 86400 mod :> tod
  days util:civil-from-days :> d :> m :> y
  _weekdays days 4 + 7 mod nth " " cat
  _months m 1 - nth cat " " cat
  d int>str 2 util:pad-left cat " " cat
  tod 3600 div 2 util:zero-pad cat ":" cat
  tod 60 div 60 mod 2 util:zero-pad cat ":" cat
  tod 60 mod 2 util:zero-pad cat " " cat
  y int>str cat ;

\ A version word (X.Y.Z in 16.8.8 bits); the patch is left out when 0.
: _version ( v:int -- str )
  v 16 shr int>str "." cat v 8 shr 255 band int>str cat
  v 255 band 0 = [ ] [ "." cat v 255 band int>str cat ] if ;

\ The version of a dylib: always three numbers.
: _version3 ( v:int -- str )
  v 16 shr int>str "." cat v 8 shr 255 band int>str cat "." cat v 255 band int>str cat ;

\ A source version word (a.b.c.d.e in 24.10.10.10.10 bits).
: _source-version ( v:int -- str )
  v 40 shr :> a
  v 30 shr 1023 band :> b
  v 20 shr 1023 band :> c
  v 10 shr 1023 band :> d
  v 1023 band :> e
  a int>str "." cat b int>str cat
  c 0 <> d 0 <> or e 0 <> or [ "." cat c int>str cat ] when
  d 0 <> e 0 <> or [ "." cat d int>str cat ] when
  e 0 <> [ "." cat e int>str cat ] when ;

: _bit? ( v:int m:int -- bool )
  v m band 0 <> ;

\ The names of the bits of v that a { bit name } table has, each after a space, in the order of the table.
: _named-bits ( v:int table:list -- str )
  table "" [ :> p v p 0 nth _bit? [ " " cat p 1 nth cat ] when ] reduce ;

\ ---- the Mach header ----

\ The magic, cputype and cpusubtype columns, the way the otool layout prints them.
: _cpu-text ( e:bytes -- str )
  e 4 4 _u :> cpu
  e 8 4 _u :> sub
  sub 16777215 band :> subtype
  cpu 16 int>str-radix :> ckey
  _cpu-names ckey util:name-in-table :> cname
  _sub-names ckey ":" cat subtype 16 int>str-radix cat util:name-in-table :> sname
  cname len 0 = [ cpu int>str 8 util:pad-left ] [ cname ] if
  sname len 0 = [ subtype int>str 11 util:pad-left ] [ sname cpu 33554444 = [ 10 ] [ 11 ] if util:pad-left ] if cat
  sub 4278190080 band 2147483648 = [ " LIB64" ] [ "  0x" sub 24 shr 2 _h cat ] if cat ;

: _file-type-text ( t:int -- str )
  _file-types t 16 int>str-radix util:name-in-table dup len 0 =
  [ drop t int>str 14 util:pad-left ] [ 12 util:pad-left ] if ;

\ The flags: NOUNDEFS with three spaces before it (as otool does), the others with one, then what is left in hex.
: _flags-text ( f:int -- str )
  f _mh-flags _named-bits :> names
  f 1 _bit? [ "  " names cat ] [ names ] if :> shown
  _mh-flags [ 0 nth ] map 0 [ bor ] reduce :> known
  f known 4294967295 bxor band :> rest
  rest 0 <> f 0 = or [ shown " 0x" cat rest 8 _h cat ] [ shown ] if ;

: _header-text ( e:bytes -- str )
  "Mach header\n      magic cputype cpusubtype  caps    filetype ncmds sizeofcmds      flags\n"
  e _64? [ "MH_MAGIC_64" ] [ "   MH_MAGIC" ] if cat
  e _cpu-text cat
  e 12 4 _u _file-type-text cat
  " " cat e _ncmds int>str 5 util:pad-left cat
  " " cat e _sizeofcmds int>str 10 util:pad-left cat
  e 24 4 _u _flags-text cat "\n" cat ;

\ ---- the commands ----

\ The cmd and cmdsize lines of a command, with the labels right-aligned to w columns.
: _head ( name:str w:int cs:int -- str )
  "cmd" w name _f "cmdsize" w cs _fi cat ;

: _prot ( p:int -- str )
  p 7 > [ "?0x" p 8 _h cat ] [
    p 1 _bit? [ "r" ] [ "-" ] if
    p 2 _bit? [ "w" ] [ "-" ] if cat
    p 4 _bit? [ "x" ] [ "-" ] if cat
  ] if ;

: _hex-addr ( v:int w:int -- str )
  "0x" v w 2 * _h cat ;

: _strip1 ( s:str -- str )
  s len 0 > [ s 1 s len slice ] [ s ] if ;

: _segment-flags-text ( f:int -- str )
  f 31 band :> known
  f known - :> rest
  f _segment-flags _named-bits _strip1 :> names
  {
    [ f 0 = ] [ "(none)" ]
    [ rest 0 = ] [ names ]
    [ names len 0 = ] [ "0x" rest 8 _h cat " (unknown flags)" cat ]
    [ names " 0x" cat rest 8 _h cat " (unknown flags)" cat ]
  } cond ;

\ The attributes line of a section.
: _attrs-line ( f:int -- str )
  "attributes" f 4294967040 band 0 = [ " (none)" cat ] [ f _section-attrs _named-bits cat ] if "\n" cat ;

: _section-type-line ( f:int -- str )
  f 255 band :> t
  "      type" _section-types t 16 int>str-radix util:name-in-table dup len 0 =
  [ drop "0x" t 8 _h cat ] [ " " swap cat ] if cat "\n" cat ;

\ One section of a segment command; p is the start of its header, w the word size of the command.
: _section ( e:bytes p:int w:int -- str )
  e p _name16 :> sectname
  e p 16 + _name16 :> segname
  e p 32 + w _u :> addr
  e p 32 + w + w _u :> size
  p 32 + w 2 * + :> q
  e q 4 + 4 _u :> align
  "Section\n"
  "sectname" 10 sectname _f cat
  "segname" 10 segname _f cat
  "addr" 10 addr w _hex-addr _f cat
  "size" 10 size w _hex-addr _f cat
  "offset" 10 e q 4 _u _fi cat
  "align" 10 "2^" align int>str cat " (" cat 1 align 31 band shl int>str cat ")" cat _f cat
  "reloff" 10 e q 8 + 4 _u _fi cat
  "nreloc" 10 e q 12 + 4 _u _fi cat
  e q 16 + 4 _u :> flags
  flags _section-type-line cat
  flags _attrs-line cat
  flags 255 band :> stype
  "reserved1" 10 e q 20 + 4 _u int>str
  { 6 7 8 16 20 } stype contains? [ " (index into indirect symbol table)" cat ] when _f cat
  "reserved2" 10 e q 24 + 4 _u int>str
  stype 8 = [ " (size of stubs)" cat ] when _f cat ;

\ A segment command (LC_SEGMENT with w 4, LC_SEGMENT_64 with w 8).
: _segment ( e:bytes p:int cs:int name:str w:int -- str )
  40 w 4 * + :> hsz
  w 4 = [ 68 ] [ 80 ] if :> ssz
  cs hsz < [ name " has cmdsize " cat cs int>str cat ", too small for the command (" cat hsz int>str cat ")" cat fail-coerce ] when
  p 24 + w 4 * + :> q
  e q 8 + 4 _u :> nsects
  hsz nsects ssz * + cs > [
    name " has " cat nsects int>str cat " sections and runs past its cmdsize " cat cs int>str cat fail-coerce ] when
  name 9 cs _head
  "segname" 9 e p 8 + _name16 _f cat
  "vmaddr" 9 e p 24 + w _u w _hex-addr _f cat
  "vmsize" 9 e p 24 + w + w _u w _hex-addr _f cat
  "fileoff" 9 e p 24 + w 2 * + w _u _fi cat
  "filesize" 9 e p 24 + w 3 * + w _u _fi cat
  "maxprot" 9 e q 4 _u _prot _f cat
  "initprot" 9 e q 4 + 4 _u _prot _f cat
  "nsects" 9 nsects _fi cat
  "flags" 9 e q 12 + 4 _u _segment-flags-text _f cat
  0 nsects 2000 min range [ :> k e p hsz + k ssz * + w _section ] map "" join cat ;

: _symtab ( e:bytes p:int cs:int name:str -- str )
  cs 24 < [ name " has cmdsize " cat cs int>str cat ", too small (24 needed)" cat fail-coerce ] when
  name 8 cs _head
  "symoff" 8 e p 8 + 4 _u _fi cat
  "nsyms" 8 e p 12 + 4 _u _fi cat
  "stroff" 8 e p 16 + 4 _u _fi cat
  "strsize" 8 e p 20 + 4 _u _fi cat ;

MEMO: _dysymtab-labels ( -- list )
  {
    "ilocalsym" "nlocalsym" "iextdefsym" "nextdefsym" "iundefsym" "nundefsym" "tocoff" "ntoc" "modtaboff" "nmodtab"
    "extrefsymoff" "nextrefsyms" "indirectsymoff" "nindirectsyms" "extreloff" "nextrel" "locreloff" "nlocrel"
  } ;

: _dysymtab ( e:bytes p:int cs:int name:str -- str )
  cs 80 < [ name " has cmdsize " cat cs int>str cat ", too small (80 needed)" cat fail-coerce ] when
  name 15 cs _head
  0 18 range [ :> k _dysymtab-labels k nth 15 e p 8 + k 4 * + 4 _u _fi ] map "" join cat ;

MEMO: _dyld-info-labels ( -- list )
  { "rebase_off" "rebase_size" "bind_off" "bind_size" "weak_bind_off" "weak_bind_size" "lazy_bind_off" "lazy_bind_size" "export_off" "export_size" } ;

: _dyld-info ( e:bytes p:int cs:int name:str -- str )
  cs 48 < [ name " has cmdsize " cat cs int>str cat ", too small (48 needed)" cat fail-coerce ] when
  name 15 cs _head
  0 10 range [ :> k _dyld-info-labels k nth 15 e p 8 + k 4 * + 4 _u _fi ] map "" join cat ;

\ A command whose string (an lc_str: an offset from the start of the command) is the one field after cmdsize.
: _lcstr ( e:bytes p:int cs:int name:str label:str -- str )
  cs 12 < [ name " has cmdsize " cat cs int>str cat ", too small (12 needed)" cat fail-coerce ] when
  e p 8 + 4 _u :> off
  off cs >= [ name " string offset " cat off int>str cat " is outside the command" cat fail-coerce ] when
  name 13 cs _head
  label 13 e p off + p cs + _cut " (offset " cat off int>str cat ")" cat _f cat ;

: _hexs ( e:bytes from:int n:int -- str )
  0 n range [ :> k e from k + nth 2 _h ] map "" join upper ;

: _uuid ( e:bytes p:int cs:int name:str -- str )
  cs 24 < [ name " has cmdsize " cat cs int>str cat ", too small (24 needed)" cat fail-coerce ] when
  name 8 cs _head
  "uuid" 8
  e p 8 + 4 _hexs "-" cat e p 12 + 2 _hexs cat "-" cat e p 14 + 2 _hexs cat "-" cat
  e p 16 + 2 _hexs cat "-" cat e p 18 + 6 _hexs cat _f cat ;

: _platform-name ( n:int -- str )
  _platforms n 16 int>str-radix util:name-in-table dup len 0 = [ drop "0x" n 6 _h upper cat ] when ;

: _tool-name ( n:int -- str )
  _tools n 16 int>str-radix util:name-in-table dup len 0 = [ drop "0x" n 6 _h upper cat ] when ;

\ The SDK of a version command: n/a when 0.
: _sdk-text ( v:int -- str )
  v 0 = [ "n/a" ] [ v _version ] if ;

: _build-version ( e:bytes p:int cs:int name:str -- str )
  cs 24 < [ name " has cmdsize " cat cs int>str cat ", too small (24 needed)" cat fail-coerce ] when
  e p 20 + 4 _u :> ntools
  24 ntools 8 * + cs > [ name " has " cat ntools int>str cat " tools and runs past its cmdsize" cat fail-coerce ] when
  name 10 cs _head
  "platform" 10 e p 8 + 4 _u _platform-name _f cat
  "sdk" 10 e p 16 + 4 _u _sdk-text _f cat
  "minos" 10 e p 12 + 4 _u _version _f cat
  "ntools" 10 ntools _fi cat
  0 ntools 2000 min range [
    :> k
    "tool" 10 e p 24 + k 8 * + 4 _u _tool-name _f
    "version" 10 e p 28 + k 8 * + 4 _u _version _f cat
  ] map "" join cat ;

: _main ( e:bytes p:int cs:int name:str -- str )
  cs 24 < [ name " has cmdsize " cat cs int>str cat ", too small (24 needed)" cat fail-coerce ] when
  name 10 cs _head
  "entryoff" 10 e p 8 + 8 _u _fi cat
  "stacksize" 10 e p 16 + 8 _u _fi cat ;

: _dylib ( e:bytes p:int cs:int name:str -- str )
  cs 24 < [ name " has cmdsize " cat cs int>str cat ", too small (24 needed)" cat fail-coerce ] when
  e p 8 + 4 _u :> off
  off cs >= [ name " name offset " cat off int>str cat " is outside the command" cat fail-coerce ] when
  e p 12 + 4 _u :> stamp
  name 13 cs _head
  "name" 13 e p off + p cs + _cut " (offset " cat off int>str cat ")" cat _f cat
  "time stamp" 13 stamp int>str " " cat stamp _ctime cat _f cat
  "current version" 21 e p 16 + 4 _u _version3 _f cat
  "compatibility version" 21 e p 20 + 4 _u _version3 _f cat ;

: _version-min ( e:bytes p:int cs:int name:str -- str )
  cs 16 < [ name " has cmdsize " cat cs int>str cat ", too small (16 needed)" cat fail-coerce ] when
  name 9 cs _head
  "version" 9 e p 8 + 4 _u _version _f cat
  "sdk" 9 e p 12 + 4 _u _sdk-text _f cat ;

: _source-version-cmd ( e:bytes p:int cs:int name:str -- str )
  cs 16 < [ name " has cmdsize " cat cs int>str cat ", too small (16 needed)" cat fail-coerce ] when
  name 9 cs _head
  "version" 9 e p 8 + 8 _u _source-version _f cat ;

: _encryption ( e:bytes p:int cs:int name:str w:int -- str )
  w 4 = [ 20 ] [ 24 ] if :> need
  cs need < [ name " has cmdsize " cat cs int>str cat ", too small (" cat need int>str cat " needed)" cat fail-coerce ] when
  name 13 cs _head
  "cryptoff" 13 e p 8 + 4 _u _fi cat
  "cryptsize" 13 e p 12 + 4 _u _fi cat
  "cryptid" 13 e p 16 + 4 _u _fi cat
  w 4 = [ "" ] [ "pad" 13 e p 20 + 4 _u _fi ] if cat ;

: _linkedit ( e:bytes p:int cs:int name:str -- str )
  cs 16 < [ name " has cmdsize " cat cs int>str cat ", too small (16 needed)" cat fail-coerce ] when
  name 9 cs _head
  "dataoff" 9 e p 8 + 4 _u _fi cat
  "datasize" 9 e p 12 + 4 _u _fi cat ;

: _note ( e:bytes p:int cs:int name:str -- str )
  cs 40 < [ name " has cmdsize " cat cs int>str cat ", too small (40 needed)" cat fail-coerce ] when
  name 10 cs _head
  "data_owner" 10 e p 8 + _name16 _f cat
  "offset" 10 e p 24 + 8 _u _fi cat
  "size" 10 e p 32 + 8 _u _fi cat ;

: _linker-option ( e:bytes p:int cs:int name:str -- str )
  cs 12 < [ name " has cmdsize " cat cs int>str cat ", too small (12 needed)" cat fail-coerce ] when
  e p 8 + 4 _u :> count
  name 8 cs _head
  "count" 8 count _fi cat
  e p 12 + p cs + slice bytes>latin1 "\x00" split :> strings
  0 count strings len 1 - min 2000 min range [ :> k "string" 8 "#" k 1 + int>str cat " " cat strings k nth cat _f ] map "" join cat ;

: _routines ( e:bytes p:int cs:int name:str w:int -- str )
  16 w 4 * + :> need
  cs need < [ name " has cmdsize " cat cs int>str cat ", too small (" cat need int>str cat " needed)" cat fail-coerce ] when
  name 13 cs _head
  "init_address" 13 e p 8 + w _u w _hex-addr _f cat
  "init_module" 13 e p 8 + w + w _u _fi cat
  0 6 range [ :> k "reserved" k 1 + int>str cat 13 e p 8 + w 2 * + k w * + w _u _fi ] map "" join cat ;

\ The column (0, 1 or 2) of register k of the x86_THREAD_STATE64 flavor in the rows of the otool layout (rax rbx rcx,
\ rdx rdi rsi, rbp rsp r8, r9 r10 r11, r12 r13 r14, r15 rip, rflags cs fs, gs).
: _col ( k:int -- int )
  {
    [ k 16 <= ] [ k 3 mod ]
    [ k 20 = ] [ 0 ]
    [ k 17 - ]
  } cond ;

\ Does the row end after register k?
: _row-end? ( k:int -- bool )
  {
    [ k 14 <= ] [ k 3 mod 2 = ]
    [ k 16 = k 19 = or k 20 = or ] [ true ]
    [ false ]
  } cond ;

: _reg ( e:bytes q:int k:int -- str )
  { "rax" "rbx" "rcx" "rdx" "rdi" "rsi" "rbp" "rsp" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15" "rip" "rflags" "cs" "fs" "gs" } k nth :> label
  e q k 8 * + 8 _u 16 _h :> v
  k _col :> c
  {
    [ c 0 = ] [ label 6 util:pad-left "  0x" cat v cat ]
    [ c 1 = ] [ " " label 3 util:pad-right cat " 0x" cat v cat ]
    [ " " label 3 util:pad-right cat "  0x" cat v cat ]
  } cond ;

: _x86-state ( e:bytes q:int -- str )
  0 21 range [ :> k e q k _reg k _row-end? [ "\n" cat ] when ] map "" join ;

: _thread ( e:bytes p:int cs:int name:str -- str )
  cs 16 < [ name " has cmdsize " cat cs int>str cat ", too small (16 needed)" cat fail-coerce ] when
  e p 8 + 4 _u :> flavor
  e p 12 + 4 _u :> count
  name 11 cs _head
  flavor 4 = count 42 = and e 4 4 _u 16777223 = and cs 184 >= and [
    "flavor" 11 "x86_THREAD_STATE64" _f cat
    "count" 11 "x86_THREAD_STATE64_COUNT" _f cat
    e p 16 + _x86-state cat
  ] [
    "flavor" 11 flavor _fi cat
    "count" 11 count _fi cat
  ] if ;

: _unknown-command ( name:str cs:int -- str )
  name 9 cs _head ;

\ Command number i, which starts at p; the commands are checked to be inside the data before.
: _command ( e:bytes p:int -- str )
  e p 4 _u :> cmd
  e p 4 + 4 _u :> cs
  _lc-names cmd 16 int>str-radix util:name-in-table :> known
  known len 0 = [ "?(0x" cmd 8 _h cat ")" cat ] [ known ] if :> name
  {
    [ cmd 1 = ] [ e p cs name 4 _segment ]
    [ cmd 25 = ] [ e p cs name 8 _segment ]
    [ cmd 2 = ] [ e p cs name _symtab ]
    [ cmd 11 = ] [ e p cs name _dysymtab ]
    [ cmd 34 = cmd 2147483682 = or ] [ e p cs name _dyld-info ]
    [ cmd 14 = ] [ e p cs name "name" _lcstr ]
    [ cmd 15 = ] [ e p cs name "name" _lcstr ]
    [ cmd 39 = ] [ e p cs name "name" _lcstr ]
    [ cmd 2147483676 = ] [ e p cs name "path" _lcstr ]
    [ cmd 18 = ] [ e p cs name "umbrella" _lcstr ]
    [ cmd 19 = ] [ e p cs name "sub_umbrella" _lcstr ]
    [ cmd 20 = ] [ e p cs name "client" _lcstr ]
    [ cmd 21 = ] [ e p cs name "sub_library" _lcstr ]
    [ cmd 27 = ] [ e p cs name _uuid ]
    [ cmd 50 = ] [ e p cs name _build-version ]
    [ cmd 2147483688 = ] [ e p cs name _main ]
    [ { 12 13 2147483672 2147483679 32 2147483683 } cmd contains? ] [ e p cs name _dylib ]
    [ { 36 37 47 48 } cmd contains? ] [ e p cs name _version-min ]
    [ cmd 42 = ] [ e p cs name _source-version-cmd ]
    [ cmd 33 = ] [ e p cs name 4 _encryption ]
    [ cmd 44 = ] [ e p cs name 8 _encryption ]
    [ { 29 30 38 41 43 46 54 2147483699 2147483700 } cmd contains? ] [ e p cs name _linkedit ]
    [ cmd 49 = ] [ e p cs name _note ]
    [ cmd 45 = ] [ e p cs name _linker-option ]
    [ cmd 17 = ] [ e p cs name 4 _routines ]
    [ cmd 26 = ] [ e p cs name 8 _routines ]
    [ cmd 4 = cmd 5 = or ] [ e p cs name _thread ]
    [ name cs _unknown-command ]
  } cond ;

\ ---- the commands of a file ----

\ The start of every load command (at most 2,000), checked to be inside the commands.
: _offsets ( e:bytes -- list )
  e _hdr :> start
  e _ncmds 2000 min :> n
  start e _sizeofcmds + :> end
  [
    start 0 [ dup n < ] [
      :> i :> p
      p 8 + end > [ "load command " i int>str cat " at offset " cat p int>str cat " runs past the load commands" cat fail-coerce ] when
      e p 4 + 4 _u :> cs
      cs 8 < cs 4 mod 0 <> or [
        "load command " i int>str cat " has cmdsize " cat cs int>str cat ", which is less than 8 or not a multiple of 4" cat fail-coerce ] when
      p cs + end > [ "load command " i int>str cat " (cmdsize " cat cs int>str cat ") runs past the load commands" cat fail-coerce ] when
      p emit
      p cs + i 1 +
    ] while drop drop
  ] collect ;

: _commands ( e:bytes -- str )
  e _offsets :> offs
  0 offs len range [ :> i "Load command " i int>str cat "\n" cat e offs i nth _command cat ] map "" join
  e _ncmds 2000 > [ "  (" e _ncmds 2000 - int>str cat " more not shown)\n" cat ] [ "" ] if cat ;

\ ---- the file ----

: _check-mach ( e:bytes -- )
  e len 4 < [ "not a Mach-O file: the data is shorter than the 4-byte magic number" fail-coerce ] when
  e 0 4 slice :> m
  m #[ fe ed fa ce ] = m #[ fe ed fa cf ] = or m #[ ce fa ed fe ] = or m #[ cf fa ed fe ] = or not [
    "not a Mach-O file: the magic number is not feedface, feedfacf, cefaedfe or cffaedfe (nor a fat header, cafebabe or cafebabf)" fail-coerce ] when
  e len e _hdr < [ "the Mach header is cut short: " e len int>str cat " bytes, " cat e _hdr int>str cat " needed" cat fail-coerce ] when
  e _ncmds 8 * e _sizeofcmds > [
    "the Mach header says " e _ncmds int>str cat " load commands in " cat e _sizeofcmds int>str cat
    " bytes (each takes at least 8)" cat fail-coerce ] when
  e _hdr e _sizeofcmds + e len > [
    "the load commands (" e _sizeofcmds int>str cat " bytes at offset " cat e _hdr int>str cat ") run past the end of the data (truncated)" cat
    fail-coerce ] when ;

: _mach-report ( e:bytes -- str )
  e _check-mach
  e _header-text e _commands cat ;

\ ---- fat files ----

: _fat? ( e:bytes -- bool )
  e len 4 >= [ e 0 4 slice #[ ca fe ba be ] = e 0 4 slice #[ ca fe ba bf ] = or ] [ false ] if ;

: _fu ( e:bytes p:int n:int -- int )
  e p n "fat header" util:need-bytes
  e p n be-bytes>int ;

: _fat64? ( e:bytes -- bool )
  e 3 nth 191 = ;

: _fat-size ( e:bytes -- int )
  e _fat64? [ 32 ] [ 20 ] if ;

\ Architecture k of the fat header.
: _fat-at ( e:bytes k:int -- int )
  8 k e _fat-size * + ;

: _fat-offset ( e:bytes k:int -- int )
  e e k _fat-at 8 + e _fat64? [ 8 ] [ 4 ] if _fu ;

: _fat-bytes ( e:bytes k:int -- int )
  e e k _fat-at e _fat64? [ 16 ] [ 12 ] if + e _fat64? [ 8 ] [ 4 ] if _fu ;

: _fat-align ( e:bytes k:int -- int )
  e e k _fat-at e _fat64? [ 24 ] [ 16 ] if + 4 _fu ;

: _fat-keys ( e:bytes k:int -- str )
  e e k _fat-at 4 _fu 16 int>str-radix ":" cat e e k _fat-at 4 + 4 _fu 16777215 band 16 int>str-radix cat ;

: _fat-arch-name ( e:bytes k:int -- str )
  _arch-names e k _fat-keys util:name-in-table ;

: _fat-type-text ( e:bytes k:int -- str )
  e e k _fat-at 4 _fu :> cpu
  _cpu-consts cpu 16 int>str-radix util:name-in-table dup len 0 = [ drop "(" cpu int>str cat ")" cat ] when ;

: _fat-sub-text ( e:bytes k:int -- str )
  e e k _fat-at 4 + 4 _fu 16777215 band :> sub
  _sub-consts e k _fat-keys util:name-in-table dup len 0 = [ drop "(" sub int>str cat ")" cat ] when ;

: _fat-caps-text ( e:bytes k:int -- str )
  e e k _fat-at 4 + 4 _fu 24 shr :> caps
  caps 128 = [ "CPU_SUBTYPE_LIB64" ] [ "0x" caps 16 int>str-radix cat ] if ;

: _fat-entry ( e:bytes k:int -- str )
  e k _fat-align :> align
  "architecture " e k _fat-arch-name cat "\n" cat
  "    cputype " cat e k _fat-type-text cat "\n" cat
  "    cpusubtype " cat e k _fat-sub-text cat "\n" cat
  "    capabilities " cat e k _fat-caps-text cat "\n" cat
  "    offset " cat e k _fat-offset int>str cat "\n" cat
  "    size " cat e k _fat-bytes int>str cat "\n" cat
  "    align 2^" cat align int>str cat " (" cat 1 align 31 band shl int>str cat ")\n" cat ;

: _check-fat ( e:bytes n:int -- )
  n 0 = [ "the fat header lists no architectures" fail-coerce ] when
  e 8 n e _fat-size * "the fat header's architecture table" util:need-bytes
  0 n 8 min range [
    :> k
    e k _fat-offset :> off
    e k _fat-bytes :> size
    off size + e len > [
      "architecture " k int>str cat " of the fat header (offset " cat off int>str cat ", size " cat size int>str cat
      ") runs past the end of the data (truncated)" cat fail-coerce ] when
  ] each ;

: _fat-slice ( e:bytes k:int -- str )
  e k _fat-offset :> off
  "(architecture " e k _fat-arch-name cat "):\n" cat
  e off off e k _fat-bytes + slice _mach-report cat ;

: _fat-report ( e:bytes -- str )
  e 4 4 _fu :> n
  e n _check-fat
  "Fat headers\nfat_magic " e _fat64? [ "FAT_MAGIC_64" ] [ "FAT_MAGIC" ] if cat "\n" cat
  "nfat_arch " cat n int>str cat "\n" cat
  0 n 2000 min range [ e swap _fat-entry ] map "" join cat
  n 2000 > [ "  (" n 2000 - int>str cat " more architectures not listed)\n" cat ] [ "" ] if cat
  0 n 8 min range [ e swap _fat-slice ] map "" join cat
  n 8 > [ "(" n 8 - int>str cat " more architectures not reported)\n" cat ] [ "" ] if cat ;

: info ( data:bytes -- str )
  "Mach-O Info: a report on a Mach-O binary (an executable, dylib, bundle, object file or kext of macOS and iOS, 32 and 64 bit, little and big endian) in the layout of otool -h -l, as llvm-objdump --macho --private-headers prints it: the Mach header (magic, CPU type and subtype, file type, number and size of the load commands, flags) and every load command with its fields: segments with their sections (addresses, sizes, offsets, alignment, type and attributes), LC_SYMTAB and LC_DYSYMTAB, dylib commands with versions and time stamps, LC_UUID, LC_MAIN, LC_BUILD_VERSION and LC_VERSION_MIN_*, LC_SOURCE_VERSION, LC_RPATH, the dyld info and the linkedit data commands (code signature, function starts, chained fixups and the rest). A fat (universal) file first lists its architectures, as llvm-objdump --universal-headers does, then reports the first 8 slices. The registers of LC_UNIXTHREAD are shown for x86-64 only; other thread states show the flavor and the count. At most 2,000 commands, sections or architectures are shown, with a line telling how many more there are. Times are in UTC. Data that is not Mach-O, or a header, load command or architecture that runs past the end of the data, is E_COERCE with the fault." doc
  "Forensics" category
  data _fat? [ data _fat-report ] [ data _mach-report ] if ;

META: info
  use-when "You have a Mach-O file (a macOS or iOS executable, dylib or universal binary) as hex or bytes and want its header and load commands in otool style." ;
  see-also filetype:detect filetype:scan elf:info pe:info ;
  link "https://github.com/apple-oss-distributions/xnu/blob/main/EXTERNAL_HEADERS/mach-o/loader.h" "mach-o/loader.h" ;
;
