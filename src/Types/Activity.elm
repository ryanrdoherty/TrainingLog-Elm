module Types.Activity exposing
    ( Activity
    , ActivityId
    , activityDecoder
    , activityIcon
    , activityListDecoder
    , commonActivityTypes
    , formatDuration
    )

import Iso8601
import Json.Decode as Decode exposing (Decoder)
import Time


type alias ActivityId =
    String


type alias Activity =
    { id : ActivityId
    , activityType : String
    , startedAt : Time.Posix
    , durationSecs : Int
    , distanceMeters : Maybe Float
    , calories : Maybe Int
    , notes : Maybe String
    , source : String
    , createdAt : Time.Posix
    }


activityDecoder : Decoder Activity
activityDecoder =
    Decode.map8
        (\id_ type_ started duration distance calories_ notes_ source_ ->
            { id = id_
            , activityType = type_
            , startedAt = started
            , durationSecs = duration
            , distanceMeters = distance
            , calories = calories_
            , notes = notes_
            , source = source_
            , createdAt = started
            }
        )
        (Decode.field "id" Decode.string)
        (Decode.field "activity_type" Decode.string)
        (Decode.field "started_at" Iso8601.decoder)
        (Decode.field "duration_secs" Decode.int)
        (Decode.field "distance_meters" (Decode.nullable Decode.float))
        (Decode.field "calories" (Decode.nullable Decode.int))
        (Decode.field "notes" (Decode.nullable Decode.string))
        (Decode.field "source" Decode.string)


activityListDecoder : Decoder (List Activity)
activityListDecoder =
    Decode.field "activities" (Decode.list activityDecoder)


activityIcon : String -> String
activityIcon activityType =
    let
        t =
            String.toLower activityType
    in
    if t == "run" || t == "running" then
        "🏃"

    else if t == "swim" || t == "swimming" then
        "🏊"

    else if t == "cycle" || t == "cycling" || t == "bike" || t == "biking" then
        "🚴"

    else if t == "lift" || t == "weights" || t == "strength" then
        "🏋️"

    else if t == "walk" || t == "walking" then
        "🚶"

    else if t == "hike" || t == "hiking" then
        "🥾"

    else if t == "yoga" then
        "🧘"

    else if t == "row" || t == "rowing" then
        "🚣"

    else
        "⚡"


commonActivityTypes : List String
commonActivityTypes =
    [ "Running", "Walking", "Cycling", "Swimming", "Hiking", "Lift", "Yoga", "Rowing", "Other" ]


formatDuration : Int -> String
formatDuration secs =
    let
        h =
            secs // 3600

        m =
            modBy 60 (secs // 60)

        s =
            modBy 60 secs
    in
    if h > 0 then
        String.fromInt h ++ "h " ++ String.padLeft 2 '0' (String.fromInt m) ++ "m"

    else
        String.fromInt m ++ "m " ++ String.padLeft 2 '0' (String.fromInt s) ++ "s"
