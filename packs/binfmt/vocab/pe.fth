\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ pe: PE Info. A report on a PE32 or PE32+ image (an .exe, .dll or .sys of Windows) in the layout of GNU `objdump -x`
\ (binutils 2.42, the pei-i386 and pei-x86-64 targets): the architecture and BFD flags, the characteristics, the
\ optional header, the data directory, the import tables (DLL names, hint, ordinal and function names), the export
\ tables and the section table with the BFD section flags. Ahead of it comes a "DOS Header:" block that objdump does not
\ print (the fields of the MZ header and e_lfanew), and the file name lines of objdump are left out, as the data has no
\ name. All FL: every count and offset is only compared with the bytes that exist, never used to allocate, and the rows
\ printed are capped (2,000 a table). The time is shown in UTC (objdump shows the local time of the machine). The
\ "context" of every word is the data itself (e:bytes), as in elf:info, to keep the allocation meter low.
IN: pe

\ ---- tables ----

MEMO: _formats ( -- str )
  "|14c:pei-i386|8664:pei-x86-64|1c0:pei-arm-little|1c4:pei-arm-little|aa64:pei-aarch64-little|200:pei-ia64|" ;

MEMO: _arches ( -- str )
  "|14c:i386|8664:i386:x86-64|1c0:arm|1c4:armv7|aa64:aarch64|200:ia64|" ;

MEMO: _subsystems ( -- str )
  "|0:(unspecified)|1:(NT native)|2:(Windows GUI)|3:(Windows CUI)|7:(POSIX CUI)|9:(Wince CUI)|a:(EFI application)|b:(EFI boot service driver)|c:(EFI runtime driver)|d:(SAL runtime driver)|e:(XBOX)|" ;

MEMO: _directories ( -- list )
  {
    "Export Directory [.edata (or where ever we found it)]"
    "Import Directory [parts of .idata]"
    "Resource Directory [.rsrc]"
    "Exception Directory [.pdata]"
    "Security Directory"
    "Base Relocation Directory [.reloc]"
    "Debug Directory"
    "Description Directory"
    "Special Directory"
    "Thread Storage Directory [.tls]"
    "Load Configuration Directory"
    "Bound Import Directory"
    "Import Address Table Directory"
    "Delay Import Directory"
    "CLR Runtime Header"
    "Reserved"
  } ;

MEMO: _weekdays ( -- list )
  { "Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat" } ;

MEMO: _months ( -- list )
  { "Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec" } ;

\ ---- reading ----

\ n bytes at p as an unsigned little-endian integer; E_COERCE when the data ends first.
: _u ( e:bytes p:int n:int -- int )
  e p n "PE data" util:need-bytes
  e p n le-bytes>int ;

: _h ( v:int w:int -- str )
  v w pad-hex ;

\ Where the PE signature, the COFF file header and the optional header start.
: _pe ( e:bytes -- int )
  e 60 4 _u ;

: _coff ( e:bytes -- int )
  e _pe 4 + ;

: _opt ( e:bytes -- int )
  e _pe 24 + ;

: _plus? ( e:bytes -- bool )
  e e _opt 2 _u 523 = ;

\ The digits of an address: 16 for PE32+, 8 for PE32.
: _aw ( e:bytes -- int )
  e _plus? [ 16 ] [ 8 ] if ;

\ A field of the optional header: a32 is its offset in PE32, a64 in PE32+.
: _of ( e:bytes a32:int a64:int -- int )
  e _plus? [ a64 ] [ a32 ] if ;

: _ofu ( e:bytes a32:int a64:int n:int -- int )
  e e _opt e a32 a64 _of + n _u ;

: _image-base ( e:bytes -- int )
  e 28 24 e _aw 2 div _ofu ;

: _nsec ( e:bytes -- int )
  e e _coff 2 + 2 _u ;

: _optsz ( e:bytes -- int )
  e e _coff 16 + 2 _u ;

\ ---- checks ----

: _context ( data:bytes -- bytes )
  data len 64 < [ "not a PE file: the data is shorter than the 64-byte DOS header" fail-coerce ] when
  data 0 2 slice #[ 4d 5a ] = not [ "not a PE file: the DOS magic MZ is missing" fail-coerce ] when
  data _pe 24 + data len > [
    "the PE header at offset " data _pe int>str cat " (e_lfanew) runs past the end of the data" cat fail-coerce ] when
  data data _pe data _pe 4 + slice #[ 50 45 00 00 ] = not [
    "not a PE file: the signature PE\\0\\0 is missing at offset " data _pe int>str cat fail-coerce ] when
  data data _opt 2 _u dup 267 = swap 523 = or not [
    "unsupported optional header magic 0x" data data _opt 2 _u 16 int>str-radix cat
    " (0x10b is PE32, 0x20b is PE32+)" cat fail-coerce ] when
  data _optsz data _plus? [ 112 ] [ 96 ] if < [
    "the optional header is " data _optsz int>str cat " bytes, too small for a " cat
    data _plus? [ "PE32+ header (112)" ] [ "PE32 header (96)" ] if cat fail-coerce ] when
  data data _opt data _plus? [ 112 ] [ 96 ] if "the optional header" util:need-bytes
  data data _opt data _optsz + data _nsec 40 * "the section table" util:need-bytes
  data ;

\ ---- text helpers ----

\ The tabs that align a label of objdump to the column of the value: 3 below 8 characters, 2 below 16, else 1.
: _tabs ( label:str -- str )
  {
    [ label len 8 < ] [ "\t\t\t" ]
    [ label len 16 < ] [ "\t\t" ]
    [ label len 24 < ] [ "\t" ]
    [ " " ]
  } cond ;

: _tline ( label:str value:str -- str )
  label label _tabs cat value cat "\n" cat ;

\ ctime as objdump shows it: Sun Sep 13 12:26:40 2020, in UTC.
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

\ ---- the DOS header (not in objdump) ----

: _dos-line ( e:bytes label:str p:int -- str )
  label e p 2 _u 4 _h _tline ;

: _dos-block ( e:bytes -- str )
  "DOS Header:\n" "e_magic" "5a4d\t(MZ)" _tline cat
  e "e_cblp" 2 _dos-line cat
  e "e_cp" 4 _dos-line cat
  e "e_cparhdr" 8 _dos-line cat
  e "e_minalloc" 10 _dos-line cat
  e "e_maxalloc" 12 _dos-line cat
  e "e_ss" 14 _dos-line cat
  e "e_sp" 16 _dos-line cat
  e "e_csum" 18 _dos-line cat
  e "e_ip" 20 _dos-line cat
  e "e_cs" 22 _dos-line cat
  e "e_lfarlc" 24 _dos-line cat
  e "e_ovno" 26 _dos-line cat
  e "e_oemid" 36 _dos-line cat
  e "e_oeminfo" 38 _dos-line cat
  "e_lfanew" e _pe 8 _h _tline cat
  "\n" cat ;

\ ---- the sections, as the report and the tables need them ----

\ The size objdump (BFD) gives a section: the smaller of the virtual and the raw size, the raw size when the
\ virtual size is 0, and the virtual size of an uninitialised section without raw data.
: _sec-size ( vs:int rs:int c:int -- int )
  {
    [ vs 0 = ] [ rs ]
    [ rs 0 = ] [ c 128 band 0 <> [ vs ] [ 0 ] if ]
    [ vs rs min ]
  } cond ;

: _bit? ( c:int m:int -- bool )
  c m band 0 <> ;

\ The BFD section flags in the order objdump prints them.
: _sec-flags ( c:int ptr:int -- str )
  c 32 _bit? c 64 _bit? or :> loaded
  { }
  ptr 0 <> [ "CONTENTS" append ] when
  loaded c 128 _bit? or [ "ALLOC" append ] when
  loaded [ "LOAD" append ] when
  c 16777216 _bit? [ "RELOC" append ] when
  c 2147483648 _bit? not [ "READONLY" append ] when
  c 32 _bit? c 536870912 _bit? or [ "CODE" append ] when
  c 64 _bit? [ "DATA" append ] when
  c 512 _bit? [ "DEBUGGING" append ] when
  c 2 _bit? [ "NEVER_LOAD" append ] when
  c 2048 _bit? [ "EXCLUDE" append ] when
  c 268435456 _bit? [ "SHARED" append ] when
  c 1073741824 _bit? not [ "NOREAD" append ] when
  c 4096 _bit? [ "LINK_ONCE_DISCARD" append ] when
  ", " join ;

\ The section alignment as a power of two: the IMAGE_SCN_ALIGN bits, else the default of BFD, 4 for the code and
\ data sections of x86-64 and 2 otherwise.
: _align-power ( e:bytes name:str c:int -- int )
  c 20 shr 15 band :> n
  name ".text" starts-with? name ".data" starts-with? or name ".rdata" starts-with? or name ".bss" starts-with? or :> lower
  {
    [ n 1 >= n 14 <= and ] [ n 1 - ]
    [ e e _coff 2 _u 34404 = lower and ] [ 4 ]
    [ 2 ]
  } cond ;

\ Section number i as a record; the section table starts after the optional header.
: _section ( e:bytes i:int -- record )
  e _opt e _optsz + i 40 * + :> base
  e base base 8 + slice bytes>latin1 "\x00" split 0 nth :> name
  e base 8 + 4 _u :> vs
  e base 16 + 4 _u :> rs
  e base 36 + 4 _u :> c
  e base 20 + 4 _u :> ptr
  e base 12 + 4 _u :> rva
  {
    { "name" name } { "rva" rva } { "ptr" ptr } { "chars" c }
    { "size" vs rs c _sec-size }
    { "align" e name c _align-power }
  } >record ;

\ The sections (at most 2,000), after the check that the table is in the data.
: _sections ( e:bytes -- list )
  0 e _nsec 2000 min range [ e swap _section ] map ;

: _more-line ( total:int -- str )
  total 2000 > [ "  (" total 2000 - int>str cat " more not shown)\n" cat ] [ "" ] if ;

\ ---- the header ----

: _machine ( e:bytes -- str )
  e e _coff 2 _u 16 int>str-radix ;

: _format ( e:bytes -- str )
  _formats e _machine util:name-in-table dup len 0 = [ drop "pei-unknown" ] when ;

: _arch ( e:bytes -- str )
  _arches e _machine util:name-in-table dup len 0 = [ drop "unknown" ] when ;

\ The BFD flags of the file, from the characteristics and the number of COFF symbols.
: _bfd-flags ( e:bytes -- int )
  e e _coff 18 + 2 _u :> c
  0
  c 1 _bit? not [ 1 bor ] when
  c 2 _bit? [ 258 bor ] when
  c 4 _bit? not [ 4 bor ] when
  c 512 _bit? not [ 8 bor ] when
  e e _coff 12 + 4 _u 0 > [ 16 bor ] when
  c 8 _bit? not [ 32 bor ] when ;

: _flag-names ( f:int -- str )
  { }
  f 1 _bit? [ "HAS_RELOC" append ] when
  f 2 _bit? [ "EXEC_P" append ] when
  f 4 _bit? [ "HAS_LINENO" append ] when
  f 8 _bit? [ "HAS_DEBUG" append ] when
  f 16 _bit? [ "HAS_SYMS" append ] when
  f 32 _bit? [ "HAS_LOCALS" append ] when
  f 256 _bit? [ "D_PAGED" append ] when
  ", " join ;

: _characteristics ( c:int -- str )
  "Characteristics 0x" c 16 int>str-radix cat "\n" cat
  c 1 _bit? [ "\trelocations stripped\n" cat ] when
  c 2 _bit? [ "\texecutable\n" cat ] when
  c 4 _bit? [ "\tline numbers stripped\n" cat ] when
  c 8 _bit? [ "\tsymbols stripped\n" cat ] when
  c 32 _bit? [ "\tlarge address aware\n" cat ] when
  c 128 _bit? [ "\tlittle endian\n" cat ] when
  c 256 _bit? [ "\t32 bit words\n" cat ] when
  c 512 _bit? [ "\tdebugging information removed\n" cat ] when
  c 1024 _bit? [ "\tcopy to swap file if on removable media\n" cat ] when
  c 2048 _bit? [ "\tcopy to swap file if on network media\n" cat ] when
  c 4096 _bit? [ "\tsystem file\n" cat ] when
  c 8192 _bit? [ "\tDLL\n" cat ] when
  c 16384 _bit? [ "\trun only on uniprocessor machine\n" cat ] when
  c 32768 _bit? [ "\tbig endian\n" cat ] when ;

: _dll-flags ( c:int -- str )
  ""
  c 32 _bit? [ "\t\t\t\t\tHIGH_ENTROPY_VA\n" cat ] when
  c 64 _bit? [ "\t\t\t\t\tDYNAMIC_BASE\n" cat ] when
  c 128 _bit? [ "\t\t\t\t\tFORCE_INTEGRITY\n" cat ] when
  c 256 _bit? [ "\t\t\t\t\tNX_COMPAT\n" cat ] when
  c 512 _bit? [ "\t\t\t\t\tNO_ISOLATION\n" cat ] when
  c 1024 _bit? [ "\t\t\t\t\tNO_SEH\n" cat ] when
  c 2048 _bit? [ "\t\t\t\t\tNO_BIND\n" cat ] when
  c 4096 _bit? [ "\t\t\t\t\tAPPCONTAINER\n" cat ] when
  c 8192 _bit? [ "\t\t\t\t\tWDM_DRIVER\n" cat ] when
  c 16384 _bit? [ "\t\t\t\t\tGUARD_CF\n" cat ] when
  c 32768 _bit? [ "\t\t\t\t\tTERMINAL_SERVICE_AWARE\n" cat ] when ;

\ A 32-bit field of the optional header shown as 8 hex digits.
: _f32 ( e:bytes a32:int a64:int -- str )
  e a32 a64 4 _ofu 8 _h ;

\ A 32-bit field shown with the digits of an address (16 in PE32+).
: _fa ( e:bytes a32:int a64:int -- str )
  e a32 a64 4 _ofu e _aw _h ;

\ A field of the width of the address (4 bytes in PE32, 8 in PE32+) shown as aw hex digits.
: _fw ( e:bytes a32:int a64:int -- str )
  e a32 a64 e _aw 2 div _ofu e _aw _h ;

: _fv ( e:bytes a32:int a64:int -- str )
  e a32 a64 2 _ofu int>str ;

: _magic-text ( e:bytes -- str )
  e 0 0 2 _ofu 4 _h "\t" cat e _plus? [ "(PE32+)" ] [ "(PE32)" ] if cat ;

: _subsystem-text ( e:bytes -- str )
  e 68 68 2 _ofu :> s
  s 8 _h _subsystems s 16 int>str-radix util:name-in-table dup len 0 = [ drop ] [ "\t" swap cat cat ] if ;

: _opt-text ( e:bytes -- str )
  "Time/Date" e e _coff 4 + 4 _u _ctime _tline
  "Magic" e _magic-text _tline cat
  "MajorLinkerVersion" e 2 2 1 _ofu int>str _tline cat
  "MinorLinkerVersion" e 3 3 1 _ofu int>str _tline cat
  "SizeOfCode" e 4 4 _fa _tline cat
  "SizeOfInitializedData" e 8 8 _fa _tline cat
  "SizeOfUninitializedData" e 12 12 _fa _tline cat
  "AddressOfEntryPoint" e 16 16 _fa _tline cat
  "BaseOfCode" e 20 20 _fa _tline cat
  e _plus? [ "" ] [ "BaseOfData" e 24 24 _f32 _tline ] if cat
  "ImageBase" e 28 24 _fw _tline cat
  "SectionAlignment" e 32 32 _f32 _tline cat
  "FileAlignment" e 36 36 _f32 _tline cat
  "MajorOSystemVersion" e 40 40 _fv _tline cat
  "MinorOSystemVersion" e 42 42 _fv _tline cat
  "MajorImageVersion" e 44 44 _fv _tline cat
  "MinorImageVersion" e 46 46 _fv _tline cat
  "MajorSubsystemVersion" e 48 48 _fv _tline cat
  "MinorSubsystemVersion" e 50 50 _fv _tline cat
  "Win32Version" e 52 52 _f32 _tline cat
  "SizeOfImage" e 56 56 _f32 _tline cat
  "SizeOfHeaders" e 60 60 _f32 _tline cat
  "CheckSum" e 64 64 _f32 _tline cat
  "Subsystem" e _subsystem-text _tline cat
  "DllCharacteristics" e 70 70 2 _ofu :> dc
  dc 8 _h _tline cat dc _dll-flags cat
  "SizeOfStackReserve" e 72 72 _fw _tline cat
  "SizeOfStackCommit" e 76 80 _fw _tline cat
  "SizeOfHeapReserve" e 80 88 _fw _tline cat
  "SizeOfHeapCommit" e 84 96 _fw _tline cat
  "LoaderFlags" e 88 104 _f32 _tline cat
  "NumberOfRvaAndSizes" e 92 108 _f32 _tline cat ;

\ ---- the data directory ----

\ The number of directory entries that are in the optional header: at most 16 and not more than the header holds.
: _ndirs ( e:bytes -- int )
  e 92 108 4 _ofu 16 min
  e _optsz e 96 112 _of - 8 div 0 max min ;

\ The RVA and the size of directory entry n, zero for an entry that is not there.
: _dir ( e:bytes n:int -- list )
  n e _ndirs < [
    e _opt e 96 112 _of + n 8 * + :> p
    { e p 4 _u e p 4 + 4 _u }
  ] [ { 0 0 } ] if ;

: _dir-line ( e:bytes n:int -- str )
  e n _dir :> d
  "Entry " n 16 int>str-radix cat " " cat
  d 0 nth e _aw _h cat " " cat
  d 1 nth 8 _h cat " " cat
  _directories n nth cat "\n" cat ;

: _dir-block ( e:bytes -- str )
  "\nThe Data Directory\n" 0 16 range [ e swap _dir-line ] map "" join cat ;

\ ---- the section table ----

: _vma ( e:bytes sec:record -- str )
  e _image-base sec "rva" get + e _aw _h ;

: _sec-row ( e:bytes i:int sec:record -- str )
  i int>str 3 util:pad-left " " cat
  sec "name" get 13 util:pad-right cat " " cat
  sec "size" get 8 _h cat "  " cat
  e sec _vma cat "  " cat
  e sec _vma cat "  " cat
  sec "ptr" get 8 _h cat "  " cat
  "2**" cat sec "align" get int>str cat "\n" cat
  "                  " cat sec "chars" get sec "ptr" get _sec-flags cat "\n" cat ;

: _sec-title ( e:bytes -- str )
  e _plus?
  [ "\nSections:\nIdx Name          Size      VMA               LMA               File off  Algn\n" ]
  [ "\nSections:\nIdx Name          Size      VMA       LMA       File off  Algn\n" ] if ;

: _sec-table ( e:bytes secs:list -- str )
  e _sec-title
  0 secs len range [ :> i e i secs i nth _sec-row ] map "" join cat
  e _nsec _more-line cat ;

\ ---- imports and exports: where in the sections the tables are ----

\ The index of the first section that holds the RVA, or -1.
: _find-sec ( secs:list addr:int -- int )
  secs [ :> s addr s "rva" get >= addr s "rva" get s "size" get + < and ] find ;

\ The bytes of a section (its size from the raw data pointer), E_COERCE when the file ends first.
: _sec-data ( e:bytes sec:record -- bytes )
  e sec "ptr" get sec "size" get "the data of section " sec "name" get cat util:need-bytes
  e sec "ptr" get dup sec "size" get + slice ;

\ The text up to the first NUL of d from `from` on, at most to `to`.
: _cut ( d:bytes from:int to:int -- str )
  from to >= [ "" ] [
    d from to slice bytes>latin1 "\x00" split 0 nth ] if ;

\ ---- imports (the layout of pe_print_idata of binutils) ----

\ The five words of the descriptor at offset i of the section data.
: _imp-word ( d:bytes i:int k:int -- int )
  d i k 4 * + 4 _u ;

\ The descriptor ends the table: it is empty, or its DLL name is outside the section.
: _imp-stop? ( d:bytes cx:record i:int -- bool )
  d i 0 _imp-word 0 = d i 4 _imp-word 0 = and
  d i 3 _imp-word cx "adj" get - dup 0 < swap cx "size" get >= or
  or ;

\ One thunk (a lookup table entry) at offset p of the data: does it end the list?
: _thunk-stop? ( d:bytes cx:record p:int -- bool )
  d p 4 _u :> low
  cx "plus" get [ d p 4 + 4 _u ] [ 0 ] if :> high
  low 0 = high 0 = and
  cx "plus" get [ high 2147483648 band 0 = ] [ low 2147483648 band 0 = ] if
  low cx "adj" get - :> amt
  amt 0 < amt cx "size" get > or amt 2 + cx "size" get >= or and
  or ;

: _thunk-text ( d:bytes cx:record p:int bound:int -- str )
  d p 4 _u :> low
  cx "plus" get [ d p 4 + 4 _u ] [ 0 ] if :> high
  cx "plus" get [ high ] [ low ] if 2147483648 band :> ord?
  ord? 0 <> [
    cx "plus" get [
      "\t" high 16 int>str-radix cat low 8 _h cat "\t " cat
      high 2147483647 band 16 int>str-radix 4 util:pad-left cat low 8 _h cat "  <none>" cat
    ] [
      "\t" low 8 _h cat "\t " cat low 2147483647 band 16 int>str-radix 4 util:pad-left cat "  <none>" cat
    ] if
  ] [
    low cx "adj" get - :> amt
    "\t" low 4 _h cat "\t " cat d amt 2 _u int>str 4 util:pad-left cat "  " cat
    d amt 2 + cx "size" get _cut cat
  ] if
  bound 0 < [ ] [ "\t" bound 4 _h cat cat ] if
  "\n" cat ;

\ The thunks of one descriptor: the lookup table at hint (the address table when hint is 0), with the bound addresses
\ when the time stamp is not 0.
: _thunks ( d:bytes cx:record hint:int first:int stamp:int -- str )
  cx "adj" get :> adj
  cx "size" get :> size
  cx "plus" get [ 8 ] [ 4 ] if :> pw
  hint adj - :> idx
  first adj - :> fidx
  idx 0 < idx size > or [ 0 ] [ size idx - pw div 2000 min ] if :> maxn
  0 maxn range [ :> q d cx q pw * idx + _thunk-stop? ] find :> stop
  stop 0 < [ maxn ] [ stop ] if :> n
  stamp 0 <> first 0 <> and first hint <> and fidx 0 >= and :> bound?
  0 n range [
    :> k
    k pw * :> j
    d cx idx j + bound? fidx j + pw + size <= and [ d fidx j + 4 _u ] [ -1 ] if _thunk-text
  ] map "" join ;

: _imp-desc ( d:bytes cx:record i:int -- str )
  d i 0 _imp-word :> hint
  d i 1 _imp-word :> stamp
  d i 2 _imp-word :> fwd
  d i 3 _imp-word :> dll
  d i 4 _imp-word :> first
  " " i cx "adj" get + 8 _h cat "\t" cat
  hint 8 _h cat " " cat stamp 8 _h cat " " cat fwd 8 _h cat " " cat dll 8 _h cat " " cat first 8 _h cat "\n" cat
  d cx i _imp-stop? [ ] [
    "\n\tDLL Name: " cat d dll cx "adj" get - cx "size" get _cut cat "\n" cat
    "\tvma:  Hint/Ord Member-Name Bound-To\n" cat
    d cx hint 0 = [ first ] [ hint ] if first stamp _thunks cat
    "\n" cat
  ] if ;

: _imp-rows ( d:bytes cx:record off:int -- str )
  cx "size" get off - 20 div 2000 min 0 max :> n
  0 n range [ 20 * off + :> i d cx i _imp-stop? ] find :> stop
  stop 0 < [ n ] [ stop 1 + ] if :> shown
  0 shown range [ :> q d cx q 20 * off + _imp-desc ] map "" join ;

: _imports ( e:bytes secs:list -- str )
  e 1 _dir :> dir
  dir 0 nth :> rva
  dir 1 nth :> dsize
  rva 0 = dsize 0 = and [ "" exit ] when
  secs rva _find-sec :> k
  k 0 < [ "\nThere is an import table, but the section containing it could not be found\n" exit ] when
  secs k nth :> sec
  sec "ptr" get 0 = [
    "\nThere is an import table in " sec "name" get cat ", but that section has no contents\n" cat exit ] when
  "\nThere is an import table in " sec "name" get cat " at 0x" cat e _image-base rva + 16 int>str-radix cat "\n" cat
  "\nThe Import Tables (interpreted " cat sec "name" get cat " section contents)\n" cat
  " vma:            Hint    Time      Forward  DLL       First\n                 Table   Stamp     Chain    Name      Thunk\n" cat
  { { "adj" sec "rva" get } { "size" sec "size" get } { "plus" e _plus? } } >record :> cx
  e sec _sec-data cx rva sec "rva" get - _imp-rows cat ;

\ ---- exports (the layout of pe_print_edata of binutils) ----

\ The data is the section; adj is its RVA. Is the RVA a place in the section (an offset 0 to size)?
: _in-sec? ( rva:int cx:record -- bool )
  rva cx "adj" get >= rva cx "adj" get - cx "size" get <= and ;

: _eat-line ( d:bytes cx:record i:int -- str )
  d cx "eat" get cx "adj" get - i 4 * + 4 _u :> member
  member 0 = [ "" ] [
    "\t[" i int>str 4 util:pad-left cat "] +base[" cat i cx "base" get + int>str 4 util:pad-left cat "] " cat
    member 4 _h cat " " cat
    member cx _in-sec? [
      "Forwarder RVA -- " cat d member cx "adj" get - cx "size" get _cut cat "\n" cat
    ] [ "Export RVA\n" cat ] if
  ] if ;

: _npt-line ( d:bytes cx:record i:int -- str )
  d cx "npt" get cx "adj" get - i 4 * + 4 _u :> name
  d cx "ot" get cx "adj" get - i 2 * + 2 _u :> ord
  "\t[" ord int>str 4 util:pad-left cat "] " cat
  name cx "adj" get - :> off
  off 0 < off cx "size" get >= or
  [ "<corrupt offset: " cat name 16 int>str-radix cat ">" cat ]
  [ d off cx "size" get _cut cat ] if
  "\n" cat ;

\ A table of count entries of esize bytes at the RVA: is it outside the section?
: _bad-table? ( cx:record rva:int count:int esize:int -- bool )
  rva count esize * + cx "adj" get - :> end
  end 0 < end cx "size" get >= or ;

: _eat-text ( d:bytes cx:record -- str )
  cx "nf" get :> nf
  cx cx "eat" get nf 4 _bad-table? [
    "\tInvalid Export Address Table rva (0x" cx "eat" get 16 int>str-radix cat ") or entry count (0x" cat
    nf 16 int>str-radix cat ")\n" cat
  ] [
    0 nf 2000 min range [ :> q d cx q _eat-line ] map "" join nf _more-line cat
  ] if ;

: _npt-text ( d:bytes cx:record -- str )
  cx "nn" get :> nn
  cx cx "npt" get nn 4 _bad-table? cx cx "ot" get nn 2 _bad-table? or [
    "\tInvalid Name Pointer Table rva (0x" cx "npt" get 16 int>str-radix cat ") or entry count (0x" cat
    nn 16 int>str-radix cat ")\n" cat
  ] [
    0 nn 2000 min range [ :> q d cx q _npt-line ] map "" join nn _more-line cat
  ] if ;

\ The export directory at offset o of the data d (the section of the record cx).
: _edt-text ( d:bytes cx:record o:int aw:int -- str )
  d o 12 + 4 _u :> name
  d o 16 + 4 _u :> base
  d o 20 + 4 _u :> nf
  d o 24 + 4 _u :> nn
  d o 28 + 4 _u :> eat
  d o 32 + 4 _u :> npt
  d o 36 + 4 _u :> ot
  cx "base" base put "nf" nf put "nn" nn put "eat" eat put "npt" npt put "ot" ot put :> cx2
  {
    "\nThe Export Tables (interpreted " cx "sec" get " section contents)\n\n"
    "Export Flags \t\t\t" d o 4 _u 16 int>str-radix "\n"
    "Time/Date stamp \t\t" d o 4 + 4 _u 16 int>str-radix "\n"
    "Major/Minor \t\t\t" d o 8 + 2 _u int>str "/" d o 10 + 2 _u int>str "\n"
    "Name \t\t\t\t" name aw _h
    name cx _in-sec? [ " " d name cx "adj" get - cx "size" get _cut "\n" cat cat ] [ "(outside .edata section)\n" ] if
    "Ordinal Base \t\t\t" base int>str "\n"
    "Number in:\n"
    "\tExport Address Table \t\t" nf 8 _h "\n"
    "\t[Name Pointer/Ordinal] Table\t" nn 8 _h "\n"
    "Table Addresses\n"
    "\tExport Address Table \t\t" eat aw _h "\n"
    "\tName Pointer Table \t\t" npt aw _h "\n"
    "\tOrdinal Table \t\t\t" ot aw _h "\n"
    "\nExport Address Table -- Ordinal Base " base int>str "\n"
    d cx2 _eat-text
    "\n[Ordinal/Name Pointer] Table\n"
    d cx2 _npt-text
  } "" join ;

: _exports ( e:bytes secs:list -- str )
  e 0 _dir :> dir
  dir 0 nth :> rva
  dir 1 nth :> dsize
  rva 0 = dsize 0 = and [ "" exit ] when
  secs rva _find-sec :> k
  k 0 < [ "\nThere is an export table, but the section containing it could not be found\n" exit ] when
  secs k nth :> sec
  sec "ptr" get 0 = [
    "\nThere is an export table in " sec "name" get cat ", but that section has no contents\n" cat exit ] when
  "\nThere is an export table in " sec "name" get cat " at 0x" cat e _image-base rva + 16 int>str-radix cat "\n" cat
  rva sec "rva" get - :> o
  sec "size" get o - 40 < [
    "\nThere is an export table in " cat sec "name" get cat ", but it is too small (" cat sec "size" get o - int>str cat ")\n" cat exit ] when
  { { "adj" sec "rva" get } { "size" sec "size" get } { "sec" sec "name" get } } >record :> cx
  e sec _sec-data cx o e _aw _edt-text cat ;

\ ---- the COFF symbols ----

: _symbols ( e:bytes -- str )
  e e _coff 12 + 4 _u :> n
  n 0 = [ "SYMBOL TABLE:\nno symbols\n\n\n" ] [
    "SYMBOL TABLE:\n(" n int>str cat " symbols not shown)\n\n\n" cat ] if ;

\ ---- the report ----

: _report ( e:bytes -- str )
  e _sections :> secs
  {
    e _dos-block
    "file format " e _format "\n"
    "architecture: " e _arch ", flags 0x" e _bfd-flags 8 _h ":\n"
    e _bfd-flags _flag-names "\n"
    "start address 0x" e _image-base e 16 16 4 _ofu + e _aw _h "\n"
    "\n"
    e e _coff 18 + 2 _u _characteristics
    "\n"
    e _opt-text
    e _dir-block
    e secs _imports
    e secs _exports
    e secs _sec-table
    e _symbols
  } "" join ;

: info ( data:bytes -- str )
  "PE Info: a report on a PE32 or PE32+ image (.exe, .dll, .sys) in the layout of GNU objdump -x (binutils 2.42): the DOS header fields, the architecture and BFD flags, the characteristics, the optional header (linker and OS versions, entry point, image base, alignments, subsystem, DLL characteristics, stack and heap sizes), the 16 data directory entries, the import tables with the DLL names and the function names, hints and ordinals, the export tables, and the section table with sizes, addresses, file offsets, alignment and the BFD section flags. At most 2,000 rows are shown for a table, with a line telling how many more there are. The time stamp is shown in UTC. The COFF symbol table, the resource, exception, relocation, debug, TLS, bound and delay import tables are not interpreted: objdump prints some of them with -p, and here the data directory shows where they are. Data that is not a PE image, or a header or section table that runs past the end of the data, is E_COERCE with the offset." doc
  "Forensics" category
  data _context _report ;

META: info
  use-when "You have a Windows PE executable or DLL as hex or bytes and want its headers, imports, exports and sections, in objdump style, without running it." ;
  see-also filetype:detect filetype:scan elf:info ;
  link "https://learn.microsoft.com/en-us/windows/win32/debug/pe-format" "PE Format on Microsoft Learn" ;
  checks input magic-bytes format "pe" ;
;
