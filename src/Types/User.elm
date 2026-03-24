module Types.User exposing (Profile, User, defaultFirstDayOfWeek, meDecoder)

import Json.Decode as Decode exposing (Decoder)
import Time


type alias User =
    { id : String
    , email : String
    }


type alias Profile =
    { displayName : Maybe String
    , preferredUnits : String
    , phoneNumber : Maybe String
    , phoneVerified : Bool
    , firstDayOfWeek : Time.Weekday
    }


defaultFirstDayOfWeek : Time.Weekday
defaultFirstDayOfWeek =
    Time.Sun


meDecoder : Decoder ( User, Profile )
meDecoder =
    Decode.map2 Tuple.pair
        userDecoder
        (Decode.field "profile" profileDecoder)


userDecoder : Decoder User
userDecoder =
    Decode.map2 User
        (Decode.field "id" Decode.string)
        (Decode.field "email" Decode.string)


profileDecoder : Decoder Profile
profileDecoder =
    Decode.map5 Profile
        (Decode.field "display_name" (Decode.nullable Decode.string))
        (Decode.field "preferred_units" Decode.string)
        (Decode.field "phone_number" (Decode.nullable Decode.string))
        (Decode.field "phone_verified" Decode.bool)
        firstDayDecoder


firstDayDecoder : Decoder Time.Weekday
firstDayDecoder =
    Decode.oneOf
        [ Decode.at [ "preferences", "first_day_of_week" ] Decode.string
            |> Decode.andThen
                (\s ->
                    case s of
                        "monday" ->
                            Decode.succeed Time.Mon

                        _ ->
                            Decode.succeed Time.Sun
                )
        , Decode.succeed Time.Sun
        ]
