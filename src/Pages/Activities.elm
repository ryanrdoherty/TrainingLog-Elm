module Pages.Activities exposing (Model, Msg(..), formDurationSecs, init, update, view)

import Components.ActivityForm as ActivityForm
import Components.Calendar as Calendar
import Components.Modal as Modal
import Html exposing (Html, button, div, span, table, tbody, td, text, th, thead, tr)
import Html.Attributes exposing (class)
import Html.Events exposing (onClick)
import Time
import Types.Activity exposing (Activity, ActivityId, formatDuration)


type ActiveView
    = TableView
    | CalendarView


type SortColumn
    = SortDate
    | SortType
    | SortDuration
    | SortDistance
    | SortCalories


type SortDir
    = Asc
    | Desc


type alias CalendarState =
    { year : Int
    , month : Int
    }


type alias Model =
    { activeView : ActiveView
    , sortCol : SortColumn
    , sortDir : SortDir
    , filterType : String
    , calendarState : CalendarState
    , firstDayOfWeek : Time.Weekday
    , zone : Time.Zone
    , modalForm : Maybe ActivityForm.Model
    }


type Msg
    = ViewToggled ActiveView
    | SortClicked SortColumn
    | FilterTypeChanged String
    | CalPrevMonth
    | CalNextMonth
    | AddActivityClicked
    | ActivityRowClicked Activity
    | ActivityIconClicked Activity
    | ModalClosed
    | FormMsg ActivityForm.Msg
    | SaveActivity
    | DeleteActivity ActivityId


init : Time.Zone -> Time.Weekday -> Time.Posix -> Model
init zone firstDay now =
    { activeView = TableView
    , sortCol = SortDate
    , sortDir = Desc
    , filterType = ""
    , calendarState =
        { year = Time.toYear zone now
        , month = monthToInt (Time.toMonth zone now)
        }
    , firstDayOfWeek = firstDay
    , zone = zone
    , modalForm = Nothing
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
        ViewToggled v ->
            { model | activeView = v }

        SortClicked col ->
            if model.sortCol == col then
                { model | sortDir = toggleDir model.sortDir }

            else
                { model | sortCol = col, sortDir = Desc }

        FilterTypeChanged s ->
            { model | filterType = s }

        CalPrevMonth ->
            let
                cs =
                    model.calendarState

                newMonth =
                    if cs.month == 1 then
                        12

                    else
                        cs.month - 1

                newYear =
                    if cs.month == 1 then
                        cs.year - 1

                    else
                        cs.year
            in
            { model | calendarState = { year = newYear, month = newMonth } }

        CalNextMonth ->
            let
                cs =
                    model.calendarState

                newMonth =
                    if cs.month == 12 then
                        1

                    else
                        cs.month + 1

                newYear =
                    if cs.month == 12 then
                        cs.year + 1

                    else
                        cs.year
            in
            { model | calendarState = { year = newYear, month = newMonth } }

        AddActivityClicked ->
            { model | modalForm = Just ActivityForm.initCreate }

        ActivityRowClicked activity ->
            { model | modalForm = Just (ActivityForm.initEdit activity model.zone) }

        ActivityIconClicked activity ->
            { model | modalForm = Just (ActivityForm.initEdit activity model.zone) }

        ModalClosed ->
            { model | modalForm = Nothing }

        FormMsg formMsg ->
            case model.modalForm of
                Just form ->
                    let
                        updatedForm =
                            ActivityForm.update formMsg form
                    in
                    { model | modalForm = Just updatedForm }

                Nothing ->
                    model

        SaveActivity ->
            model

        DeleteActivity _ ->
            model


toggleDir : SortDir -> SortDir
toggleDir dir =
    case dir of
        Asc ->
            Desc

        Desc ->
            Asc


formDurationSecs : ActivityForm.Model -> Int
formDurationSecs form =
    let
        h =
            Maybe.withDefault 0 (String.toInt form.durationHours)

        m =
            Maybe.withDefault 0 (String.toInt form.durationMins)

        s =
            Maybe.withDefault 0 (String.toInt form.durationSecs)
    in
    h * 3600 + m * 60 + s


view : Model -> List Activity -> Html Msg
view model activities =
    let
        filtered =
            if String.isEmpty model.filterType then
                activities

            else
                List.filter (\a -> String.toLower a.activityType == String.toLower model.filterType) activities
    in
    div [ class "activities-page" ]
        [ viewToolbar model
        , case model.activeView of
            TableView ->
                viewTable model filtered

            CalendarView ->
                viewCalendar model activities
        , case model.modalForm of
            Just form ->
                Modal.view ModalClosed (Html.map FormMsg (ActivityForm.view form))

            Nothing ->
                text ""
        ]


viewToolbar : Model -> Html Msg
viewToolbar model =
    div [ class "activities-toolbar" ]
        [ div [ class "view-toggle" ]
            [ button
                [ class
                    (if model.activeView == TableView then
                        "btn btn--primary"

                     else
                        "btn btn--ghost"
                    )
                , onClick (ViewToggled TableView)
                ]
                [ text "Table" ]
            , button
                [ class
                    (if model.activeView == CalendarView then
                        "btn btn--primary"

                     else
                        "btn btn--ghost"
                    )
                , onClick (ViewToggled CalendarView)
                ]
                [ text "Calendar" ]
            ]
        , button [ class "btn btn--primary", onClick AddActivityClicked ] [ text "+ Add Activity" ]
        ]


viewTable : Model -> List Activity -> Html Msg
viewTable model activities =
    let
        sorted =
            sortActivities model.sortCol model.sortDir activities
    in
    div [ class "table-container" ]
        [ table [ class "activity-table" ]
            [ thead []
                [ tr []
                    [ thSortable model SortDate "Date"
                    , thSortable model SortType "Type"
                    , thSortable model SortDuration "Duration"
                    , thSortable model SortDistance "Distance"
                    , thSortable model SortCalories "Calories"
                    , th [ class "activity-table__th" ] [ text "Notes" ]
                    ]
                ]
            , tbody []
                (List.map (viewRow model.zone) sorted)
            ]
        ]


thSortable : Model -> SortColumn -> String -> Html Msg
thSortable model col label =
    let
        indicator =
            if model.sortCol == col then
                if model.sortDir == Asc then
                    " ↑"

                else
                    " ↓"

            else
                ""
    in
    th [ class "activity-table__th activity-table__th--sortable", onClick (SortClicked col) ]
        [ text (label ++ indicator) ]


viewRow : Time.Zone -> Activity -> Html Msg
viewRow zone activity =
    tr [ class "activity-table__row", onClick (ActivityRowClicked activity) ]
        [ td [ class "activity-table__td" ] [ text (formatDate zone activity.startedAt) ]
        , td [ class "activity-table__td" ] [ text activity.activityType ]
        , td [ class "activity-table__td" ] [ text (formatDuration activity.durationSecs) ]
        , td [ class "activity-table__td" ] [ text (formatDistance activity.distanceMeters) ]
        , td [ class "activity-table__td" ] [ text (formatCalories activity.calories) ]
        , td [ class "activity-table__td activity-table__td--notes" ] [ text (Maybe.withDefault "" activity.notes) ]
        ]


viewCalendar : Model -> List Activity -> Html Msg
viewCalendar model activities =
    let
        config =
            { year = model.calendarState.year
            , month = model.calendarState.month
            , zone = model.zone
            , firstDayOfWeek = model.firstDayOfWeek
            , onPrevMonth = CalPrevMonth
            , onNextMonth = CalNextMonth
            , onActivityClick = ActivityIconClicked
            }
    in
    Calendar.view config activities


formatDate : Time.Zone -> Time.Posix -> String
formatDate zone posix =
    let
        y =
            String.fromInt (Time.toYear zone posix)

        m =
            String.padLeft 2 '0' (String.fromInt (monthToInt (Time.toMonth zone posix)))

        d =
            String.padLeft 2 '0' (String.fromInt (Time.toDay zone posix))
    in
    y ++ "-" ++ m ++ "-" ++ d


formatDistance : Maybe Float -> String
formatDistance maybeM =
    case maybeM of
        Just m ->
            if m >= 1000 then
                String.fromFloat (toFloat (round (m / 100)) / 10) ++ " km"

            else
                String.fromFloat m ++ " m"

        Nothing ->
            "—"


formatCalories : Maybe Int -> String
formatCalories maybeCal =
    case maybeCal of
        Just cal ->
            String.fromInt cal ++ " cal"

        Nothing ->
            "—"


sortActivities : SortColumn -> SortDir -> List Activity -> List Activity
sortActivities col dir activities =
    let
        sorted =
            case col of
                SortDate ->
                    List.sortBy (\a -> Time.posixToMillis a.startedAt) activities

                SortType ->
                    List.sortBy .activityType activities

                SortDuration ->
                    List.sortBy .durationSecs activities

                SortDistance ->
                    List.sortBy (\a -> Maybe.withDefault 0 a.distanceMeters) activities

                SortCalories ->
                    List.sortBy (\a -> toFloat (Maybe.withDefault 0 a.calories)) activities
    in
    case dir of
        Asc ->
            sorted

        Desc ->
            List.reverse sorted
