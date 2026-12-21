module Prompt exposing (empty, paste, position, prefix)

import LineEditor exposing (Editor)


prefix : String
prefix =
    "tree > "


empty : Editor
empty =
    LineEditor.init { limit = 192, historyLimit = 30 }


position : Int -> Editor -> { row : Int, column : Int }
position columns =
    LineEditor.position { columns = columns, prefix = String.length prefix }


{-| Accept the checkout example's shell continuations without running pasted lines.
-}
paste : String -> Editor -> Editor
paste text =
    LineEditor.paste
        (String.left 512 text
            |> String.replace "\u{000D}\n" "\n"
            |> String.replace "\\\n" " "
        )
