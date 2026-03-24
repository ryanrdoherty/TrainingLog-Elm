module Api.Profile exposing (getMe, updatePreferences, updateProfile)

import Http
import Json.Decode as Decode
import Json.Encode as Encode
import Types.User exposing (Profile, User, meDecoder)


authHeader : String -> Http.Header
authHeader token =
    Http.header "Authorization" ("Bearer " ++ token)


getMe :
    String
    -> String
    -> (Result Http.Error ( User, Profile ) -> msg)
    -> Cmd msg
getMe apiBase token toMsg =
    Http.request
        { method = "GET"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/me"
        , body = Http.emptyBody
        , expect = Http.expectJson toMsg meDecoder
        , timeout = Just 10000
        , tracker = Nothing
        }


updateProfile :
    String
    -> String
    ->
        { displayName : Maybe String
        , preferredUnits : Maybe String
        , phoneNumber : Maybe String
        }
    -> (Result Http.Error () -> msg)
    -> Cmd msg
updateProfile apiBase token fields toMsg =
    let
        optField key maybeVal =
            case maybeVal of
                Just v ->
                    [ ( key, Encode.string v ) ]

                Nothing ->
                    []

        body =
            Encode.object
                (optField "display_name" fields.displayName
                    ++ optField "preferred_units" fields.preferredUnits
                    ++ optField "phone_number" fields.phoneNumber
                )
    in
    Http.request
        { method = "PUT"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/me/profile"
        , body = Http.jsonBody body
        , expect = Http.expectJson toMsg (Decode.succeed ())
        , timeout = Just 10000
        , tracker = Nothing
        }


updatePreferences :
    String
    -> String
    -> Encode.Value
    -> (Result Http.Error () -> msg)
    -> Cmd msg
updatePreferences apiBase token prefs toMsg =
    Http.request
        { method = "PUT"
        , headers = [ authHeader token ]
        , url = apiBase ++ "/me/preferences"
        , body = Http.jsonBody prefs
        , expect = Http.expectJson toMsg (Decode.succeed ())
        , timeout = Just 10000
        , tracker = Nothing
        }
