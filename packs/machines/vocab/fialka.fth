\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fialka: the Fialka M-125 (and M-125-3) cipher machine of the Soviet Union and the Warsaw Pact: ten wheels of 30
\ contacts, an entry disc, a reflector, a punched key card (the Kommutator) and a Cyrillic or Latin keyboard. One word,
\ fialka:crypt, with a mode (encrypt or decrypt), because the machine is not reciprocal (see "The reflector").
\
\ SOURCES (public). The wheel wirings, the positions of the advance blocking pins, the entry disc, the reflector and the
\ Czech Latin key mapping are the published reconstructions of Crypto Museum, transcribed here as data:
\  - Crypto Museum, "Fialka Reference Manual" version 2.0, by Paul Reuvers and Marc Simons
\    (https://www.cryptomuseum.com/pub/files/Fialka_200.pdf, linked from https://www.cryptomuseum.com/crypto/fialka/man.htm):
\    chapter 3.3 (the wheels, ring and core settings, wiring tables), section 3.3.8 (wheel stepping), section 3.7 (the
\    sequence of events, the order of the substitutions), chapter 4.6 (card reader) and 4.7 (entry disc), chapter 4.9 (the
\    Magic Circuit, with the isolated contact 13).
\  - fialka_xml.zip, version 0.10 (25 December 2017), from https://www.cryptomuseum.com/crypto/fialka/files/fialka_xml.zip:
\    Wheels/68.xml (id 68, Soviet Union, authors Paul Reuvers and Marc Simons, 2017-07-05), Wheels/3K.xml (id 3K, Poland,
\    authors David Hamer and Tom Perera, 2014-07-03), Wheels/5K.xml (id 5K, Hungary) and Wheels/6K.xml (id 6K,
\    Czechoslovakia), both by Paul Reuvers and Marc Simons, 2014-07-05; and Machines/M-125-3MR2.xml for the entry disc,
\    the reflector (its coding and decoding wirings) and the Latin key mapping for country CZ.
\  - https://www.cryptomuseum.com/crypto/fialka/ (the main page), .../wiring.htm and .../magic.htm, and the reference table of
\    wheel positions on https://www.cryptomuseum.com/crypto/fialka/m125_3/rus.htm (see the test vectors).
\ Only the tables the vocabulary needs are transcribed (by a script, from the XML as published); no text is copied.
\
\ THE DATA. wheel-wirings: for each wheel set and wheel label (А Б В Г Д Е Ж З И К, numbered 1 to 10; key "68А" is set 68,
\ wheel А) the 30 marks that the 30 input contacts lead to, input on the right side of the wheel as mounted. wheel-pins: the
\ marks beside which the rim of the wheel has an advance blocking pin, with the ring setting at А. entry-disc, reflector-coding,
\ reflector-decoding and latin-keys are as in the M-125-3MR2 file. They are named data (public MEMO words) so that they can
\ be corrected. The default set is 68, the Soviet one (the machine in the reference table of the museum); 3K, 5K and 6K are
\ a choice. The contacts and marks are numbered in the order А Б В Г Д Е Ж З И К Л М Н О П Р С Т У Ф Х Ц Ч Ш Щ Ы Ь Ю Я Й
\ (contact 1 to 30), which is not the alphabetical order of Russian (manual, chapter 3.3).
\
\ THE ORDER OF EVENTS (manual 3.7, all numbers here 0 to 29): a key is pressed; its contact goes through the key card
\ (the Kommutator; its rows and columns are both used, so the inverse card is applied on the way out) and the entry disc; it is
\ turned by +3 (the entry disc's contact 1 is three places from the letter above the ruler); it passes the wheels 10 to 1
\ and, at each wheel with window mark p, ring r and core setting t, x -> W[(x + p + r - t) mod 30] - (p + r - t); -3 and the
\ reflector; +3; the wheels 1 to 10 with the inverse wiring; -3; the entry disc and the card back; the letter is printed;
\ and only then the wheels are stepped. With a core put in side 2 up, the wiring is the mirror image of its inverse, neg o
\ inverse(W) o neg with neg(x) = minus x mod 30 (the manual gives no formula for the mirrored wiring: this one is the
\ natural reading and is NOT checked against a published value). A core may sit in any wheel (core order).
\
\ THE REFLECTOR. Contact 13 is isolated: a signal that reaches it does not return into the drum, and the plain-text code of the
\ key that was pressed is printed, so a letter can encipher to itself (the wiring file maps 13 to 13). The coding and decoding
\ reflectors differ on the three contacts 16, 18 and 24, which the Magic Circuit connects in a cycle (coding 16 to 18 to 24 to 16, decoding
\ the other way round), the rest being the same 13 pairs: the machine is not reciprocal, so a message enciphered in mode
\ encrypt is deciphered in mode decrypt with the same key. The plain-text mode of the MODE switch is not modelled.
\
\ STEPPING (manual 3.3.8, which this implements, checked against the museum's table of wheel positions): after each letter all the
\ wheels step unless blocked by an advance blocking pin. The even wheels (2 4 6 8 10) turn one way and the odd ones (1 3 5 7 9)
\ the other; the window mark of an odd wheel goes to the next mark in the order above, that of an even wheel to the previous
\ one. Wheel 2 always steps and wheel 9 always steps. Wheel 4 steps if wheel 2 steps and wheel 2 has no pin at its sensing place,
\ wheel 6 if wheel 4 stepped and has no pin, and so on to 10; the odd wheels in the same way from 9 down: wheel 7 steps if wheel 9
\ stepped and has no pin, and so on down to 1. The sensing place of a wheel is the pin position 17 marks further on than the
\ window mark for the even wheels and 20 marks further on for the odd ones, plus the ring setting (the ring moves the pins). The
\ sign of the ring-setting term is the reading of the frame of the wheel in the manual (the same +r as in the substitution) and
\ is NOT checked against a published example: every published row has ring A.
\
\ KEYBOARDS. cyrillic: contact i is the i-th mark of the order above. latin: the Czech key mapping of the museum's XML file
\ (the key-top character on each contact, which carries the digits 5 7 8 2 on four keys besides the 26 letters), so the
\ characters F A D U L T 5 P B R K V Z J G H C N E 7 Q W X I O S M 8 Y 2 are the keys; other characters are kept or
\ dropped (others). The M-125-3's NumLock (30/10), the digit shifts, the keyboard-to-card wiring of the 3MR2 file (the manual's
\ own table, the identity, is used) and the 5-bit tape are not modelled.
\
\ SETTINGS are given slot by slot (slot 1 is next to the reflector, 10 next to the entry disc): wheels (the labels of the ten
\ wheels), rings, cores (the labels of the ten cores, default the same as the wheels), flipped (slots whose core is side 2 up),
\ core-turns and positions (ten marks, a Cyrillic letter or a number 1 to 30 each) and the card (a permutation of the 30
\ contacts as marks or numbers; empty is the identity, the metal test triangle).
\
\ SIZE. In FL, no primitive: about 800 VM steps a letter, so a message of up to about 12 000 letters fits in the 10 million
\ step budget (a real message is a few hundred letters).
IN: fialka

#[ ] VARIABLE _ord
#[ ] VARIABLE _cor
#[ ] VARIABLE _flp
#[ ] VARIABLE _trn
#[ ] VARIABLE _rng
#[ ] VARIABLE _P
#[ ] VARIABLE _B
#[ ] VARIABLE _I
#[ ] VARIABLE _F
#[ ] VARIABLE _G
#[ ] VARIABLE _R
#[ ] VARIABLE _RW
#[ ] VARIABLE _E
#[ ] VARIABLE _EI
#[ ] VARIABLE _X
#[ ] VARIABLE _XI
#[ ] VARIABLE _T
"" VARIABLE _K
"" VARIABLE _S

\ ---- data transcribed from Crypto Museum's published reconstruction (see the header comment) ----

MEMO: wheel-wirings ( -- record )
  "The wiring of each wheel as a record from wheel set and label (68А to 68К, 3KА to 3KК, 5KА to 5KК, 6KА to 6KК) to the 30 marks (in the order А Б В Г Д Е Ж З И К Л М Н О П Р С Т У Ф Х Ц Ч Ш Щ Ы Ь Ю Я Й) that its 30 input contacts lead to. Crypto Museum's published reconstruction (fialka_xml.zip, Wheels/68.xml, 3K.xml, 5K.xml, 6K.xml)." doc
  {
    { "68А" "ГИЖЬУЦШЙВДБТЛАФЧЫОЯЮКПЕХЩРЗНСМ" }
    { "68Б" "ПЧЯДЗТЙКЮОЫЛХГФНЩМШВБСИЦАУЖРЕЬ" }
    { "68В" "ДЩОГЯАЬНЦРЖЛФПЙБУЫСЧВКШЗМТЕИЮХ" }
    { "68Г" "ФЧТХНПМАУЫСЙЖЩОКЯЗИГЦДЬРБЕЛЮШВ" }
    { "68Д" "ДФЗКГОЧЬЙШИНЕЫМАЛЩБЖСВРТЮХЯПУЦ" }
    { "68Е" "ЬТБДРКУЯЮМИГЫХЩАЛЕЖФСПНЙЦШОЧЗВ" }
    { "68Ж" "ЫЙЯВРЕОЛКШБДЦУМЩХФЬЗНГИЮАПЖТЧС" }
    { "68З" "ЗЫРМШЖЦКХЬПИГОТЩДНЯЕБФЛСАЧУВЮЙ" }
    { "68И" "ТСДМБЮЫУРЧФВЯШПКЦХЖИЗГЬОАЩЛНЙЕ" }
    { "68К" "КЗШЬБДЖЛГЕМЙЧТЫПЯНВЩЮРАЦОИХФУС" }
    { "3KА" "ЧЦВЖГЗРЕКФПСШИЙМЩЛАЮЬДЯЫБТХОНУ" }
    { "3KБ" "ВШФБЕХЫЖТГСЧПУКЙНЮЯЛИЩАОЦЗЬДМР" }
    { "3KВ" "ФДЖПХЬГАЦСЧНЙЕЫКРОУТЯШВМИЛБЮЗЩ" }
    { "3KГ" "РХЮЛЬВПМШЙИСГФЩЗАЯУТОКДЧЫЖЕЦБН" }
    { "3KД" "ТПАЦУРЯЗСГВОЕЙЧДЫНЩКМХЬФЖЛШИБЮ" }
    { "3KЕ" "ИОНФШЗБЕДУЛЮЙВТПЖЩРАМЧЬЯСКХГЦЫ" }
    { "3KЖ" "ЖИДЫЕГУВЗЮЦМХШЧКНАРЯБЩЬПТЛОСЙФ" }
    { "3KЗ" "ЯЬПНЗБЩМЕЧИТШАОХСКВЛЦЖРГУЫДЙЮФ" }
    { "3KИ" "ДУБЬФЫЖЛРТВНГЧЮХЕШЯЙПСИМЗЦЩКАО" }
    { "3KК" "ФШЗЩУАСДПЬИМЦКТВРЙГОЖЧЛБЯЫЮХЕН" }
    { "5KА" "НЛКПАФШБГИЬСЫВМЗДРУЦЧЮОЩТЕЙЯЖХ" }
    { "5KБ" "ЕУЦАХНЮЫЙКИЖМЧСШЩЗФРГБПДТЯВЬЛО" }
    { "5KВ" "ЩПЮЖУТОКШЕРИГФВЬЦДЗЯАМХЧСЫНБЙЛ" }
    { "5KГ" "ЧВШНГЫТПЛЕЯЦЩЖИХФБОСУЙЗКМАРЮДЬ" }
    { "5KД" "РЦИБЕДАМГСОХТПЮЬЗЛЯВЩКУЫЧНШФЖЙ" }
    { "5KЕ" "КЕЗФЧЬЫГЯТСХШЛОЮАДНМЦВРУЖИЩЙБП" }
    { "5KЖ" "ХЙЫВРЮФИЩАЖСКЕЬЧМБЦШОЛЗГУДНПЯТ" }
    { "5KЗ" "ШСЛФЙЯУКЖХЕТБАДНЬМПЩГЧОЮИВЫРЗЦ" }
    { "5KИ" "СИБГФЬРКХЖПЯЫЩТОЛЙЦМЮЧНЗАЕДВШУ" }
    { "5KК" "БМДЗНЯКУЩШРЖЦЬЫЮЙЕГИЛТСЧАВОФПХ" }
    { "6KА" "НЦЗТФМЮГПЬВДРОЧЫАЩСЛЙКШЖЕХЯБИУ" }
    { "6KБ" "ФЗДПГЮХАШНЯМОЧЩЖИЙЬВЛТСУЦКБЫЕР" }
    { "6KВ" "ЯЛГЦШРТБЧВСЗФДЮМПЫЙЖХУНКЬЩИАОЕ" }
    { "6KГ" "ГМУЯШЧЖЙПАФОТБРЬКЩСЮЕХЛЗЦДИВЫН" }
    { "6KД" "ТБПЖФЮЗНЧМУЬГШКОЛЕЙВСЫЦАЯЩРХДИ" }
    { "6KЕ" "РГОШЧУЙВАЗЬНИДЯКПЫЦЖЩСФЛБЕХЮТМ" }
    { "6KЖ" "ЫЧЖДНЗШЙЯФЦИМКЩРВХУТГАЮЬЕБПСЛО" }
    { "6KЗ" "РЦОЙШПСФГЖЬМЕНЩХАДЫЗЛЧЯЮВТКУБИ" }
    { "6KИ" "МАСЯЕГЖЛПВХЩИЫЙНЦФКШЬОЮЧБДУТРЗ" }
    { "6KК" "ИХЗРЩДФЦГЬОУАПЙБКСЖШМТЯВЧЕНЮЫЛ" }
  } >record ;

MEMO: wheel-pins ( -- record )
  "The advance blocking pins of each wheel as a record from wheel set and label (as wheel-wirings) to the marks beside which the rim has a pin, with the ring setting at А. Crypto Museum's published reconstruction (fialka_xml.zip, Wheels/68.xml, 3K.xml, 5K.xml, 6K.xml)." doc
  {
    { "68А" "БВДЗКЛНОПТУЦЧШЬЮЯ" }
    { "68Б" "АВГДЕЗИМНОПРТУФХЧШЩЫЬЯЙ" }
    { "68В" "ДЗКОСУЦЧШЫЬ" }
    { "68Г" "БГДЕЖИКМНОПРТХЦЧЬЯЙ" }
    { "68Д" "ВГЕЖЛНЦ" }
    { "68Е" "АЖИКЛМПСТУФХШЩЮЯЙ" }
    { "68Ж" "АБВГИНПРЦЧЩЫЮ" }
    { "68З" "ЕКТФЩЫЯ" }
    { "68И" "БЖЗИКМФШЩЮЯ" }
    { "68К" "БВДЕЖМОПСЧЫ" }
    { "3KА" "БДКЛНПСТХЦЩЬЯ" }
    { "3KБ" "ВДЖЛНПРСТУФЦЧЩЮЯЙ" }
    { "3KВ" "АИРТЦЩЯ" }
    { "3KГ" "АВГДЕЖИКМОПРСУФХЦЧШЫЬЮЙ" }
    { "3KД" "ВДЖЗОСЧ" }
    { "3KЕ" "ГИМСТУФЧЩЫЬЮЙ" }
    { "3KЖ" "АВГДЕЖЗКЛМНОПТФХЦЧЩЫЬЮЙ" }
    { "3KЗ" "ГЛМНЦЩЙ" }
    { "3KИ" "АБВГЕЗЛМОРХЦЧШЩЫЯ" }
    { "3KК" "ДЗЛНОПФХШЩЬЮЯ" }
    { "5KА" "АБВГЕКЛОПУЫ" }
    { "5KБ" "ГЕЗЛОРЧ" }
    { "5KВ" "АДЛРЧЮЯ" }
    { "5KГ" "БГЛРТХЮ" }
    { "5KД" "БГЕЗМНОТХЧЮ" }
    { "5KЕ" "ГДЕЖКОСЦЩЮЯ" }
    { "5KЖ" "АЕЖКЛМОТХЦЩЯЙ" }
    { "5KЗ" "АБГЕЗИКЛНОРСУЦЧШЩЮЯ" }
    { "5KИ" "БВЕЖКЛМНПТЦЧШЩЮЯЙ" }
    { "5KК" "ВГЖКЛМНОПСТУХЦЧЫЬЯЙ" }
    { "6KА" "АБВДЖЛНОРСУФЦЧШЩЬЯЙ" }
    { "6KБ" "ЕЗНРТФЦШЩЬЯ" }
    { "6KВ" "ГЗМТХЬЯ" }
    { "6KГ" "АВЕЖЗКЛМНОТУФХЧЩЫЬЯ" }
    { "6KД" "КНТЦШЯЙ" }
    { "6KЕ" "ВЕЖЗМНОТУФХЦШЩЫЮЙ" }
    { "6KЖ" "АБВЖЗИПРСУХЦЧШЩЫЯ" }
    { "6KЗ" "БВЖЗФШЫЬЮЯЙ" }
    { "6KИ" "БДЕЛТЦЩ" }
    { "6KК" "АБВДЕЗИКМНОПРТУФЦЧШЫЬЯЙ" }
  } >record ;

MEMO: entry-disc ( -- str )
  "The entry disc: the 30 marks that the card reader's 30 outputs lead to, in contact order. Crypto Museum, fialka_xml.zip, Machines/M-125-3MR2.xml." doc
  "ЮОФШБРАКХЛСНУЙДЕЗПЧЩЬТВЯЫМЦЖИГ" ;

MEMO: reflector-coding ( -- str )
  "The reflector for coding: the 30 marks that contacts 1 to 30 lead to. Contact 13 is isolated (it leads to itself in the file, and the plain-text code is printed instead); 16, 18 and 24 form a cycle through the Magic Circuit. Crypto Museum, fialka_xml.zip, Machines/M-125-3MR2.xml." doc
  "ЧЕФЮОБМСЦЛКЖНДЯТЗШЬВЩИАРХЙУГПЫ" ;

MEMO: reflector-decoding ( -- str )
  "The reflector for decoding, as reflector-coding but with the cycle through contacts 16, 18 and 24 the other way round. Crypto Museum, fialka_xml.zip, Machines/M-125-3MR2.xml." doc
  "ЧЕФЮОБМСЦЛКЖНДЯШЗРЬВЩИАТХЙУГПЫ" ;

MEMO: latin-keys ( -- str )
  "The Latin (Czech) key tops on contacts 1 to 30, from Crypto Museum, fialka_xml.zip, Machines/M-125-3MR2.xml, keyboard mapping for country CZ: 26 letters and the digits 5, 7, 8 and 2 on four keys." doc
  "FADULT5PBRKVZJGHCNE7QWXIOSM8Y2" ;

: _cyrillic ( -- str )
  "АБВГДЕЖЗИКЛМНОПРСТУФХЦЧШЩЫЬЮЯЙ" ;

\ The keys in contact order.
: _keys ( cyrillic:bool -- str )
  cyrillic [ _cyrillic ] [ latin-keys ] if ;

\ ---- checking the settings ----

\ The contact numbers 0 to 29 of the marks of s.
: _indices ( s:str -- bytes )
  s str>codes [ cp>str _cyrillic swap index-of ] map list>bytes ;

\ The number 0 to 29 of a window mark that is a Cyrillic letter, or -1.
: _letter-mark ( t:str -- int )
  t len 1 = [ _cyrillic t upper index-of ] [ -1 ] if ;

\ One setting token: a Cyrillic letter of the 30 marks or a number 1 to 30, as 0 to 29.
: _mark ( t:str what:str -- int )
  t util:digits? [ t str>int 1 - ] [ t _letter-mark ] if :> v
  v 0 < v 29 > or
  [ what ": write each setting as a Cyrillic letter of the marks (В) or a number 1 to 30" cat fail-range ] when
  v ;

\ n settings: one word of n letters (АБВ...), or n tokens apart (letters or numbers).
: _marks ( s:str n:int what:str -- list )
  s util:number-tokens :> tokens
  tokens len 0 = [ what ": the setting is empty" cat fail-range ] when
  tokens len 1 = tokens 0 nth util:digits? not and
  [ tokens 0 nth str>codes [ cp>str ] map ] [ tokens ] if :> parts
  parts [ what _mark ] map :> v
  v len n <>
  [ what ": " cat n int>str cat " settings are needed" cat fail-range ] when
  v ;

\ Ten distinct labels А to К (or numbers 1 to 10) as numbers 0 to 9.
: _ten ( s:str what:str -- bytes )
  s 10 what _marks list>bytes :> o
  o [ 9 > ] any? o 10 machutil:perm? not or
  [ what ": name the ten " cat what cat " А to К (or 1 to 10), each once" cat fail-range ] when
  o ;

\ The flipped slots as numbers 0 to 9 (empty: none).
: _flipped ( s:str -- bytes )
  s util:number-tokens
  [ dup util:digits? [ str>int ] [ drop 0 ] if
    dup 1 < over 10 > or [ "flipped: slot numbers are 1 to 10, like 2 4" fail-range ] when
    1 - ]
  map list>bytes ;

\ The card as a permutation of 0 to 29; empty is the identity.
: _card ( s:str -- bytes )
  s strip-space len 0 =
  [ 0 30 range list>bytes ]
  [ s 30 "card" _marks list>bytes
    dup 30 machutil:perm? not
    [ "card: it must use each of the 30 contacts once, a permutation" fail-range ] when ] if ;

\ ---- the tables ----

\ The text of a record of this wheel set for the label number i.
: _data ( rec:record i:int -- str )
  rec _S _cyrillic i i 1 + slice cat get ;

\ The mirror image of the inverse of a wiring: a core put in side 2 up.
: _mirror ( w:bytes -- bytes )
  w util:perm-invert :> v
  0 30 range [ 30 swap - 30 mod v swap nth 30 swap - 30 mod ] map list>bytes ;

\ The wiring of the core in slot k, as fitted.
: _slot-wire ( k:int -- bytes )
  wheel-wirings _cor k nth _data _indices :> w
  _flp k machutil:count-of 0 > [ w _mirror ] [ w ] if ;

\ Entry i of a table: window mark p = i div 300, slot k, contact x; the wheel acts with shift p + ring - core setting.
: _entry ( i:int ws:list -- int )
  i 300 div :> p
  i 300 mod 30 div :> k
  i 30 mod :> x
  p _rng k nth + _trn k nth - 30 + 30 mod :> s
  ws k nth x s + 30 mod nth s - 30 + 30 mod ;

: _table ( ws:list -- bytes )
  0 9000 range [ ws _entry ] map list>bytes ;

\ The pin flags: entry k*30 + p is 1 when the wheel in slot k senses a pin when the window shows mark p: at the mark
\ 17 (even wheels, the odd slots k) or 20 (odd wheels) further on, plus the ring setting.
: _pin-flag ( i:int -- int )
  i 30 div :> k
  i 30 mod :> p
  k 2 mod 1 = [ 17 ] [ 20 ] if :> sense
  wheel-pins _ord k nth _data _indices p _rng k nth + sense + 30 mod machutil:count-of 0 > [ 1 ] [ 0 ] if ;

\ The reflector in the letter frame: entry y is 255 for the isolated contact 13 (index 12), else the reflector
\ of y - 3, turned by 3 again.
: _refl ( y:int -- int )
  y 27 + 30 mod :> r
  r 12 = [ 255 ] [ _RW r nth 3 + 30 mod ] if ;

\ The entry (card, entry disc and the turn by 3) and the way back.
: _enter ( x:int -- int )
  _X x nth 3 + 30 mod ;

: _leave ( y:int -- int )
  _XI y 27 + 30 mod nth ;

\ The contact 0 to 29 of a code point, or 255 when it is not a key.
: _contact ( c:int -- int )
  c cp>str upper :> ch
  ch len 1 = [ _K ch index-of ] [ -1 ] if :> v
  v 0 < [ 255 ] [ v ] if ;

: _setup ( order:bytes cores:bytes flips:bytes turns:bytes rings:bytes pos:bytes card:bytes set:str decoding:bool cyrillic:bool -- )
  set _S!
  order _ord!
  cores _cor!
  flips _flp!
  turns _trn!
  rings _rng!
  pos _P!
  0 10 range [ _slot-wire ] map :> ws
  ws _table _F!
  ws [ util:perm-invert ] map _table _G!
  decoding [ reflector-decoding ] [ reflector-coding ] if _indices _RW!
  entry-disc _indices :> ed
  0 30 range [ card swap nth ed swap nth ] map list>bytes _X!
  _X util:perm-invert _XI!
  0 30 range [ _enter ] map list>bytes _E!
  0 30 range [ _leave ] map list>bytes _EI!
  0 30 range [ _refl ] map list>bytes _R!
  0 300 range [ _pin-flag ] map list>bytes _B!
  { 1 29 1 29 1 29 1 29 1 29 } list>bytes _I!
  cyrillic _keys _K!
  0 1104 range [ _contact ] map list>bytes _T! ;

\ ---- encrypting ----

: _code ( c:int -- int )
  c 1104 < [ _T c nth ] [ 255 ] if ;

\ Is slot k blocked: a pin sensed on its wheel.
: _blk ( k:int -- bool )
  _B k 30 * _P k nth + nth 1 = ;

\ Does the next wheel in the chain step: only if the previous one did and has no pin.
: _go ( prev:bool k:int -- bool )
  prev k _blk not and ;

\ The window mark of slot k after the step (the odd wheels forward, the even ones back).
: _adv ( p:int k:int go:bool -- int )
  go [ p _I k nth + 30 mod ] [ p ] if ;

\ Step the wheels after a letter: wheel 2 and wheel 9 always step, the others as _go says (manual 3.3.8).
: _step ( -- )
  true 1 _go :> e3
  e3 3 _go :> e5
  e5 5 _go :> e7
  e7 7 _go :> e9
  true 8 _go :> o6
  o6 6 _go :> o4
  o4 4 _go :> o2
  o2 2 _go :> o0
  { } _P 0 nth 0 o0 _adv append
  _P 1 nth 1 true _adv append
  _P 2 nth 2 o2 _adv append
  _P 3 nth 3 e3 _adv append
  _P 4 nth 4 o4 _adv append
  _P 5 nth 5 e5 _adv append
  _P 6 nth 6 o6 _adv append
  _P 7 nth 7 e7 _adv append
  _P 8 nth 8 true _adv append
  _P 9 nth 9 e9 _adv append
  list>bytes _P! ;

\ x through slot k of table t at the current window mark.
: _through ( x:int k:int t:bytes -- int )
  t _P k nth 300 * k 30 * + x + nth ;

MEMO: _up ( -- list )
  0 10 range ;

MEMO: _down ( -- list )
  0 10 range rev ;

\ One contact 0 to 29 through the machine, then the wheels step. A signal on the isolated reflector contact
\ prints the key itself.
: _press ( x:int -- int )
  _down _E x nth [ _F _through ] reduce :> y
  _R y nth :> z
  z 255 =
  [ x ]
  [ _up z [ _G _through ] reduce _EI swap nth ] if :> out
  _step
  out ;

: _out ( c:int -- str )
  c _code :> v
  v 255 = [ c cp>str ] [ v _press _K swap nth ] if ;

: crypt ( text:str mode:choice{encrypt|decrypt}=encrypt set:choice{68|3K|5K|6K}=68 keyboard:choice{latin|cyrillic}=latin wheels:str[10..40]="АБВГДЕЖЗИК" rings:str[10..60]="АААААААААА" cores:str[10..40]="АБВГДЕЖЗИК" flipped:str[0..40]="" core-turns:str[10..60]="АААААААААА" positions:str[10..60]="АААААААААА" card:str[0..120]="" others:choice<machutil:other-chars>=keep -- str )
  "Fialka M-125 cipher machine (Crypto Museum's reconstruction of the wheel sets 68, 3K, 5K and 6K): ten 30-contact wheels with advance blocking pins that make them step irregularly, an entry disc, a reflector with an isolated contact (a letter can encipher to itself), a key card and a Cyrillic or Latin keyboard. The machine is not reciprocal: encrypt and decrypt use different reflector wirings (the Magic Circuit), so decrypt with the same key to get the text back. Settings go slot by slot (slot 1 by the reflector), each as ten Cyrillic window marks or numbers 1 to 30. Letters are enciphered and written in upper case; other characters are kept or dropped with others=remove. A message of up to about 12 000 letters fits the step budget. A bad setting is E_RANGE." doc
  "Cipher machines" category
  wheels "wheels" _ten cores "cores" _ten flipped _flipped core-turns 10 "core-turns" _marks list>bytes
  rings 10 "rings" _marks list>bytes positions 10 "positions" _marks list>bytes card _card
  set mode "decrypt" = keyboard "cyrillic" = _setup
  others "remove" =
  [ text str>codes [ _code 255 <> ] filter [ _out ] map "" join ]
  [ text str>codes [ _out ] map "" join ] if ;

META: crypt
  use-when "You have Fialka M-125 traffic and its key (wheels, rings, cores, positions, card) and want the text, or want to encipher one. A historical machine, for study." ;
  param mode "encrypt: the coding reflector. decrypt: the decoding reflector (the machine is not reciprocal). Decrypt a message with the same key it was enciphered with." ;
  param set "The wheel set: 68 (Soviet Union), 3K (Poland), 5K (Hungary) or 6K (Czechoslovakia), Crypto Museum's reconstructions. 68 is the default." ;
  param keyboard "cyrillic: the 30 Cyrillic letters are the keys. latin: the Czech key tops of the museum's M-125-3MR2 file: 26 letters and the digits 5, 7, 8 and 2." ;
  param wheels "The ten wheels in the order they sit on the spindle, by label А Б В Г Д Е Ж З И К (or numbers 1 to 10), each once. Slot 1 is next to the reflector, slot 10 next to the entry disc." ;
  param rings "Ring settings of the ten slots (they move the blocking pins): ten Cyrillic marks (АБВГДЕЖЗИК) or numbers 1 to 30, in slot order." ;
  param cores "Which core sits in each wheel, by label А to К (or 1 to 10), each once. The default puts core А in wheel А and so on." ;
  param flipped "Slots whose core is put in with side 2 up, by slot number 1 to 10, like 2 5. Empty for none. The mirrored wiring is this vocabulary's reading, not a published value." ;
  param core-turns "Core settings of the ten slots: how far each core is turned in its wheel, ten marks or numbers 1 to 30. А (1) is the base position." ;
  param positions "Start positions of the ten slots as the window shows them: ten Cyrillic marks or numbers 1 to 30, in slot order." ;
  param card "The key card: a permutation of the 30 contacts as 30 Cyrillic marks or numbers 1 to 30. Empty: the identity (the metal test triangle)." ;
  param others "keep: characters that are not keys pass through unchanged. remove: they are dropped." ;
  see-also enigma:encrypt ;
  link "https://www.cryptomuseum.com/crypto/fialka/index.htm" "Fialka M-125 at Crypto Museum" ;
  link "https://www.cryptomuseum.com/crypto/fialka/man.htm" "The Fialka Reference Manual" ;
  link "https://en.wikipedia.org/wiki/Fialka" "Fialka on Wikipedia" ;
;
