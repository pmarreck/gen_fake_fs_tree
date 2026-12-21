module Recipe exposing (Draft, Row, Settings, arguments, command, decoder, draft, encode, maxFiles, rows)

import Dict exposing (Dict)
import Json.Decode as D exposing (Decoder)
import Json.Encode as E


type alias Settings =
    { seed : Int, count : Int, depth : Int, budget : Int }


type alias Draft =
    { seed : String, count : String, depth : String, budget : String }


type alias Row =
    { path : String, size : Int }


draft : Settings -> Draft
draft settings =
    Draft (String.fromInt settings.seed) (String.fromInt settings.count) (String.fromInt settings.depth) (String.fromInt settings.budget)


maxFiles : Int
maxFiles =
    100


decoder : Decoder Settings
decoder =
    D.map4 Settings
        (D.index 0 (bounded 0 4294967295))
        (D.index 1 (bounded 1 maxFiles))
        (D.index 2 (bounded 1 5))
        (D.index 3 (bounded 1 1024))


bounded : Int -> Int -> Decoder Int
bounded low high =
    D.int
        |> D.andThen
            (\n ->
                if n < low || n > high then
                    D.fail "Outside the planner limits"

                else
                    D.succeed n
            )


rows : Decoder (List Row)
rows =
    D.list (D.map2 Row (D.field "path" D.string) (D.field "size" (bounded 0 1048576)))
        |> D.andThen
            (\entries ->
                if List.isEmpty entries || List.length entries > 1024 || List.any (\row -> List.any (\part -> List.member part [ ".", ".." ]) (String.split "/" row.path) || String.startsWith "/" row.path || String.contains "\n" row.path || String.isEmpty row.path) entries then
                    D.fail "Invalid planner output"

                else
                    D.succeed entries
            )


encode : Settings -> E.Value
encode settings =
    E.list E.int [ settings.seed, settings.count, settings.depth, settings.budget ]


command : Settings -> String
command settings =
    let
        fields : Draft
        fields =
            draft settings
    in
    "nix run . -- --seed " ++ fields.seed ++ " --path ./fixture \\\n  --max-files " ++ fields.count ++ " --max-depth " ++ fields.depth ++ " --max-size " ++ fields.budget ++ "K"


arguments : Draft -> String -> Result String Draft
arguments defaults raw =
    case String.words (String.replace "\\\n" " " raw) of
        "nix" :: "run" :: "." :: "--" :: args ->
            flags defaults Dict.empty args

        "gen-fake-tree" :: args ->
            flags defaults Dict.empty args

        [ seed, count, depth, kib ] ->
            if List.all (String.all Char.isDigit) [ seed, count, depth, kib ] then
                Ok (Draft seed count depth kib)

            else
                Err "Enter four decimal numbers or type help."

        _ ->
            Err "Use gen-fake-tree with flags or enter four numbers. Type help for syntax."


flags : Draft -> Dict String String -> List String -> Result String Draft
flags defaults seen tokens =
    case tokens of
        [] ->
            if Dict.isEmpty seen then
                Err "Supply at least one flag or type help."

            else
                Ok defaults

        key :: value :: rest ->
            if Dict.member key seen then
                Err ("Duplicate flag " ++ key)

            else
                let
                    next : Draft -> Result String Draft
                    next fields =
                        flags fields (Dict.insert key value seen) rest
                in
                case key of
                    "--seed" ->
                        next { defaults | seed = value }

                    "--max-files" ->
                        next { defaults | count = value }

                    "--max-depth" ->
                        next { defaults | depth = value }

                    "--max-size" ->
                        if String.endsWith "K" (String.toUpper value) then
                            next { defaults | budget = String.dropRight 1 value }

                        else
                            Err "Use whole KiB for --max-size, for example 64K."

                    "--path" ->
                        if List.member value [ "fixture", "./fixture" ] then
                            next defaults

                        else
                            Err "The browser writes to ./fixture only."

                    _ ->
                        Err ("Unsupported flag " ++ key)

        [ key ] ->
            Err ("Missing value for " ++ key)
