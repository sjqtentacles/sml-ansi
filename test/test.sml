structure Tests =
struct
  open Harness
  structure A = Ansi
  val colored = "\027[1;32mok\027[0m> "
  fun run () =
  let
    val () = section "parse colored prompt"
    val frags = A.parse colored
    val () = check "has text" (List.exists (fn A.Text t => t = "ok" | _ => false) frags)
    val () = check "has green sgr" (List.exists (fn A.Sgr [1,32] => true | _ => false) frags)
    val () = checkString "strip escapes" ("ok> ", A.strip colored)

    val () = section "cursor positioning (CUP)"
    val cf = A.parse "\027[3;14HX"
    val () = check "emits Cursor {3,14}"
                 (List.exists (fn A.Cursor {row=SOME 3, col=SOME 14} => true | _ => false) cf)
    val () = check "text after cursor"
                 (List.exists (fn A.Text "X" => true | _ => false) cf)
    val () = check "ESC[H is home (no row/col)"
                 (List.exists (fn A.Cursor {row=NONE, col=NONE} => true | _ => false)
                              (A.parse "\027[H"))
    val () = checkString "strip drops cursor seq too" ("X", A.strip "\027[3;14HX")

    val () = section "cursor movement / erase / scroll / save / restore"
    val () = check "ESC[2A -> CursorMove A 2"
                 (List.exists (fn A.CursorMove {dir=(#"A"), n=2} => true | _ => false)
                              (A.parse "\027[2A"))
    val () = check "ESC[C default n=1"
                 (List.exists (fn A.CursorMove {dir=(#"C"), n=1} => true | _ => false)
                              (A.parse "\027[C"))
    val () = check "ESC[2J -> Erase J 2"
                 (List.exists (fn A.Erase {what=(#"J"), n=2} => true | _ => false)
                              (A.parse "\027[2J"))
    val () = check "ESC[K -> Erase K 0"
                 (List.exists (fn A.Erase {what=(#"K"), n=0} => true | _ => false)
                              (A.parse "\027[K"))
    val () = check "ESC[3S -> Scroll up 3"
                 (List.exists (fn A.Scroll {up=true, n=3} => true | _ => false)
                              (A.parse "\027[3S"))
    val () = check "ESC[s -> Save"
                 (List.exists (fn A.Save => true | _ => false) (A.parse "\027[s"))
    val () = check "ESC[u -> Restore"
                 (List.exists (fn A.Restore => true | _ => false) (A.parse "\027[u"))
    val () = check "unknown verb -> Unknown"
                 (List.exists (fn A.Unknown _ => true | _ => false) (A.parse "\027[5Z"))

    val () = section "round-trip render (parse s) = s"
    val () = checkString "sgr round-trip" ("\027[1;32mok\027[0mx", A.render (A.parse "\027[1;32mok\027[0mx"))
    val () = checkString "cursor round-trip" ("\027[3;14HX", A.render (A.parse "\027[3;14HX"))
    val () = checkString "move round-trip" ("\027[2A", A.render (A.parse "\027[2A"))
    val () = checkString "erase round-trip" ("\027[2J", A.render (A.parse "\027[2J"))

    val () = section "SGR builders"
    val () = checkString "reset" ("\027[0m", A.reset)
    val () = checkString "fg basic red" ("\027[31m", A.fg (A.Idx 1))
    val () = checkString "fg bright" ("\027[91m", A.fg (A.Idx 9))
    val () = checkString "fg 256" ("\027[38;5;200m", A.fg (A.Idx 200))
    val () = checkString "fg rgb" ("\027[38;2;255;0;0m", A.fg (A.Rgb (255,0,0)))
    val () = checkString "bg rgb" ("\027[48;2;0;128;255m", A.bg (A.Rgb (0,128,255)))
    val () = checkString "fg default" ("\027[39m", A.fg A.Default)
    val () = checkString "sgr list" ("\027[1;4m", A.sgr [1,4])

    (* Oversized SGR parameters must be dropped (never raise Overflow on 32-bit
       int / MLton), keeping parse total and byte-identical across compilers. *)
    val () = section "oversized SGR parameters"
    val () = check "oversized SGR param dropped -> Sgr []"
                 (List.exists (fn A.Sgr [] => true | _ => false)
                              (A.parse "\027[99999999999m"))
    val () = check "SGR param 2^31 dropped -> Sgr []"
                 (List.exists (fn A.Sgr [] => true | _ => false)
                              (A.parse "\027[2147483648m"))
    val () = check "oversized param dropped, valid kept -> Sgr [1,4]"
                 (List.exists (fn A.Sgr [1,4] => true | _ => false)
                              (A.parse "\027[1;99999999999;4m"))

    (* every fragment of the parse, written out *)
    fun num NONE = "_" | num (SOME k) = Int.toString k
    fun show (A.Text t) = "T(" ^ t ^ ")"
      | show (A.Sgr l) = "Sgr(" ^ String.concatWith "," (List.map Int.toString l) ^ ")"
      | show (A.Cursor {row, col}) = "Cursor(" ^ num row ^ "," ^ num col ^ ")"
      | show (A.CursorMove {dir, n}) = "Move(" ^ str dir ^ Int.toString n ^ ")"
      | show (A.Erase {what, n}) = "Erase(" ^ str what ^ Int.toString n ^ ")"
      | show (A.Scroll {n, ...}) = "Scroll(" ^ Int.toString n ^ ")"
      | show A.Save = "Save" | show A.Restore = "Restore"
      | show (A.Unknown raw) = "U(" ^ String.extract (raw, 1, NONE) ^ ")"  (* no ESC *)
    fun shows name (input, expected) =
      checkString name (expected, String.concat (List.map show (A.parse input)))

    val () = section "final byte is any of 0x40-0x7E"
    val () = shows "ends in ~" ("\027[2~text", "U([2~)T(text)")
    val () = shows "bracketed paste" ("\027[200~paste\027[201~", "U([200~)T(paste)U([201~)")
    val () = shows "ends in @" ("\027[5@x", "U([5@)T(x)")
    val () = shows "ends in `" ("\027[5`x", "U([5`)T(x)")
    val () = shows "ends in {" ("\027[5{x", "U([5{)T(x)")
    val () = checkString "strip keeps the text after ESC[2~" ("text", A.strip "\027[2~text")

    val () = section "sequences cut short"
    val () = shows "at end of input" ("abc\027[1;3", "T(abc)U([1;3)")
    val () = shows "nothing after ESC[" ("abc\027[", "T(abc)U([)")
    val () = shows "by another ESC" ("\027[1\027[0mX", "U([1)Sgr(0)T(X)")
    val () = shows "by a newline" ("\027[1\nab", "U([1)T(\nab)")
    val () = shows "by a non-ASCII byte" ("\027[1\195\169m", "U([1)T(\195\169m)")
    val () = checkString "cut-short sequence round-trips"
               ("abc\027[1;3", A.render (A.parse "abc\027[1;3"))

    val () = section "only plain parameters give a typed fragment"
    val () = shows "private marker >" ("\027[>4;2m", "U([>4;2m)")
    val () = shows "private marker ?" ("\027[?25s", "U([?25s)")
    val () = shows "colon colour" ("\027[38:2::255:0:0m", "U([38:2::255:0:0m)")
    val () = shows "colon underline style" ("\027[4:3m", "U([4:3m)")
    val () = shows "minus sign" ("\027[-5m", "U([-5m)")
    val () = shows "plus sign" ("\027[+5A", "U([+5A)")
    val () = shows "intermediate space" ("\027[2 q", "U([2 q)")
    val () = shows "leading space" ("\027[ 5A", "U([ 5A)")
    val () = shows "leading zeros" ("\027[007m", "Sgr(7)")

    val () = section "empty and oversized parameters keep their place"
    val () = shows "empty row" ("\027[;5H", "Cursor(_,5)")
    val () = shows "oversized row" ("\027[99999999999;5H", "Cursor(_,5)")
    val () = shows "empty column" ("\027[5;H", "Cursor(5,_)")
    val () = shows "both empty" ("\027[;f", "Cursor(_,_)")
    val () = shows "largest row" ("\027[2147483647;5H", "Cursor(2147483647,5)")
    val () = shows "empty SGR parameter is 0" ("\027[;1m", "Sgr(0,1)")
    val () = shows "empty SGR parameter inside" ("\027[38;2;;5;6m", "Sgr(38,2,0,5,6)")
    val () = shows "no SGR parameter" ("\027[m", "Sgr()")
    val () = shows "empty count" ("\027[;5A", "Move(A1)")
    val () = shows "empty erase" ("\027[;2J", "Erase(J0)")
    val () = shows "oversized count" ("\027[99999999999A", "Move(A1)")
    val () = checkString "column-only position round-trips"
               ("\027[;5H", A.render (A.parse "\027[;5H"))

    val () = section "strip leaves no ESC"
    val () = checkString "pieces do not join up" ("[2m", A.strip "\027\027[1m[2m")
    val () = checkString "ESC at the end" ("abc", A.strip "abc\027")
    val () = checkString "non-CSI escape" ("]0;t\007x", A.strip "\027]0;t\007x")
    val () = checkString "parse still keeps a lone ESC" ("a\027b", A.render (A.parse "a\027b"))

    val () = section "out-of-range numbers in builders and render"
    val () = checkString "Idx below 0" ("\027[30m", A.fg (A.Idx ~1))
    val () = checkString "Idx above 255" ("\027[38;5;255m", A.fg (A.Idx 300))
    val () = checkString "Rgb clamped" ("\027[48;2;0;255;7m", A.bg (A.Rgb (~5, 256, 7)))
    val () = checkString "sgr negative" ("\027[0;4m", A.sgr [~1, 4])
    val () = checkString "sgr above 255 kept" ("\027[300m", A.sgr [300])
    val () = checkString "render negatives"
               ("\027[0A\027[0m\027[0;0H\027[0J\027[0S",
                A.render [ A.CursorMove {dir = #"A", n = ~1}, A.Sgr [~3]
                         , A.Cursor {row = SOME ~1, col = SOME ~2}
                         , A.Erase {what = #"J", n = ~1}, A.Scroll {up = true, n = ~4} ])
  in Harness.run () end
end
