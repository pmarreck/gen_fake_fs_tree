module PromptTest exposing (suite)

import Expect
import Prompt
import Test exposing (Test, describe, test)


suite : Test
suite =
    describe "Tree command line"
        [ test "split arrows edit the middle before Enter submits the whole line" <|
            \_ ->
                Prompt.edit "82 2\u{001B}[" Prompt.empty
                    |> Tuple.first
                    |> Prompt.edit "D8\u{000D}"
                    |> Tuple.second
                    |> Expect.equal (Just "82 82")
        , test "Home, End and deletion on either side clamp at the prefix and end" <|
            \_ ->
                Prompt.edit "3274\u{001B}[H\u{007F}\u{001B}[D\u{001B}[3~\u{001B}[F\u{001B}[C\u{007F}\u{001B}[3~ 4 2 64" Prompt.empty
                    |> Tuple.first
                    |> (\b -> Expect.equal ( "27 4 2 64", 9 ) ( b.line, b.cursor ))
        , test "paste inserts at the real cursor without submitting and reflows after resize" <|
            \_ ->
                let
                    buffer : Prompt.Buffer
                    buffer =
                        Prompt.edit "1 4 2 64\u{001B}[H" Prompt.empty
                            |> Tuple.first
                            |> Prompt.paste "27"
                in
                Expect.equal ( "271 4 2 64", { row = 1, column = 1 }, { row = 0, column = 9 } )
                    ( buffer.line, Prompt.position 8 buffer, Prompt.position 30 buffer )
        , test "history restores the unsent draft and reset clears the line" <|
            \_ ->
                let
                    history : Prompt.Buffer
                    history =
                        Prompt.edit "27 4 2 64\n" Prompt.empty |> Tuple.first

                    previous : Prompt.Buffer
                    previous =
                        Prompt.edit "draft\u{001B}[A" history |> Tuple.first
                in
                Expect.equal ( "27 4 2 64", "draft", "" )
                    ( previous.line, Prompt.edit "\u{001B}[B" previous |> Tuple.first |> .line, Prompt.empty |> .line )
        ]
