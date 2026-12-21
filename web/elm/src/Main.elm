port module Main exposing (Model, Msg, Phase, main)

import Bridge exposing (Reply(..))
import Browser
import Html exposing (Html, button, code, div, form, h2, input, label, p, pre, section, text)
import Html.Attributes as A exposing (attribute, class, hidden, id, name, type_, value)
import Html.Events exposing (onClick, onInput, onSubmit)
import Json.Decode as D
import Json.Encode as E
import LineEditor
import Preview exposing (Archive(..), Plan)
import Prompt
import Recipe exposing (Draft, Settings)


port effect : E.Value -> Cmd msg


port event : (D.Value -> msg) -> Sub msg


type alias Model =
    { initial : Settings
    , fields : Draft
    , plan : Plan
    , phase : Phase
    , archive : Archive
    , worker : Bool
    , serial : Int
    , buffer : LineEditor.Editor
    , columns : Int
    , terminal : Bool
    , headline : String
    , notice : String
    , copy : String
    , summary : String
    }


type Phase
    = Loading
    | Static
    | Planning
    | Complete
    | Invalid


type Msg
    = Incoming D.Value
    | Change Draft
    | Run
    | Reset
    | Save
    | Copy


main : Program D.Value (Maybe Model) Msg
main =
    Browser.element
        { init = \flags -> ( D.decodeValue initialModel flags |> Result.toMaybe, Cmd.none )
        , view = Maybe.map view >> Maybe.withDefault (p [ attribute "role" "alert" ] [ text "Invalid planner configuration. See the checkout instructions below." ])
        , update = \msg -> Maybe.map (update msg >> Tuple.mapFirst Just) >> Maybe.withDefault ( Nothing, Cmd.none )
        , subscriptions = \_ -> event Incoming
        }


initialModel : D.Decoder Model
initialModel =
    D.map3
        (\settings rows summary ->
            { initial = settings
            , fields = Recipe.draft settings
            , plan = Plan settings rows
            , phase = Loading
            , worker = False
            , archive = Idle
            , serial = 0
            , buffer = Prompt.empty
            , columns = 28
            , terminal = True
            , headline = "Try 27 4 2 64"
            , notice = "Loading the local planner…"
            , copy = "Copy command"
            , summary = summary
            }
        )
        (D.field "settings" Recipe.decoder)
        (D.field "rows" Recipe.rows)
        (D.field "summary" D.string)


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        Incoming raw ->
            case Bridge.decode raw of
                Ok reply ->
                    receive reply model

                Err _ ->
                    ( { model | archive = Broken, phase = Invalid, notice = "Invalid browser response. Reset to recover.", serial = model.serial + 1 }
                    , effect (Bridge.message "release" model.serial [])
                    )

        Change fields ->
            ( { model | fields = fields }, Cmd.none )

        Run ->
            if String.isEmpty model.fields.seed || not (String.all Char.isDigit model.fields.seed) then
                invalid "Use a decimal seed in the form." model

            else
                run model.fields { model | buffer = Prompt.empty }

        Reset ->
            run (Recipe.draft model.initial) { model | buffer = Prompt.empty }

        Copy ->
            ( model, effect (Bridge.message "copy" model.serial [ ( "text", E.string (Recipe.command model.plan.settings) ) ]) )

        Save ->
            case model.archive of
                Compressing pending ->
                    ( { model | archive = Canceled }, effect (Bridge.message "release" pending []) )

                Unavailable ->
                    ( model, Cmd.none )

                _ ->
                    let
                        serial : Int
                        serial =
                            model.serial + 1
                    in
                    ( { model | serial = serial, archive = Compressing serial }
                    , effect (Bridge.message "archive" serial [ ( "values", Recipe.encode model.plan.settings ) ])
                    )


run : Draft -> Model -> ( Model, Cmd Msg )
run fields model =
    let
        serial : Int
        serial =
            model.serial + 1
    in
    ( { model
        | phase = Planning
        , serial = serial
        , notice = "Planning…"
        , copy = "Copy command"
        , archive =
            if model.worker then
                Idle

            else
                Unavailable
      }
    , effect (Bridge.request serial fields)
    )


receive : Reply -> Model -> ( Model, Cmd Msg )
receive reply model =
    case reply of
        Started available ->
            run model.fields { model | worker = available }

        Offline ->
            ( { model | phase = Static, terminal = False, notice = "WebAssembly unavailable. Use the example command below." }, Cmd.none )

        NoTerminal ->
            ( { model | terminal = False }, Cmd.none )

        Columns count ->
            display { model | columns = count }

        Paste chunk ->
            display { model | buffer = Prompt.paste chunk model.buffer }

        Keys chunk ->
            let
                ( buffer, commands ) =
                    LineEditor.feed chunk model.buffer

                edited : Model
                edited =
                    { model | buffer = buffer }
            in
            case commands of
                [] ->
                    display edited

                [ raw ] ->
                    submit (String.trim raw) edited

                _ ->
                    invalid "Enter one command at a time." edited

        Planned serial settings rows ->
            if serial /= model.serial || model.phase /= Planning then
                ( model, Cmd.none )

            else
                display
                    { model
                        | fields = Recipe.draft settings
                        , plan = Plan settings rows
                        , archive =
                            if model.worker then
                                Idle

                            else
                                Unavailable
                        , phase = Complete
                        , notice =
                            if model.worker then
                                "Exit 0 · Tree planned locally. Save .7z generates the files in this tab."

                            else
                                "Exit 0 · Tree planned locally. Save paths is available."
                        , headline =
                            if settings == model.initial then
                                "Try 27 4 2 64"

                            else
                                "Seed " ++ String.fromInt settings.seed
                    }

        Archived serial url bytes ->
            if model.archive == Compressing serial then
                ( { model | archive = Ready url bytes }
                , effect (Bridge.message "download" serial [ ( "name", E.string ("fixture-" ++ String.fromInt model.plan.settings.seed ++ ".7z") ) ])
                )

            else
                ( model, Cmd.none )

        Failed serial problem ->
            if serial /= model.serial then
                ( model, Cmd.none )

            else if model.archive == Compressing serial then
                ( { model | archive = Broken }, Cmd.none )

            else if model.phase == Planning then
                invalid problem model

            else
                ( model, Cmd.none )

        Copied serial ok ->
            if serial == model.serial then
                ( { model
                    | copy =
                        if ok then
                            "Copied"

                        else
                            "Selected for copying"
                  }
                , Cmd.none
                )

            else
                ( model, Cmd.none )


submit : String -> Model -> ( Model, Cmd Msg )
submit raw model =
    case raw of
        "reset" ->
            update Reset model

        "help" ->
            display { model | headline = "seed files depth KiB", notice = "Enter four numbers, reset, or gen-fake-tree with --seed, --max-files, --max-depth and --max-size in K. Omitted flags use the example. The virtual path is ./fixture." }

        _ ->
            case Recipe.arguments (Recipe.draft model.initial) raw of
                Ok fields ->
                    run fields model

                Err problem ->
                    invalid problem model


invalid : String -> Model -> ( Model, Cmd Msg )
invalid problem model =
    display { model | phase = Invalid, headline = "Invalid input · help", notice = "Exit 1 · " ++ problem ++ " Showing the previous tree." }


display : Model -> ( Model, Cmd Msg )
display model =
    let
        line : { text : String, cursor : Int }
        line =
            LineEditor.snapshot model.buffer

        cell : { row : Int, column : Int }
        cell =
            Prompt.position model.columns model.buffer
    in
    ( model
    , effect
        (Bridge.message "display"
            model.serial
            [ ( "prefix", E.string Prompt.prefix )
            , ( "line", E.string line.text )
            , ( "cursor", E.int line.cursor )
            , ( "message", E.string model.headline )
            , ( "cols", E.int model.columns )
            , ( "row", E.int cell.row )
            , ( "column", E.int cell.column )
            ]
        )
    )


view : Model -> Html Msg
view model =
    let
        fields : Draft
        fields =
            model.fields

        enabled : Bool
        enabled =
            model.phase == Complete || model.phase == Invalid
    in
    div [ id "workspace" ]
        [ div [ id "demo" ]
            [ section [ class "controls" ]
                [ div [ class "row" ]
                    [ h2 [] [ text "Tree settings" ]
                    , button [ id "reset", hidden (not enabled), onClick Reset ] [ text "Reset" ]
                    ]
                , form [ hidden (not enabled), onSubmit Run, A.novalidate True ]
                    [ field "Seed" "seed" "0" "4294967295" fields.seed (\v -> { fields | seed = v })
                    , field "File limit" "count" "1" (String.fromInt Recipe.maxFiles) fields.count (\v -> { fields | count = v })
                    , field "Depth" "depth" "1" "5" fields.depth (\v -> { fields | depth = v })
                    , field "KiB limit" "budget" "1" "1024" fields.budget (\v -> { fields | budget = v })
                    , p [ id "demo-limits" ]
                        [ text ("The browser demo stops at " ++ String.fromInt Recipe.maxFiles ++ " files or the KiB limit, whichever comes first. For larger trees, use the CLI with ")
                        , code [] [ text "--max-files 1000" ]
                        , text "."
                        ]
                    , button [ class "generate" ] [ text "Generate tree ↵" ]
                    ]
                , div [ id "console", hidden (not model.terminal) ]
                    [ p [] [ text "Enter seed, files, depth and KiB. Try ", code [] [ text "27 4 2 64" ], text ", paste a command or type help." ]
                    , div [ id "tty", attribute "role" "group", attribute "aria-label" "Ghostty tree planner" ] []
                    ]
                , p [ id "status", attribute "role" "status" ] [ text model.notice ]
                , p [ hidden (model.terminal || model.phase == Static) ] [ text "Terminal unavailable. Use the fields above." ]
                ]
            , Preview.view
                (if enabled then
                    "Local WASM"

                 else
                    "Example"
                )
                enabled
                model.archive
                Save
                model.plan
            ]
        , section [ class "command" ]
            [ div [ class "row" ]
                [ h2 [] [ text "Run from a checkout" ], button [ id "copy", onClick Copy ] [ text model.copy ] ]
            , pre [] [ code [ id "cmd" ] [ text (Recipe.command model.plan.settings) ] ]
            , div [ id "summary", hidden (model.plan.settings /= model.initial) ] [ pre [] [ text model.summary ] ]
            ]
        ]


field : String -> String -> String -> String -> String -> (String -> Draft) -> Html Msg
field title key low high current change =
    label []
        [ text title
        , input
            ([ name key, type_ "number", A.min low, A.max high, A.required True, value current, onInput (change >> Change) ]
                ++ (if key == "count" then
                        [ attribute "aria-describedby" "demo-limits" ]

                    else
                        []
                   )
            )
            []
        ]
