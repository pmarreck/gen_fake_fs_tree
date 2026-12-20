module Bridge exposing (Reply(..), decode, message, request)

import Json.Decode as D exposing (Decoder)
import Json.Encode as E
import Recipe exposing (Draft, Row, Settings)


type Reply
    = Started Bool
    | Offline
    | Planned Int Settings (List Row)
    | Failed Int String
    | Keys String
    | Paste String
    | Columns Int
    | NoTerminal
    | Archived Int String Int
    | Copied Int Bool


message : String -> Int -> List ( String, E.Value ) -> E.Value
message tag serial payload =
    E.object (( "tag", E.string tag ) :: ( "id", E.int serial ) :: payload)


request : Int -> Draft -> E.Value
request serial fields =
    message "plan"
        serial
        [ ( "seed", E.string fields.seed )
        , ( "count", E.string fields.count )
        , ( "depth", E.string fields.depth )
        , ( "budget", E.string fields.budget )
        ]


decode : D.Value -> Result D.Error Reply
decode =
    D.decodeValue (D.field "tag" D.string |> D.andThen reply)


reply : String -> Decoder Reply
reply tag =
    case tag of
        "started" ->
            D.map Started (D.field "worker" D.bool)

        "offline" ->
            D.succeed Offline

        "planned" ->
            D.map3 Planned serialNumber (D.field "settings" Recipe.decoder) (D.field "rows" Recipe.rows)

        "failed" ->
            D.map2 Failed serialNumber (D.field "error" D.string)

        "keys" ->
            D.map Keys (D.field "chunk" D.string)

        "paste" ->
            D.map Paste (D.field "chunk" D.string)

        "columns" ->
            D.field "columns" D.int
                |> D.andThen
                    (\n ->
                        if n >= 20 && n <= 256 then
                            D.succeed (Columns n)

                        else
                            D.fail "Invalid column count"
                    )

        "noTerminal" ->
            D.succeed NoTerminal

        "archived" ->
            D.map3 Archived serialNumber (D.field "url" D.string) (D.field "bytes" D.int)
                |> D.andThen
                    (\result ->
                        case result of
                            Archived _ url bytes ->
                                if String.startsWith "blob:" url && bytes > 0 then
                                    D.succeed result

                                else
                                    D.fail "Invalid archive"

                            _ ->
                                D.fail "Invalid archive"
                    )

        "copied" ->
            D.map2 Copied serialNumber (D.field "ok" D.bool)

        _ ->
            D.fail "Unknown browser message"


serialNumber : Decoder Int
serialNumber =
    D.field "id" D.int
