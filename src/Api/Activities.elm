module Api.Activities exposing
    ( createActivity
    , deleteActivity
    , listActivities
    , updateActivity
    )

import Http
import Iso8601
import Json.Decode as Decode
import Json.Encode as Encode
import Time
import Types.Activity exposing (Activity, ActivityId, activityDecoder, activityListDecoder)


authHeader : String -> Http.Header
authHeader token =
    Http.header "Authorization" ("Bearer " ++ token)


listActivities :
    String
    -> String
    -> Int
    -> (Result Http.Error (List Activity) -> msg)
    -> Cmd msg
listActivities apiBase token limit toMsg =
    Http.request
        { method = "GET"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/activities?limit=" ++ String.fromInt limit ++ "&offset=0"
        , body = Http.emptyBody
        , expect = Http.expectJson toMsg activityListDecoder
        , timeout = Just 30000
        , tracker = Nothing
        }


createActivity :
    String
    -> String
    ->
        { activityType : String
        , startedAt : Time.Posix
        , durationSecs : Int
        , distanceMeters : Maybe Float
        , calories : Maybe Int
        , notes : Maybe String
        }
    -> (Result Http.Error Activity -> msg)
    -> Cmd msg
createActivity apiBase token req toMsg =
    let
        optFloat key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.float v ) ]

                Nothing ->
                    []

        optInt key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.int v ) ]

                Nothing ->
                    []

        optStr key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.string v ) ]

                Nothing ->
                    []

        body =
            Encode.object
                ([ ( "activity_type", Encode.string req.activityType )
                 , ( "started_at", Encode.string (Iso8601.fromTime req.startedAt) )
                 , ( "duration_secs", Encode.int req.durationSecs )
                 ]
                    ++ optFloat "distance_meters" req.distanceMeters
                    ++ optInt "calories" req.calories
                    ++ optStr "notes" req.notes
                )
    in
    Http.request
        { method = "POST"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/activities"
        , body = Http.jsonBody body
        , expect = Http.expectJson toMsg activityDecoder
        , timeout = Just 10000
        , tracker = Nothing
        }


updateActivity :
    String
    -> String
    -> ActivityId
    ->
        { activityType : Maybe String
        , startedAt : Maybe Time.Posix
        , durationSecs : Maybe Int
        , distanceMeters : Maybe Float
        , calories : Maybe Int
        , notes : Maybe String
        }
    -> (Result Http.Error () -> msg)
    -> Cmd msg
updateActivity apiBase token id_ req toMsg =
    let
        optStr key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.string v ) ]

                Nothing ->
                    []

        optInt key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.int v ) ]

                Nothing ->
                    []

        optFloat key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.float v ) ]

                Nothing ->
                    []

        optTime key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.string (Iso8601.fromTime v) ) ]

                Nothing ->
                    []

        body =
            Encode.object
                (optStr "activity_type" req.activityType
                    ++ optTime "started_at" req.startedAt
                    ++ optInt "duration_secs" req.durationSecs
                    ++ optFloat "distance_meters" req.distanceMeters
                    ++ optInt "calories" req.calories
                    ++ optStr "notes" req.notes
                )
    in
    Http.request
        { method = "PUT"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/activities/" ++ id_
        , body = Http.jsonBody body
        , expect = Http.expectJson toMsg (Decode.succeed ())
        , timeout = Just 10000
        , tracker = Nothing
        }


deleteActivity :
    String
    -> String
    -> ActivityId
    -> (Result Http.Error () -> msg)
    -> Cmd msg
deleteActivity apiBase token id_ toMsg =
    Http.request
        { method = "DELETE"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/activities/" ++ id_
        , body = Http.emptyBody
        , expect = Http.expectJson toMsg (Decode.succeed ())
        , timeout = Just 10000
        , tracker = Nothing
        }
