(* demo.sml - build an SGR-decorated string with Ansi's builders, parse it
   back into fragments, strip it to plain text, and confirm render . parse is
   the identity. Also parses a cursor/erase CSI sequence to show the other
   fragment shapes. Deterministic: no wall-clock, no unseeded randomness. *)

structure A = Ansi

fun optToString NONE = "NONE"
  | optToString (SOME n) = "SOME " ^ Int.toString n

fun fragToString (A.Text t) = "Text \"" ^ t ^ "\""
  | fragToString (A.Sgr nums) = "Sgr [" ^ String.concatWith "," (List.map Int.toString nums) ^ "]"
  | fragToString (A.Cursor {row, col}) =
      "Cursor {row=" ^ optToString row ^ ", col=" ^ optToString col ^ "}"
  | fragToString (A.CursorMove {dir, n}) =
      "CursorMove {dir=#\"" ^ String.str dir ^ "\", n=" ^ Int.toString n ^ "}"
  | fragToString (A.Erase {what, n}) =
      "Erase {what=#\"" ^ String.str what ^ "\", n=" ^ Int.toString n ^ "}"
  | fragToString (A.Scroll {up, n}) =
      "Scroll {up=" ^ Bool.toString up ^ ", n=" ^ Int.toString n ^ "}"
  | fragToString A.Save = "Save"
  | fragToString A.Restore = "Restore"
  | fragToString (A.Unknown raw) = "Unknown \"" ^ raw ^ "\""

val s = A.fg (A.Idx 1) ^ "warning" ^ A.reset ^ " " ^ A.sgr [1] ^ "bold" ^ A.reset
val () = print ("Built string of length " ^ Int.toString (String.size s) ^ " bytes\n")

val frags = A.parse s
val () = print ("parse -> " ^ Int.toString (List.length frags) ^ " fragments:\n")
val () = List.app (fn f => print ("  " ^ fragToString f ^ "\n")) frags

val plain = A.strip s
val () = print ("strip  -> \"" ^ plain ^ "\"\n")

val rendered = A.render frags
val () = print ("render round-trips original string: " ^ Bool.toString (rendered = s) ^ "\n")

val cursorDemo = A.parse "\027[5;10H\027[2A\027[2J"
val () = print ("\ncursor/erase demo -> " ^ Int.toString (List.length cursorDemo) ^ " fragments:\n")
val () = List.app (fn f => print ("  " ^ fragToString f ^ "\n")) cursorDemo
