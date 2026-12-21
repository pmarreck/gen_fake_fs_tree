module RecipeTest exposing (suite)

import Bridge exposing (Reply(..))
import Expect
import Json.Decode as D
import Recipe exposing (Draft, Settings)
import Test exposing (Test, describe, test)


parse : String -> Result String Draft
parse =
    Recipe.arguments (Draft "2159" "4" "2" "64")


suite : Test
suite =
    describe "Tree invocation and port contract"
        [ test "the actual checkout command round trips including its continuation" <|
            \_ ->
                let
                    value : Settings
                    value =
                        Settings 4294967295 19 5 798
                in
                Recipe.command value |> parse |> Expect.equal (Ok (Recipe.draft value))
        , test "the short syntax and flags select the same settings" <|
            \_ ->
                parse "gen-fake-tree --max-size 123K --max-depth 3 --max-files 9 --seed 617"
                    |> Expect.equal (parse "617 9 3 123")
        , test "invalid arguments cannot fall through to the example" <|
            \_ ->
                [ "gen-fake-tree --seed", "gen-fake-tree --seed 3 --seed 4", "gen-fake-tree --path /etc", "gen-fake-tree --shell true", "4 3 2", "gen-fake-tree --max-size 1M" ]
                    |> List.filterMap (parse >> Result.toMaybe)
                    |> Expect.equal []
        , test "the planner responds with a bounded seed and whole files" <|
            \_ ->
                D.decodeString D.value """{"tag":"planned","id":3,"settings":[4294967295,1,1,1],"rows":[{"path":"a","size":12}]}"""
                    |> Result.andThen Bridge.decode
                    |> Expect.equal (Ok (Planned 3 (Settings 4294967295 1 1 1) [ { path = "a", size = 12 } ]))
        , test "malformed browser replies fail visibly instead of substituting defaults" <|
            \_ ->
                [ """{"tag":"planned","id":1,"rows":null}"""
                , """{"tag":"planned","id":1,"rows":[{"path":"../a","size":2}],"settings":[4,2,3,5]}"""
                , """{"tag":"planned","id":1,"rows":[{"path":"a","size":2}],"settings":[4,101,3,5]}"""
                , """{"tag":"archived","id":1,"bytes":0,"url":"blob:bad"}"""
                , """{"tag":"keys","chunk":true}"""
                , """{"tag":"unknown"}"""
                ]
                    |> List.filterMap (D.decodeString D.value >> Result.andThen Bridge.decode >> Result.toMaybe)
                    |> Expect.equal []
        ]
