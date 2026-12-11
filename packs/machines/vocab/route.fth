\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ route: the route cipher. The bytes are written into a grid of the given number of columns, row by row from the
\ top left; as many rows as the text needs. They are read out along a route (a spiral, by rows or columns, a snake,
\ a diagonal) that starts at a chosen corner, in one of two senses of turning. Every byte takes part; nothing is
\ dropped or changed. A short last row has fewer cells; the cells it lacks are skipped along the route.
\ The route cipher is described in classical cryptography texts and was used in the American Civil War.
\
\ How it is computed: every route gives each cell of the grid a number, its place on the route; the reading order is
\ the positions sorted by that number (a stable sort of the positions 0 to n-1). A start corner other than the top
\ left mirrors the cell coordinates first. A mirror turns a clockwise spiral into an anticlockwise one, so a spiral that
\ starts at the top right or bottom left, as seen from the grid, swaps its sense first. An anticlockwise spiral from the
\ top left is the clockwise spiral of the transposed grid. The spiral number has a closed form: the ring around the
\ grid the cell lies on, the cells in the rings outside it, and the place along its own ring.
IN: route

\ How the bytes are read out of the grid.
CHOICE: route-kind
  option spiral "Round and round towards the centre, from the start corner, in the chosen sense of turning." ;
  option rows "Row by row, each row from the side of the start corner." ;
  option columns "Column by column, each column from the side of the start corner." ;
  option rows-snake "Row by row, each row in the opposite direction to the one before it (boustrophedon)." ;
  option columns-snake "Column by column, each column in the opposite direction to the one before it." ;
  option diagonal "Diagonal by diagonal, from the start corner; each diagonal from its first row downwards." ;
  option diagonal-snake "Diagonal by diagonal, each diagonal in the opposite direction to the one before it (zigzag)." ;
;

\ The corner where the route starts.
CHOICE: corner
  option top-left "The first cell of the first row." ;
  option top-right "The last cell of the first row." ;
  option bottom-left "The first cell of the last row." ;
  option bottom-right "The last cell of the last row." ;
;

\ The sense of turning of a spiral.
CHOICE: turn
  option clockwise "A spiral that turns clockwise." ;
  option anticlockwise "A spiral that turns anticlockwise." ;
;

\ util-candidate: gather ( data:bytes perm:list -- bytes ): the bytes of data at the positions of perm, in order.
: _gather ( data:bytes perm:list -- bytes )
  perm [ data swap nth ] map list>bytes ;

\ util-candidate: perm-invert-list ( perm:list -- list ): the inverse of a permutation of 0 to len-1 held as a list
\ of any length (util:perm-invert takes bytes, so it stops at 256).
: _inverse ( perm:list -- list )
  0 perm len range [ perm swap nth ] sort-by ;

\ data filled to a whole number of rows of width w with the pad letter; empty pad leaves it as it is.
: _filled ( data:bytes w:int pad:str -- bytes )
  data len w mod :> short
  pad len 0 = short 0 = or
  [ data ]
  [ data pad w short - repeat-str str>bytes cat ] if ;

\ The place of cell (r, c) of a rows x cols grid on the spiral that starts at the top left and turns clockwise.
: _spiral ( r:int c:int rows:int cols:int -- int )
  r c rows 1 - r - cols 1 - c - min min min :> k
  rows k 2 * - :> rr
  cols k 2 * - :> cc
  r k - :> y
  c k - :> x
  rows cols * rr cc * - {
    [ y 0 = ] [ x ]
    [ x cc 1 - = ] [ cc 1 - y + ]
    [ y rr 1 - = ] [ cc 1 - rr 1 - + cc 1 - x - + ]
    [ cc 1 - rr 1 - + cc 1 - + rr 1 - y - + ]
  } cond + ;

\ The functions ( r:int c:int -- int ) of the routes: a cell, with its row and column counted from the start corner, gives
\ its place on the route. The one wanted is chosen once by _shape, not for every cell.
: _by-rows ( rows:int cols:int -- quot )
  [ :> c :> r r cols * c + ] ;

: _by-columns ( rows:int cols:int -- quot )
  [ :> c :> r c rows * r + ] ;

: _by-rows-snake ( rows:int cols:int -- quot )
  [ :> c :> r r cols * r 2 mod 0 = [ c ] [ cols 1 - c - ] if + ] ;

: _by-columns-snake ( rows:int cols:int -- quot )
  [ :> c :> r c rows * c 2 mod 0 = [ r ] [ rows 1 - r - ] if + ] ;

: _by-diagonal ( rows:int cols:int -- quot )
  [ :> c :> r r c + rows * r + ] ;

: _by-diagonal-snake ( rows:int cols:int -- quot )
  [ :> c :> r r c + rows * r c + 2 mod 1 = [ r ] [ rows 1 - r - ] if + ] ;

\ The spiral, turned over (rows and columns swapped) for an anticlockwise one.
: _by-spiral ( rows:int cols:int turned:bool -- quot )
  turned [ [ :> c :> r c r cols rows _spiral ] ] [ [ :> c :> r r c rows cols _spiral ] ] if ;

: _shape ( route:str rows:int cols:int turned:bool -- quot )
  route {
    "rows" [ rows cols _by-rows ]
    "columns" [ rows cols _by-columns ]
    "rows-snake" [ rows cols _by-rows-snake ]
    "columns-snake" [ rows cols _by-columns-snake ]
    "diagonal" [ rows cols _by-diagonal ]
    "diagonal-snake" [ rows cols _by-diagonal-snake ]
    [ rows cols turned _by-spiral ]
  } case ;

\ The positions 0 to n-1 in the order of reading. A start corner other than the top left counts the row from the
\ bottom (fr) and the column from the right (fc); a mirror turns the sense of a spiral round, so an odd number of them
\ swaps it. Everything that does not depend on the cell is worked out here, once.
: _order ( n:int cols:int route:str start:str sense:str backwards:bool -- list )
  n cols + 1 - cols div :> rows
  start "bottom-left" = start "bottom-right" = or :> fr
  start "top-right" = start "bottom-right" = or :> fc
  sense "anticlockwise" = fr fc <> <> :> turned
  fr [ rows 1 - -1 ] [ 0 1 ] if :> sr :> ar
  fc [ cols 1 - -1 ] [ 0 1 ] if :> sc :> ac
  route rows cols turned _shape :> shape
  0 n range [ :> i i cols div sr * ar + i cols mod sc * ac + shape call ] sort-by
  backwards [ rev ] when ;

: encrypt ( data:bytes columns:int[1..4096] route:choice<route-kind>=spiral start:choice<corner>=top-left sense:choice<turn>=clockwise backwards:bool=false pad:str[0..1,/[A-Za-z]?/]="" -- bytes )
  "Route cipher: the bytes are written row by row into a grid of the given number of columns (as many rows as the text needs) and read out along the route. The routes are spiral (inwards, in the chosen sense), rows, columns, rows-snake and columns-snake (each line in the opposite direction to the one before), diagonal and diagonal-snake. The route starts at the start corner; with backwards it is read the other way round (a spiral then goes outwards). With pad empty a short last row has fewer cells, which the route skips; with a pad letter the last row is filled with it first, and decryption does not remove it. Every byte takes part; nothing is dropped." doc
  "Classical ciphers" category
  data columns pad _filled :> text
  text text len columns route start sense backwards _order _gather ;

META: encrypt
  use-when "You have a message and a grid width and want a route cipher, the text written in a grid and read out by a spiral or another path, for a puzzle or a lesson." ;
  param columns "How many columns the grid has; the rows follow from the length of the text." ;
  param route "How the grid is read out: spiral, rows, columns, rows-snake, columns-snake, diagonal or diagonal-snake." ;
  param start "The corner where the route starts." ;
  param sense "The sense of turning of a spiral; the other routes ignore it." ;
  param backwards "Read the route the other way round: a spiral goes outwards, from its end to its start." ;
  param pad "A pad letter to fill the last row, or empty for none." ;
  inverse decrypt ;
  see-also transposition:columnar-encrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher#Route_cipher" "Route cipher on Wikipedia" ;
;

: decrypt ( data:bytes columns:int[1..4096] route:choice<route-kind>=spiral start:choice<corner>=top-left sense:choice<turn>=clockwise backwards:bool=false -- bytes )
  "Undo the route cipher with the same grid width and route: the bytes are laid back along the route and read off row by row. A cipher text made with a pad letter decrypts to the padded text; the pad is not removed." doc
  "Classical ciphers" category
  data data len columns route start sense backwards _order _inverse _gather ;

META: decrypt
  use-when "You have route cipher ciphertext, the grid width and the route, and want the text back in its original order." ;
  param columns "How many columns the grid had." ;
  param route "The route used to encrypt." ;
  param start "The start corner used to encrypt." ;
  param sense "The sense of turning used to encrypt." ;
  param backwards "Whether the route was read backwards." ;
  inverse encrypt ;
  see-also transposition:columnar-decrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher#Route_cipher" "Route cipher on Wikipedia" ;
;
