module Preview exposing (Archive(..), Plan, view)

import Dict exposing (Dict)
import Html exposing (Html, a, button, div, h2, li, output, section, small, span, text, ul)
import Html.Attributes exposing (attribute, class, download, href, id, type_)
import Html.Events exposing (onClick)
import Recipe exposing (Row, Settings)
import Url


type Archive
    = Unavailable
    | Idle
    | Compressing Int
    | Canceled
    | Ready String Int
    | Broken


type alias Plan =
    { settings : Settings, rows : List Row }


number : Int -> String
number n =
    if n < 1000 then
        String.fromInt n

    else
        number (n // 1000) ++ "," ++ String.padLeft 3 '0' (String.fromInt (modBy 1000 n))


view : String -> Bool -> Archive -> msg -> Plan -> Html msg
view state enabled archive save plan =
    let
        files : Int
        files =
            List.length (List.filter (\row -> row.size > 0) plan.rows)

        name : String
        name =
            "fixture-" ++ String.fromInt plan.settings.seed ++ ".7z"
    in
    section [ class "preview" ]
        [ div [ class "row" ] [ h2 [] [ text "Virtual tree" ], span [ id "state" ] [ text state ] ]
        , div [ class "root" ]
            [ span [ class "folder" ] [ text "fixture/" ]
            , output [ attribute "aria-live" "polite" ]
                [ text (String.fromInt files ++ " files · " ++ String.fromInt (List.length plan.rows - files) ++ " dirs") ]
            ]
        , div [ id "tree" ] [ branch (List.foldr group Dict.empty plan.rows) "" ]
        , div [ class "row export" ]
            [ span [ id "total" ] [ text (number (List.sum (List.map .size plan.rows)) ++ " B planned") ]
            , if enabled then
                let
                    paths : String
                    paths =
                        String.concat (List.map (\row -> row.path ++ "\n") plan.rows)
                in
                div [ class "actions" ]
                    [ a [ id "download", download "fixture.paths", href ("data:text/plain;charset=utf-8," ++ Url.percentEncode paths) ] [ text "Save paths ↓" ]
                    , case archive of
                        Unavailable ->
                            text ""

                        Compressing _ ->
                            action save "Cancel"

                        Ready url _ ->
                            a [ id "archive", href url, download name ] [ text "Save .7z ↓" ]

                        _ ->
                            action save "Save .7z ↓"
                    ]

              else
                text ""
            ]
        , div [ id "progress", attribute "role" "status" ] (progress name archive)
        ]


action : msg -> String -> Html msg
action save label =
    button [ type_ "button", id "archive", onClick save ] [ text label ]


progress : String -> Archive -> List (Html msg)
progress name archive =
    case archive of
        Unavailable ->
            [ text "Saving an archive requires Web Workers." ]

        Idle ->
            []

        Compressing _ ->
            [ text "Generating files and compressing with z7z…" ]

        Canceled ->
            [ text "Compression canceled." ]

        Ready url bytes ->
            [ a [ href url, download name ] [ text name ], text (" · " ++ number bytes ++ " B compressed") ]

        Broken ->
            [ text "Could not build the archive. Save paths or try a smaller tree." ]


type alias Entry =
    { row : Row, label : String }


group : Row -> Dict String (List Entry) -> Dict String (List Entry)
group row =
    let
        name : String
        name =
            if row.size == 0 then
                String.dropRight 1 row.path

            else
                row.path

        label : String
        label =
            String.split "/" name |> List.reverse |> List.head |> Maybe.withDefault name
    in
    Dict.update (String.dropRight (String.length label) name)
        (\items -> Just (Entry row label :: Maybe.withDefault [] items))


branch : Dict String (List Entry) -> String -> Html msg
branch children parent =
    ul []
        (Dict.get parent children
            |> Maybe.withDefault []
            |> List.map
                (\{ row, label } ->
                    if row.size == 0 then
                        li [] [ span [ class "folder" ] [ text (label ++ "/") ], branch children row.path ]

                    else
                        li [] [ span [ class "file" ] [ text (label ++ " "), small [] [ text (number row.size ++ " B") ] ] ]
                )
        )
