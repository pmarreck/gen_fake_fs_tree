module PromptTest exposing (suite)

import Expect
import LineEditor exposing (Editor, feed, snapshot)
import Prompt
import Test exposing (Test, describe, test)


suite : Test
suite =
    describe "Tree command line"
        [ test "split arrows edit the middle before Enter submits the whole line" <|
            \_ ->
                feed "82 2\u{001B}[" Prompt.empty
                    |> Tuple.first
                    |> feed "D8\u{000D}"
                    |> Tuple.second
                    |> Expect.equal [ "82 82" ]
        , test "a split CRLF submits once and retains the next draft" <|
            \_ ->
                let
                    ( editor, commands ) =
                        feed "27 4 2 64\u{000D}" Prompt.empty

                    ( next, more ) =
                        feed "\n28" editor
                in
                Expect.equal ( [ "27 4 2 64" ], [], "28" ) ( commands, more, (snapshot next).text )
        , test "Home, End and deletion on either side clamp at the prefix and end" <|
            \_ ->
                feed "3274\u{001B}[H\u{007F}\u{001B}[D\u{001B}[3~\u{001B}[F\u{001B}[C\u{007F}\u{001B}[3~ 4 2 64" Prompt.empty
                    |> Tuple.first
                    |> snapshot
                    |> Expect.equal { text = "27 4 2 64", cursor = 9 }
        , test "paste inserts at the real cursor without submitting and reflows after resize" <|
            \_ ->
                let
                    buffer : Editor
                    buffer =
                        feed "1 4 2 64\u{001B}[H" Prompt.empty
                            |> Tuple.first
                            |> Prompt.paste "27\n"
                in
                Expect.equal ( "271 4 2 64", { row = 1, column = 1 }, { row = 0, column = 9 } )
                    ( (snapshot buffer).text, Prompt.position 8 buffer, Prompt.position 30 buffer )
        , test "pasted shell continuations join before explicit Enter" <|
            \_ ->
                Prompt.paste "gen-fake-tree\\\u{000D}\n--seed 27\\\n--max-depth 2\n" Prompt.empty
                    |> feed "\u{000D}"
                    |> Tuple.second
                    |> Expect.equal [ "gen-fake-tree --seed 27 --max-depth 2" ]
        , test "history restores the unsent draft and insertion point, reset clears history" <|
            \_ ->
                let
                    previous : Editor
                    previous =
                        feed "27 4 2 64\ndraft\u{001B}[D\u{001B}[A" Prompt.empty |> Tuple.first

                    restored : Editor
                    restored =
                        feed "\u{001B}[B" previous |> Tuple.first
                in
                Expect.equal ( "27 4 2 64", { text = "draft", cursor = 4 }, "" )
                    ( (snapshot previous).text, snapshot restored, (snapshot (Tuple.first (feed "\u{001B}[A" Prompt.empty))).text )
        , test "typing and pasting share the same 192-cell limit" <|
            \_ ->
                feed (String.repeat 190 "1") Prompt.empty
                    |> Tuple.first
                    |> Prompt.paste "234"
                    |> feed "5"
                    |> Tuple.first
                    |> snapshot
                    |> Expect.equal { text = String.repeat 190 "1" ++ "23", cursor = 192 }
        ]
