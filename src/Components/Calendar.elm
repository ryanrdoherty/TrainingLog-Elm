module Components.Calendar exposing (view)

import Html exposing (Html, button, div, span, text)
import Html.Attributes exposing (class, title)
import Html.Events exposing (onClick)
import Time
import Types.Activity exposing (Activity, activityIcon)


type alias Config msg =
    { year : Int
    , month : Int
    , zone : Time.Zone
    , firstDayOfWeek : Time.Weekday
    , onPrevMonth : msg
    , onNextMonth : msg
    , onActivityClick : Activity -> msg
    }


type alias DayCell =
    { year : Int
    , month : Int
    , day : Int
    , isCurrentMonth : Bool
    }


view : Config msg -> List Activity -> Html msg
view config activities =
    let
        grid =
            calendarGrid config

        header =
            weekdayHeaders config.firstDayOfWeek
    in
    div [ class "calendar" ]
        [ viewMonthNav config
        , div [ class "calendar__header" ]
            (List.map (\h -> div [ class "calendar__weekday" ] [ text h ]) header)
        , div [ class "calendar__grid" ]
            (List.map (viewDayCell config activities) grid)
        ]


viewMonthNav : Config msg -> Html msg
viewMonthNav config =
    div [ class "calendar__nav" ]
        [ button [ class "btn btn--ghost", onClick config.onPrevMonth ] [ text "‹" ]
        , span [ class "calendar__month-label" ]
            [ text (monthName config.month ++ " " ++ String.fromInt config.year) ]
        , button [ class "btn btn--ghost", onClick config.onNextMonth ] [ text "›" ]
        ]


viewDayCell : Config msg -> List Activity -> DayCell -> Html msg
viewDayCell config activities cell =
    let
        cellActivities =
            List.filter
                (\a ->
                    Time.toYear config.zone a.startedAt
                        == cell.year
                        && monthToInt (Time.toMonth config.zone a.startedAt)
                        == cell.month
                        && Time.toDay config.zone a.startedAt
                        == cell.day
                )
                activities

        cellClass =
            if cell.isCurrentMonth then
                "calendar__cell"

            else
                "calendar__cell calendar__cell--other-month"
    in
    div [ class cellClass ]
        [ span [ class "calendar__day-number" ] [ text (String.fromInt cell.day) ]
        , div [ class "calendar__badges" ]
            (List.map (viewBadge config) cellActivities)
        ]


viewBadge : Config msg -> Activity -> Html msg
viewBadge config activity =
    span
        [ class "activity-badge"
        , title activity.activityType
        , onClick (config.onActivityClick activity)
        ]
        [ text (activityIcon activity.activityType) ]


calendarGrid : Config msg -> List DayCell
calendarGrid config =
    let
        daysInThisMonth =
            daysInMonth config.year config.month

        firstDayPosix =
            posixForDate config.year config.month 1

        firstWeekday =
            Time.toWeekday Time.utc firstDayPosix

        leadingDays =
            weekdayOffset config.firstDayOfWeek firstWeekday

        totalCells =
            42
    in
    List.map
        (\i ->
            let
                dayIndex =
                    i - leadingDays + 1
            in
            if dayIndex < 1 then
                let
                    prevMonthDays =
                        daysInMonth
                            (if config.month == 1 then
                                config.year - 1

                             else
                                config.year
                            )
                            (if config.month == 1 then
                                12

                             else
                                config.month - 1
                            )

                    d =
                        prevMonthDays + dayIndex

                    m =
                        if config.month == 1 then
                            12

                        else
                            config.month - 1

                    y =
                        if config.month == 1 then
                            config.year - 1

                        else
                            config.year
                in
                { year = y, month = m, day = d, isCurrentMonth = False }

            else if dayIndex > daysInThisMonth then
                let
                    d =
                        dayIndex - daysInThisMonth

                    m =
                        if config.month == 12 then
                            1

                        else
                            config.month + 1

                    y =
                        if config.month == 12 then
                            config.year + 1

                        else
                            config.year
                in
                { year = y, month = m, day = d, isCurrentMonth = False }

            else
                { year = config.year, month = config.month, day = dayIndex, isCurrentMonth = True }
        )
        (List.range 0 (totalCells - 1))


posixForDate : Int -> Int -> Int -> Time.Posix
posixForDate year month day =
    let
        epochDays =
            dateToDays year month day
    in
    Time.millisToPosix (epochDays * 86400 * 1000)


dateToDays : Int -> Int -> Int -> Int
dateToDays year month day =
    let
        y =
            year - 1

        yearDays =
            365 * y + y // 4 - y // 100 + y // 400

        monthDays =
            List.sum (List.take (month - 1) (monthLengths year))

        epochOffset =
            dateToDaysRaw 1970 1 1
    in
    yearDays + monthDays + day - epochOffset


dateToDaysRaw : Int -> Int -> Int -> Int
dateToDaysRaw year month day =
    let
        y =
            year - 1

        yearDays =
            365 * y + y // 4 - y // 100 + y // 400

        monthDays =
            List.sum (List.take (month - 1) (monthLengths year))
    in
    yearDays + monthDays + day


monthLengths : Int -> List Int
monthLengths year =
    [ 31
    , if isLeapYear year then
        29

      else
        28
    , 31
    , 30
    , 31
    , 30
    , 31
    , 31
    , 30
    , 31
    , 30
    , 31
    ]


isLeapYear : Int -> Bool
isLeapYear year =
    (modBy 4 year == 0 && modBy 100 year /= 0) || modBy 400 year == 0


daysInMonth : Int -> Int -> Int
daysInMonth year month =
    Maybe.withDefault 30 (List.head (List.drop (month - 1) (monthLengths year)))


weekdayOffset : Time.Weekday -> Time.Weekday -> Int
weekdayOffset firstDay targetDay =
    let
        toNum wd =
            case wd of
                Time.Sun ->
                    0

                Time.Mon ->
                    1

                Time.Tue ->
                    2

                Time.Wed ->
                    3

                Time.Thu ->
                    4

                Time.Fri ->
                    5

                Time.Sat ->
                    6

        firstNum =
            toNum firstDay

        targetNum =
            toNum targetDay
    in
    modBy 7 (targetNum - firstNum + 7)


weekdayHeaders : Time.Weekday -> List String
weekdayHeaders firstDay =
    let
        allDays =
            [ "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" ]

        offset =
            case firstDay of
                Time.Mon ->
                    1

                _ ->
                    0
    in
    List.drop offset allDays ++ List.take offset allDays


monthName : Int -> String
monthName month =
    case month of
        1 ->
            "January"

        2 ->
            "February"

        3 ->
            "March"

        4 ->
            "April"

        5 ->
            "May"

        6 ->
            "June"

        7 ->
            "July"

        8 ->
            "August"

        9 ->
            "September"

        10 ->
            "October"

        11 ->
            "November"

        _ ->
            "December"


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
