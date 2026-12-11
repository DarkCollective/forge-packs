\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ grille: the turning grille (Fleissner grille). A square card of an even size N has N*N/4 holes, so placed that
\ the four turns of the card by a quarter turn bring a hole over every cell of the N x N grid exactly once. The
\ letters of the text are written through the holes, the card is turned a quarter, the next letters go through the holes
\ of the new position, and so on; the cipher text is the grid read row by row. Text longer than N*N letters
\ goes by blocks of N*N letters, each into its own grid. Every byte takes part; nothing is dropped or changed.
\ The grille is described in classical cryptography texts (Eduard Fleissner von Wostrowitz, 1881, after Cardano's
\ grille) and in the public encyclopaedias.
\
\ The holes are given for the first position of the card, as pairs of row and column (counted from 1, from the top
\ left). The grid is checked: after the four turns every cell must be covered exactly once, else it is E_RANGE. In each
\ position the letters go through the holes in reading order (row by row, left to right). A turn of the card by a quarter
\ clockwise takes the cell (row, column) to (column, N-1-row), counting from 0.
\
\ How it is computed: the cells in order of writing are the holes of the four positions, each sorted. For a block of m
\ letters the cipher text is the m written cells in ascending cell order, so the reading order is a stable sort of the
\ positions 0 to m-1 by the cell they go to (cells that are not reached are skipped). Decrypting uses the inverse.
IN: grille

\ util-candidate: gather ( data:bytes perm:list -- bytes ): the bytes of data at the positions of perm, in order.
: _lift ( data:bytes perm:list -- bytes )
  perm [ data swap nth ] map list>bytes ;

\ util-candidate: perm-invert-list ( perm:list -- list ): the inverse of a permutation of 0 to len-1 held as a list
\ of any length (util:perm-invert takes bytes, so it stops at 256).
: _reverse-perm ( perm:list -- list )
  0 perm len range [ perm swap nth ] sort-by ;

\ data filled to a multiple of a with the fill letter; an empty fill leaves it as it is.
: _top-up ( data:bytes a:int fill:str -- bytes )
  data len a mod :> short
  fill len 0 = short 0 = or
  [ data ]
  [ data fill a short - repeat-str str>bytes cat ] if ;

\ The numbers in the text of the holes: spaces and commas separate them, and they must be whole numbers.
: _numbers ( holes:str -- list )
  holes util:number-tokens :> tokens
  tokens len 0 = tokens [ util:digits? not ] any? or
  [ "holes: write the holes as row,column pairs of whole numbers, like 1,1 1,2 1,3 2,2" fail-range ] when
  tokens [ str>int ] map ;

\ The holes as cell numbers 0 to size*size-1 (row * size + column), in the order given.
: _holes ( holes:str size:int -- list )
  holes _numbers :> nums
  nums len 2 mod 1 =
  [ "holes: every hole is a row and a column, so the count of numbers must be even" fail-range ] when
  nums [ dup 1 < swap size > or ] any?
  [ "holes: rows and columns are numbered from 1 to " size int>str cat fail-range ] when
  0 nums len 2 div range [ 2 * dup nums swap nth 1 - size * swap 1 + nums swap nth 1 - + ] map ;

\ One cell number after a quarter turn of the card.
: _turned ( cell:int size:int clockwise:bool -- int )
  cell size div :> r
  cell size mod :> c
  clockwise [ c size * size 1 - r - + ] [ size 1 - c - size * r + ] if ;

: _turn-all ( cells:list size:int clockwise:bool -- list )
  cells [ size clockwise _turned ] map ;

\ The cells in the order the letters of a block are written: the holes of the four positions, each in reading order.
\ Every cell must come exactly once.
: _writing ( holes:str size:int direction:str -- list )
  size 2 mod 0 = size 2 >= and
  [ ] [ "size: a turning grille needs an even size, such as 4 or 6" fail-range ] if
  direction "clockwise" = :> clockwise
  holes size _holes :> h0
  h0 len 4 * size size * <>
  [ "holes: a grille of size " size int>str cat " needs " cat size size * 4 div int>str cat " holes, not " cat h0 len int>str cat fail-range ] when
  h0 size clockwise _turn-all :> h1
  h1 size clockwise _turn-all :> h2
  h2 size clockwise _turn-all :> h3
  { h0 h1 h2 h3 } [ sort ] map util:list-flatten :> cells
  cells sort 0 size size * range <>
  [ "holes: the grille does not cover each cell exactly once when it is turned (two holes meet on one cell)" fail-range ] when
  cells ;

\ The reading order of block b of a text of n bytes (the position of every byte in the whole text).
: _block ( b:int n:int cells:list -- list )
  cells len :> area
  n b area * - area min :> m
  0 m range [ cells swap nth ] sort-by [ b area * + ] map ;

\ The positions 0 to n-1 in the order of the cipher text.
: _order ( n:int cells:list -- list )
  cells len :> area
  0 n area + 1 - area div range [ n cells _block ] map util:list-flatten ;

: encrypt ( data:bytes size:int[2..64] holes:str[1..4096] direction:choice{clockwise|anticlockwise}=clockwise fill:str[0..1,/[A-Za-z]?/]="" -- bytes )
  "Turning grille (Fleissner): a square card of even size, size x size, has holes at the given cells (row,column pairs counted from 1) for its first position; turned a quarter at a time in the given direction, its holes must cover every cell of the grid exactly once, else E_RANGE. The letters are written through the holes of each position in reading order, and the cipher text is the grid read row by row. Text longer than size x size goes by blocks. With fill empty the last block may be short (the cells not reached are skipped); with a fill letter the text is filled to whole blocks first, and decryption does not remove it. Every byte takes part; nothing is dropped." doc
  "Classical ciphers" category
  data size size * fill _top-up :> text
  text text len holes size direction _writing _order _lift ;

META: encrypt
  use-when "You have a message and a card with holes cut in it (a Fleissner turning grille), and want the letters scattered through the grid, for a puzzle or a lesson." ;
  param size "The side of the square card, an even number." ;
  param holes "The holes of the first position as row,column pairs counted from 1, like 1,1 1,2 1,3 2,2 for a 4 by 4 card." ;
  param direction "Which way the card is turned between positions." ;
  param fill "A letter to fill the last block, or empty for none." ;
  inverse decrypt ;
  see-also transposition:columnar-encrypt ;
  link "https://en.wikipedia.org/wiki/Grille_(cryptography)" "Grille on Wikipedia" ;
;

: decrypt ( data:bytes size:int[2..64] holes:str[1..4096] direction:choice{clockwise|anticlockwise}=clockwise -- bytes )
  "Undo the turning grille with the same card, size and direction: the cipher text is laid in the grid row by row and read through the holes in each position. A cipher text made with a fill letter decrypts to the filled text; the fill is not removed." doc
  "Classical ciphers" category
  data data len holes size direction _writing _order _reverse-perm _lift ;

META: decrypt
  use-when "You have turning grille ciphertext and the card (its size and holes), and want the message read back through it." ;
  param size "The side of the square card." ;
  param holes "The holes of the first position as row,column pairs counted from 1." ;
  param direction "Which way the card was turned between positions." ;
  inverse encrypt ;
  see-also transposition:columnar-decrypt ;
  link "https://en.wikipedia.org/wiki/Grille_(cryptography)" "Grille on Wikipedia" ;
;
