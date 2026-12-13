\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ bitplane: take chosen bits (bit planes) of chosen bytes out of a raw byte buffer, packed into bytes, and write a
\ message back into them (the least-significant-bit steganography of images, audio and any other raw data). Written in
\ FL on the core words; there are no primitives. The buffer is read as pixels of a few bytes (a layout such as rgb), the
\ bytes of the selected channels of each pixel, in order, are the carriers, and from each carrier the selected bits are
\ taken. The work is done on the whole buffer at once, not byte by byte, so that a megabyte takes some ten thousand VM
\ steps: one translate turns every byte into the symbol of its selected bits; the bytes of the channels that are not
\ wanted are marked with a repeating xor and cut out at the marks; channels that are wanted in another order, or that
\ are written back into a part of the pixel, are spread to their places one bit at a time with a split and a join; and
\ the symbols are packed into bytes (and unpacked) by reading them as one big number, in chunks of at most 16000 bits
\ (the limit of an integer is 16384 bits when untrusted), with str>int-radix and int>str-radix in a radix of two to the
\ number of bits to a carrier (so that at most 5 bits). Errors are raised with fail-range.
IN: bitplane

\ How the bytes of a pixel are laid out in the buffer.
CHOICE: bitplane-layout
  option gray "One byte a pixel, the channel y (also any buffer in which every byte is a carrier)." ;
  option ga "Two bytes a pixel: gray, alpha (the channels y and a)." ;
  option rgb "Three bytes a pixel: red, green, blue." ;
  option rgba "Four bytes a pixel: red, green, blue, alpha." ;
  option bgr "Three bytes a pixel: blue, green, red (the order of a BMP file)." ;
  option bgra "Four bytes a pixel: blue, green, red, alpha." ;
  option argb "Four bytes a pixel: alpha, red, green, blue." ;
  option abgr "Four bytes a pixel: alpha, blue, green, red." ;
;

\ How the bits are packed into the bytes of the message.
CHOICE: bitplane-order
  option msb "The first bit is the high bit of the first byte (what StegSolve writes, and what most CTF tools expect)." ;
  option lsb "The first bit is the low bit of the first byte." ;
;

\ ---- tables ----

\ The bytes with the bits turned round, as a translate table.
MEMO: _rev-table ( -- bytes )
  0 256 range [
    :> b
    { 0 1 2 3 4 5 6 7 } 0 [ :> p 2 * b p shr 1 band + ] reduce
  ] map list>bytes ;

\ The digit of a symbol (0 to 31) in a radix of up to 32: 0 to 9, then a to v. What is not a symbol (32 and over, the mark
\ of a channel that is not wanted) is a space.
MEMO: _digit-table ( -- bytes )
  0 256 range [
    :> v
    {
      [ v 10 < ] [ v 48 + ]
      [ v 32 < ] [ v 87 + ]
      [ 32 ]
    } cond
  ] map list>bytes ;

\ The symbol of a digit character, the table that reverses _digit-table.
MEMO: _value-table ( -- bytes )
  0 256 range [
    :> c
    {
      [ c 48 58 between? ] [ c 48 - ]
      [ c 97 119 between? ] [ c 87 - ]
      [ 0 ]
    } cond
  ] map list>bytes ;

\ The symbols below 32 as they are, and 32 and over (the mark of a byte that is not a carrier) as 0.
MEMO: _clear-table ( -- bytes )
  0 256 range [ dup 32 < [ ] [ drop 0 ] if ] map list>bytes ;

\ The symbol made of the bits planes of the byte b: the first plane is the high bit of the symbol.
: _symbol ( b:int planes:list -- int )
  planes 0 [ :> p 2 * b p shr 1 band + ] reduce ;

\ The table from a byte to its symbol.
: _sym-table ( planes:list -- bytes )
  0 256 range [ planes _symbol ] map list>bytes ;

\ The table that clears the selected bits of a byte.
: _keep-table ( planes:list -- bytes )
  planes 0 [ 1 swap shl bor ] reduce :> mask
  0 256 range [ mask bnot band ] map list>bytes ;

\ The table from a symbol to the byte that has its bits in the selected places.
: _scatter-table ( planes:list -- bytes )
  planes len :> m
  0 256 range [
    :> v
    0 m range 0 [
      :> j
      planes j nth :> p
      v m 1 - j - shr 1 band p shl bor
    ] reduce
  ] map list>bytes ;

\ ---- parameters ----

\ A whole number of digits as an int, or E_RANGE.
: _digits-int ( s:str what:str -- int )
  s len 0 =
  s str>codes [ dec-digit? ] all? not or
  s len 3 > or
  [ what " must be a whole number" cat fail-range ] when
  s str>int ;

\ The bits from a to b, up or down.
: _span ( a:int b:int -- list )
  a b <= [ a b 1 + range ] [ b a 1 + range rev ] if ;

\ The bits a token of the bits parameter stands for: 5 is bit 5, 3-1 is bits 3, 2 and 1 (in that order).
: _plane-range ( tok:str -- list )
  tok "-" split :> ends
  {
    [ ends len 1 = ] [ { tok "a bit number" _digits-int } ]
    [ ends len 2 = ] [
      ends 0 nth "a bit number" _digits-int
      ends 1 nth "a bit number" _digits-int _span
    ]
    [ "a bit range is two bit numbers with a minus between them" fail-range ]
  } cond ;

\ Whether no element of the list appears twice.
: _distinct? ( xs:list -- bool )
  0 xs len range [ :> i xs xs i nth index-of i = ] all? ;

\ The bits parameter as the list of bit numbers, in the order they are read: 0 is the least significant bit.
: _planes ( spec:str -- list )
  spec strip-space "," split :> parts
  [ parts [ _plane-range emit-all ] each ] collect :> planes
  planes len :> m
  {
    [ m 1 < ] [ "bits must name at least one bit" fail-range ]
    [ m 5 > ] [ "bits can name at most 5 bits of a byte" fail-range ]
    [ planes [ 0 7 between? ] all? not ] [ "a bit number is 0 to 7" fail-range ]
    [ planes _distinct? not ] [ "a bit can be named only once" fail-range ]
    [ ]
  } cond
  planes ;

\ The channel letters of a layout, in the order of the bytes of a pixel.
: _layout-names ( layout:str -- str )
  {
    [ layout "gray" = ] [ "y" ]
    [ layout "ga" = ] [ "ya" ]
    [ layout "rgb" = ] [ "rgb" ]
    [ layout "rgba" = ] [ "rgba" ]
    [ layout "bgr" = ] [ "bgr" ]
    [ layout "bgra" = ] [ "bgra" ]
    [ layout "argb" = ] [ "argb" ]
    [ layout "abgr" = ] [ "abgr" ]
    [ "unknown layout" fail-range "" ]
  } cond ;

\ The position in the pixel of a channel: its letter in the layout, or a byte number when the stride is set.
: _channel-index ( tok:str names:str k:int stride:int -- int )
  stride 0 > [
    tok "a byte position" _digits-int :> i
    i k >= [ "a byte position is 0 to the stride minus 1" fail-range ] when
    i
  ] [
    names tok index-of :> j
    tok len 1 = j 0 >= and not [ tok " is not a channel of the layout" cat fail-range ] when
    j
  ] if ;

\ The carriers of a pixel and the size of a pixel: the positions in the pixel of the selected channels, in the order
\ they are read (a list of ints), and the bytes in a pixel. With a stride, the pixel is that many bytes and the
\ channels are byte positions with commas between them.
: _channels ( layout:str channels:str stride:int -- list int )
  layout _layout-names :> names
  stride 0 > [ stride ] [ names len ] if :> k
  channels strip-space lower :> spec
  stride 0 < stride 4096 > or [ "stride is 0 to 4096" fail-range ] when
  [
    {
      [ spec "all" = spec "" = or ] [ 0 k range emit-all ]
      [ stride 0 > ] [ spec "," split [ names k stride _channel-index emit ] each ]
      [ 0 spec len range [ spec swap dup 1 + slice names k stride _channel-index emit ] each ]
    } cond
  ] collect :> idxs
  idxs len :> n
  n 0 = idxs _distinct? not or
  [ "channels must name each channel of the layout at most once, and at least one" fail-range ] when
  idxs k ;

\ ---- the bits of the buffer ----

\ The offset is within the buffer.
: _check-offset ( data:bytes offset:int -- )
  offset 0 < offset data len > or
  [ "offset is 0 to the length of the data" fail-range ] when ;

\ The digits (a string) of the symbols of t at the positions of a pixel of k bytes that are in keep, in the order of the
\ pixels. The others are marked with 32 by a repeating xor and cut out at the marks.
: _select ( t:bytes keep:list k:int -- str )
  0 k range [ keep swap index-of 0 < [ 32 ] [ 0 ] if ] map list>bytes :> marks
  t marks bxor _digit-table translate bytes>latin1 " " split "" join ;

\ The symbols at every n-th place of a stream, from the place j.
: _deinterleave ( syms:bytes n:int j:int -- bytes )
  n 1 = [ syms ] [
    0 n range [ j = [ 0 ] [ 32 ] if ] map list>bytes :> marks
    syms marks bxor _digit-table translate bytes>latin1 " " split "" join str>bytes _value-table translate
  ] if ;

\ The table that turns a symbol into the character code 100 or 101 for the bit b of the symbol.
: _bit-table ( b:int -- bytes )
  0 256 range [ b shr 1 band 100 + ] map list>bytes ;

\ The bit b of the symbols of a stream, written as the value 2 to the b into every n-th place from the place slot of a
\ stream n times as long that is zero elsewhere. Every symbol is replaced by n bytes with a split and a join, in one pass
\ for a 0 and one for a 1.
: _expand-bit ( stream:bytes n:int slot:int b:int -- bytes )
  slot zero-bytes { 1 b shl } list>bytes cat n slot - 1 - zero-bytes cat bytes>latin1 :> one
  n zero-bytes bytes>latin1 :> none
  stream b _bit-table translate bytes>latin1 "d" split none join "e" split one join latin1>bytes ;

\ The symbols of a stream (each below 2 to the m) spread to every n-th place from the place slot of a stream n times as
\ long that is zero elsewhere, one bit at a time.
: _expand ( stream:bytes m:int n:int slot:int -- bytes )
  n 1 = [ stream ] [
    stream n slot 0 _expand-bit :> first
    1 m range first [
      :> b
      :> acc
      stream n slot b _expand-bit acc bxor
    ] reduce
  ] if ;

\ The symbols of the bytes of the channels idxs of the pixels t (symbols already), in the order of the pixels and of the
\ channels in idxs, as one stream: every channel is cut out, spread and put together with xor.
: _interleave ( t:bytes idxs:list k:int m:int -- bytes )
  idxs len :> nsel
  t len k div :> npix
  npix 0 =
  [ 0 zero-bytes exit ] when
  t { idxs 0 nth } k _select str>bytes _value-table translate m nsel 0 _expand :> first
  1 nsel range first [
    :> j
    :> acc
    t { idxs j nth } k _select str>bytes _value-table translate m nsel j _expand acc bxor
  ] reduce ;

\ The digits (a string, one character for the bits of each carrier) of the selected bits of the buffer region, in the
\ order of the pixels and, within a pixel, of the selected channels.
: _digits ( region:bytes planes:list idxs:list k:int -- str )
  region planes _sym-table translate :> t
  idxs len :> nsel
  idxs sort idxs = :> ascending
  {
    [ nsel k = ascending and ] [ t _digit-table translate bytes>latin1 ]
    [ ascending ] [ t idxs k _select ]
    [ t idxs k planes len _interleave _digit-table translate bytes>latin1 ]
  } cond ;

\ The bytes of the digits of a string, read as one number in the radix of 2 to the m, in chunks of whole bytes. A last
\ group of digits that does not make whole bytes is padded with zero bits to whole bytes.
: _pack ( s:str m:int -- bytes )
  s len :> n
  16000 m div 8 div 8 * :> cs
  1 m shl :> radix
  [
    0 n cs ceil-div range [
      :> i
      s i cs * i 1 + cs * n min slice :> piece
      piece len :> pn
      "0" 8 pn 8 mod - 8 mod repeat-str :> pad
      piece pad cat radix str>int-radix
      pn 7 + 8 div 8 * m * 8 div int>be-bytes emit-all
    ] each
  ] collect-bytes ;

\ The symbols (one byte each, 0 to 2^m-1) of the bits of a message, m to a symbol, in chunks of whole bytes. A last
\ symbol that is not full is padded with zero bits.
: _unpack ( msg:bytes m:int -- bytes )
  msg len :> n
  16000 8 div m div m * :> cb
  1 m shl :> radix
  [
    0 n cb ceil-div range [
      :> i
      i cb * :> lo
      i 1 + cb * n min :> hi
      hi lo - 8 * :> bits
      bits m ceil-div :> digs
      msg lo hi lo - be-bytes>int digs m * bits - shl 1 digs m * shl + radix int>str-radix
      1 over len slice str>bytes _value-table translate emit-all
    ] each
  ] collect-bytes ;

\ The byte old with the first r bits of the symbol sym put in the first r of the planes, the other bits unchanged.
: _put-partial ( old:int sym:int planes:list r:int -- int )
  planes len :> m
  0 r range old [
    :> j
    planes j nth :> p
    1 p shl bnot band
    sym m 1 - j - shr 1 band p shl bor
  ] reduce ;

\ ---- extract ----

: extract ( data:bytes bits:str="0" layout:choice<bitplane-layout>="rgb" channels:str="all" offset:int=0 order:choice<bitplane-order>="msb" length:int=-1 stride:int=0 -- bytes )
  "Take the chosen bits of the chosen bytes of a buffer and pack them into bytes. The buffer is read from offset as pixels of the layout (rgb, rgba, bgr, bgra, argb, abgr, ga or gray; or stride bytes a pixel); the carriers are the bytes of the channels, pixel by pixel and in the order the channels are named, and from each carrier the bits named in bits are read in the order named (0 is the least significant bit; 1,0 reads bit 1 then bit 0; 7-5 reads bits 7, 6, 5). The bits are then packed into bytes, msb first (the first bit is the high bit of the first byte) or lsb first; bits that do not make a whole byte at the end are dropped. length limits the result to that many bytes (-1 for all). zsteg's bN,rgb is bits N-1 down to 0 (b2 is bits 1,0), channels rgb, and its lsb is order msb here (the first bit is the high bit), its msb is order lsb." doc
  "Steganography" category
  bits _planes :> planes
  layout channels stride _channels :> k :> idxs
  data offset _check-offset
  length -1 < [ "length is -1 or more" fail-range ] when
  planes len :> m
  idxs len :> nsel
  data len offset - k div :> npix
  length 0 >= [ length 8 * m ceil-div nsel ceil-div npix min ] [ npix ] if :> pix
  data offset offset pix k * + slice :> region
  region planes idxs k _digits :> digits
  length 0 >= [ length 8 * m ceil-div digits len min ] [ digits len ] if :> nsym
  digits 0 nsym slice m _pack :> packed
  nsym m * 8 div length 0 >= [ length min ] when :> nbytes
  packed 0 nbytes slice
  order "lsb" = [ _rev-table translate ] when ;

META: extract
  use-when "You have an image's pixels or other raw bytes and want the bits hidden in the low bit (or any bit) of its colour channels, as a message." ;
  param bits "The bits of each carrier byte to read, in order: a number from 0 (least significant) to 7, a comma list such as 1,0, or a range such as 7-5. At most 5." ;
  param layout "How the bytes of a pixel are laid out: gray (one byte), ga, rgb, rgba, bgr, bgra, argb or abgr." ;
  param channels "The channels to read and their order, as letters of the layout (r, g, b, a; y for gray), such as rgb or ba; all is every channel in byte order. With a stride: byte positions, such as 0,2." ;
  param offset "The bytes to skip at the start of the buffer, such as the header of the file." ;
  param order "How the bits fill a byte: msb (the first bit is the high bit) or lsb (the first bit is the low bit)." ;
  param length "The most bytes of the result, or -1 for all there are." ;
  param stride "The bytes in a pixel when the layout is not one of the list (the channels are then byte positions); 0 to use the layout." ;
  inverse embed ;
  see-also bitplane:embed bits:xor ;
  link "https://github.com/zed-0xff/zsteg" "zsteg, the tool whose notation the parameters follow" ;
  link "https://en.wikipedia.org/wiki/Bit_plane" "Bit plane on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Steganography" "Steganography on Wikipedia" ;
;

\ ---- embed ----

\ The buffer with the symbols (whole of them, and then a last one of which only the first r planes are used when partial
\ is true) written into the bytes from the offset on, one a byte: every byte of the pixels is a carrier.
: _embed-bulk ( data:bytes offset:int syms:bytes planes:list r:int partial:bool whole:int -- bytes )
  planes _keep-table :> keep
  planes _scatter-table :> scat
  offset whole + :> stop
  whole 0 > [
    data offset stop slice keep translate
    syms 0 whole slice scat translate bxor
  ] [ 0 zero-bytes ] if :> body
  partial [
    data stop nth syms whole nth planes r _put-partial :> lastb
    { lastb } list>bytes
  ] [ 0 zero-bytes ] if :> tail
  stop partial [ 1 + ] when :> from
  data 0 offset slice body cat tail cat data from data len slice cat ;

\ The pixels of a region (whole pixels, all of them carrying a whole symbol each) with the symbols written into the channels
\ idxs of every pixel, in the order of the pixels and of idxs. The symbols the bytes have now are xor-ed with the ones that
\ come, spread to the places of the channels, and what is different is written by xor through the scatter table.
: _embed-rows ( region:bytes syms:bytes planes:list idxs:list k:int -- bytes )
  planes len :> m
  idxs len :> nsel
  region len k div :> pb
  region planes _sym-table translate :> t
  0 k range [ idxs swap index-of 0 < [ 32 ] [ 0 ] if ] map list>bytes :> marks
  t marks bxor _clear-table translate :> told
  syms 0 pb nsel * slice :> body
  body nsel 0 _deinterleave m k idxs 0 nth _expand :> first
  1 nsel range first [
    :> j
    :> acc
    body nsel j _deinterleave m k idxs j nth _expand acc bxor
  ] reduce :> fresh
  told fresh bxor planes _scatter-table translate :> delta
  region delta bxor ;

\ The pixel px with the carriers written: the symbol g0 + j into the channel number j of idxs, for j below left.
: _embed-tail ( px:bytes syms:bytes planes:list r:int partial:bool whole:int idxs:list g0:int left:int keep:bytes scat:bytes -- bytes )
  0 left range px [
    :> j
    :> acc
    g0 j + :> g
    idxs j nth :> at
    acc at nth :> old
    {
      [ partial g whole = and ] [ old syms g nth planes r _put-partial ]
      [ keep old nth scat syms g nth nth bor ]
    } cond :> nv
    acc at nv set-nth
  ] reduce ;

\ The buffer with the symbols written into the channels idxs of the pixels (a part of each pixel, or not in the order of
\ its bytes): the pixels that take whole symbols in every channel in one go, then the one pixel that is left.
: _embed-select ( data:bytes offset:int syms:bytes planes:list r:int partial:bool whole:int need:int idxs:list k:int -- bytes )
  idxs len :> nsel
  whole nsel div :> pb
  need pb nsel * - :> left
  planes _keep-table :> keep
  planes _scatter-table :> scat
  offset pb k * + :> at1
  at1 left 0 > [ k + ] when :> from
  data 0 offset slice
  pb 0 > [ data offset at1 slice syms planes idxs k _embed-rows ] [ 0 zero-bytes ] if cat
  left 0 > [ data at1 at1 k + slice syms planes r partial whole idxs pb nsel * left keep scat _embed-tail ] [ 0 zero-bytes ] if cat
  data from data len slice cat ;

: embed ( data:bytes message:toggle{hex|utf8|latin1|base64} bits:str="0" layout:choice<bitplane-layout>="rgb" channels:str="all" offset:int=0 order:choice<bitplane-order>="msb" stride:int=0 -- bytes )
  "Write a message into the chosen bits of the chosen bytes of a buffer, the reverse of extract with the same bits, layout, channels, offset, order and stride; every other bit of the buffer is unchanged and the result is as long as the buffer. The bits of the message are written msb first or lsb first. A message of a number of bits that is not a multiple of the bits to a byte leaves the bits of the last carrier that it does not reach as they were. A message that does not fit in the buffer is E_RANGE." doc
  "Steganography" category
  bits _planes :> planes
  layout channels stride _channels :> k :> idxs
  data offset _check-offset
  planes len :> m
  idxs len :> nsel
  data len offset - k div :> npix
  message len :> mlen
  mlen 8 * m ceil-div :> need
  need npix nsel * >
  [ "the message needs " need int>str cat " carrier bytes, the buffer has " cat npix nsel * int>str cat fail-range ] when
  mlen 0 =
  [ data exit ] when
  order "lsb" = [ message _rev-table translate ] [ message ] if m _unpack :> syms
  mlen 8 * need 1 - m * - :> r
  r m < :> partial
  need partial [ 1 - ] when :> whole
  {
    [ nsel k = idxs sort idxs = and ] [ data offset syms planes r partial whole _embed-bulk ]
    [ data offset syms planes r partial whole need idxs k _embed-select ]
  } cond ;

META: embed
  use-when "You want to hide a message in the low bits of an image's pixels or other raw bytes, leaving every other bit as it was." ;
  param message "The message to write; bytes, entered as hex, text, Latin-1 or Base64." ;
  param bits "The bits of each carrier byte to write, in order: a number from 0 (least significant) to 7, a comma list such as 1,0, or a range such as 7-5. At most 5." ;
  param layout "How the bytes of a pixel are laid out: gray (one byte), ga, rgb, rgba, bgr, bgra, argb or abgr." ;
  param channels "The channels to write and their order, as letters of the layout (r, g, b, a; y for gray), such as rgb or ba; all is every channel in byte order. With a stride: byte positions, such as 0,2." ;
  param offset "The bytes to skip at the start of the buffer, such as the header of the file." ;
  param order "How the message fills the bits: msb (the high bit of a byte is written first) or lsb (the low bit first)." ;
  param stride "The bytes in a pixel when the layout is not one of the list (the channels are then byte positions); 0 to use the layout." ;
  inverse extract ;
  see-also bitplane:extract bits:xor ;
  link "https://en.wikipedia.org/wiki/Bit_plane" "Bit plane on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Steganography" "Steganography on Wikipedia" ;
;
