module Components.ActivityForm exposing
    ( Model
    , Msg(..)
    , initCreate
    , initEdit
    , update
    , view
    )

import Html exposing (Html, button, datalist, div, h2, input, label, option, select, text, textarea)
import Html.Attributes exposing (class, id, list, placeholder, step, type_, value)
import Html.Events exposing (onClick, onInput)
import Time
import Types.Activity exposing (Activity, ActivityId, commonActivityTypes, formatDuration)


type alias Model =
    { activityType : String
    , startedAt : String
    , durationHours : String
    , durationMins : String
    , durationSecs : String
    , distanceMeters : String
    , calories : String
    , notes : String
    , editingId : Maybe ActivityId
    , error : Maybe String
    , confirmDelete : Bool
    }


type Msg
    = TypeChanged String
    | StartedAtChanged String
    | DurationHoursChanged String
    | DurationMinsChanged String
    | DurationSecsChanged String
    | DistanceChanged String
    | CaloriesChanged String
    | NotesChanged String
    | SaveClicked
    | DeleteClicked
    | DeleteConfirmed
    | CancelClicked


initCreate : Model
initCreate =
    { activityType = ""
    , startedAt = ""
    , durationHours = "0"
    , durationMins = "0"
    , durationSecs = "0"
    , distanceMeters = ""
    , calories = ""
    , notes = ""
    , editingId = Nothing
    , error = Nothing
    , confirmDelete = False
    }


initEdit : Activity -> Time.Zone -> Model
initEdit activity zone =
    let
        year =
            Time.toYear zone activity.startedAt

        month =
            monthToInt (Time.toMonth zone activity.startedAt)

        day =
            Time.toDay zone activity.startedAt

        hour =
            Time.toHour zone activity.startedAt

        minute =
            Time.toMinute zone activity.startedAt

        pad n =
            String.padLeft 2 '0' (String.fromInt n)

        dateStr =
            String.fromInt year
                ++ "-"
                ++ pad month
                ++ "-"
                ++ pad day
                ++ "T"
                ++ pad hour
                ++ ":"
                ++ pad minute

        totalSecs =
            activity.durationSecs

        h =
            totalSecs // 3600

        m =
            modBy 60 (totalSecs // 60)

        s =
            modBy 60 totalSecs
    in
    { activityType = activity.activityType
    , startedAt = dateStr
    , durationHours = String.fromInt h
    , durationMins = String.fromInt m
    , durationSecs = String.fromInt s
    , distanceMeters = Maybe.withDefault "" (Maybe.map String.fromFloat activity.distanceMeters)
    , calories = Maybe.withDefault "" (Maybe.map String.fromInt activity.calories)
    , notes = Maybe.withDefault "" activity.notes
    , editingId = Just activity.id
    , error = Nothing
    , confirmDelete = False
    }


monthToInt : Time.Month -> Int
monthToInt month =
    case month of
        Time.Jan ->
            1

        Time.Feb ->
            2

        Time.Mar ->
            3

        Time.Apr ->
            4

        Time.May ->
            5

        Time.Jun ->
            6

        Time.Jul ->
            7

        Time.Aug ->
            8

        Time.Sep ->
            9

        Time.Oct ->
            10

        Time.Nov ->
            11

        Time.Dec ->
            12


update : Msg -> Model -> Model
update msg model =
    case msg of
        TypeChanged s ->
            { model | activityType = s }

        StartedAtChanged s ->
            { model | startedAt = s }

        DurationHoursChanged s ->
            { model | durationHours = s }

        DurationMinsChanged s ->
            { model | durationMins = s }

        DurationSecsChanged s ->
            { model | durationSecs = s }

        DistanceChanged s ->
            { model | distanceMeters = s }

        CaloriesChanged s ->
            { model | calories = s }

        NotesChanged s ->
            { model | notes = s }

        DeleteClicked ->
            { model | confirmDelete = True }

        _ ->
            model


view : Model -> Html Msg
view model =
    div [ class "activity-form" ]
        [ h2 [ class "activity-form__title" ]
            [ text
                (if model.editingId == Nothing then
                    "New Activity"

                 else
                    "Edit Activity"
                )
            ]
        , case model.error of
            Just err ->
                div [ class "form-error" ] [ text err ]

            Nothing ->
                text ""
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Activity Type" ]
            , input
                [ class "form-input"
                , list "activity-types"
                , placeholder "e.g. Running"
                , value model.activityType
                , onInput TypeChanged
                ]
                []
            , datalist [ id "activity-types" ]
                (List.map (\t -> option [ value t ] []) commonActivityTypes)
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Date & Time" ]
            , input
                [ class "form-input"
                , type_ "datetime-local"
                , value model.startedAt
                , onInput StartedAtChanged
                ]
                []
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Duration" ]
            , div [ class "form-row" ]
                [ input [ class "form-input form-input--narrow", type_ "number", placeholder "h", value model.durationHours, onInput DurationHoursChanged ] []
                , input [ class "form-input form-input--narrow", type_ "number", placeholder "m", value model.durationMins, onInput DurationMinsChanged ] []
                , input [ class "form-input form-input--narrow", type_ "number", placeholder "s", value model.durationSecs, onInput DurationSecsChanged ] []
                ]
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Distance (meters)" ]
            , input [ class "form-input", type_ "number", step "0.01", placeholder "optional", value model.distanceMeters, onInput DistanceChanged ] []
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Calories" ]
            , input [ class "form-input", type_ "number", placeholder "optional", value model.calories, onInput CaloriesChanged ] []
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Notes" ]
            , textarea [ class "form-input form-textarea", placeholder "optional", value model.notes, onInput NotesChanged ] []
            ]
        , div [ class "form-actions" ]
            ([ button [ class "btn btn--primary", onClick SaveClicked ] [ text "Save" ]
             , button [ class "btn btn--ghost", onClick CancelClicked ] [ text "Cancel" ]
             ]
                ++ (case model.editingId of
                        Just _ ->
                            if model.confirmDelete then
                                [ button [ class "btn btn--danger", onClick DeleteConfirmed ] [ text "Confirm Delete" ] ]

                            else
                                [ button [ class "btn btn--danger", onClick DeleteClicked ] [ text "Delete" ] ]

                        Nothing ->
                            []
                   )
            )
        ]
