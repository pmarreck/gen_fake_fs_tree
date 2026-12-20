module Prompt exposing (Buffer, edit, empty, paste, position)

{-| Editing is restricted to printable ASCII, so each character occupies one cell.
History contains only commands submitted in this tab.
-}


type alias Buffer =
    { line : String
    , cursor : Int
    , escape : String
    , history : List String
    , back : Int
    , draft : String
    , draftCursor : Int
    }


empty : Buffer
empty =
    { line = "", cursor = 0, escape = "", history = [], back = 0, draft = "", draftCursor = 0 }


position : Int -> Buffer -> { row : Int, column : Int }
position columns buffer =
    let
        offset : Int
        offset =
            -- The renderer reserves seven cells for "tree > ".
            7 + buffer.cursor
    in
    { row = offset // columns, column = modBy columns offset }


paste : String -> Buffer -> Buffer
paste text buffer =
    let
        command : String
        command =
            String.left 512 text
                |> String.replace "\\\n" " "
                |> String.filter (\c -> c >= ' ' && c <= '~')
                |> String.left (192 - String.length buffer.line)
    in
    replace buffer.cursor buffer.cursor command { buffer | escape = "" }


edit : String -> Buffer -> ( Buffer, Maybe String )
edit chunk buffer =
    String.foldl step ( buffer, Nothing ) (String.left 512 chunk)


step : Char -> ( Buffer, Maybe String ) -> ( Buffer, Maybe String )
step c ( buffer, submitted ) =
    if submitted /= Nothing then
        ( buffer, submitted )

    else if c == '\u{001B}' then
        ( { buffer | escape = String.fromChar c }, Nothing )

    else if buffer.escape /= "" then
        ( sequence c buffer, Nothing )

    else if c == '\u{000D}' || c == '\n' then
        ( { empty | history = List.take 30 (buffer.line :: buffer.history) }, Just buffer.line )

    else if c == '\u{007F}' || c == '\u{0008}' then
        ( replace (max 0 (buffer.cursor - 1)) buffer.cursor "" buffer, Nothing )

    else if c >= ' ' && c <= '~' && String.length buffer.line < 192 then
        ( replace buffer.cursor buffer.cursor (String.fromChar c) buffer, Nothing )

    else
        ( buffer, Nothing )


replace : Int -> Int -> String -> Buffer -> Buffer
replace left right inserted buffer =
    { buffer
        | line = String.left left buffer.line ++ inserted ++ String.dropLeft right buffer.line
        , cursor = left + String.length inserted
        , back = 0
    }


sequence : Char -> Buffer -> Buffer
sequence c buffer =
    let
        code : String
        code =
            buffer.escape ++ String.fromChar c
    in
    if List.member code [ "\u{001B}[", "\u{001B}O" ] || ((Char.isDigit c || c == ';') && String.length code < 12) then
        { buffer | escape = code }

    else
        let
            clean : Buffer
            clean =
                { buffer | escape = "" }
        in
        case String.dropLeft 2 code of
            "D" ->
                { clean | cursor = max 0 (buffer.cursor - 1) }

            "C" ->
                { clean | cursor = min (String.length buffer.line) (buffer.cursor + 1) }

            "H" ->
                { clean | cursor = 0 }

            "1~" ->
                { clean | cursor = 0 }

            "F" ->
                { clean | cursor = String.length buffer.line }

            "4~" ->
                { clean | cursor = String.length buffer.line }

            "3~" ->
                replace buffer.cursor (buffer.cursor + 1) "" clean

            "A" ->
                recall (buffer.back + 1) clean

            "B" ->
                recall (buffer.back - 1) clean

            _ ->
                clean


recall : Int -> Buffer -> Buffer
recall index buffer =
    if index < 0 || index > List.length buffer.history then
        buffer

    else
        let
            draft : String
            draft =
                if buffer.back == 0 then
                    buffer.line

                else
                    buffer.draft

            line : String
            line =
                if index == 0 then
                    draft

                else
                    List.drop (index - 1) buffer.history |> List.head |> Maybe.withDefault draft

            draftCursor : Int
            draftCursor =
                if buffer.back == 0 then
                    buffer.cursor

                else
                    buffer.draftCursor
        in
        { buffer
            | line = line
            , cursor =
                if index == 0 then
                    draftCursor

                else
                    String.length line
            , back = index
            , draft = draft
            , draftCursor = draftCursor
        }
