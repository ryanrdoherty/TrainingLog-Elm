module Api.Auth exposing
    ( forgotPassword
    , login
    , register
    , requestOtp
    , resetPassword
    , verifyEmail
    , verifyOtp
    )

import Http
import Json.Decode as Decode
import Json.Encode as Encode


tokenDecoder : Decode.Decoder String
tokenDecoder =
    Decode.field "token" Decode.string


messageDecoder : Decode.Decoder ()
messageDecoder =
    Decode.succeed ()


login :
    String
    -> String
    -> String
    -> (Result Http.Error String -> msg)
    -> Cmd msg
login apiBase email password toMsg =
    Http.post
        { url = apiBase ++ "/auth/login"
        , body =
            Http.jsonBody
                (Encode.object
                    [ ( "email", Encode.string email )
                    , ( "password", Encode.string password )
                    ]
                )
        , expect = Http.expectJson toMsg tokenDecoder
        }


register :
    String
    -> String
    -> String
    -> (Result Http.Error () -> msg)
    -> Cmd msg
register apiBase email password toMsg =
    Http.post
        { url = apiBase ++ "/auth/register"
        , body =
            Http.jsonBody
                (Encode.object
                    [ ( "email", Encode.string email )
                    , ( "password", Encode.string password )
                    ]
                )
        , expect = Http.expectJson toMsg messageDecoder
        }


requestOtp :
    String
    -> String
    -> String
    -> (Result Http.Error () -> msg)
    -> Cmd msg
requestOtp apiBase identifier channel toMsg =
    Http.post
        { url = apiBase ++ "/auth/otp/request"
        , body =
            Http.jsonBody
                (Encode.object
                    [ ( "identifier", Encode.string identifier )
                    , ( "channel", Encode.string channel )
                    ]
                )
        , expect = Http.expectJson toMsg messageDecoder
        }


verifyOtp :
    String
    -> String
    -> String
    -> (Result Http.Error String -> msg)
    -> Cmd msg
verifyOtp apiBase identifier code toMsg =
    Http.post
        { url = apiBase ++ "/auth/otp/verify"
        , body =
            Http.jsonBody
                (Encode.object
                    [ ( "identifier", Encode.string identifier )
                    , ( "code", Encode.string code )
                    ]
                )
        , expect = Http.expectJson toMsg tokenDecoder
        }


verifyEmail :
    String
    -> String
    -> (Result Http.Error String -> msg)
    -> Cmd msg
verifyEmail apiBase token toMsg =
    Http.post
        { url = apiBase ++ "/auth/verify-email"
        , body =
            Http.jsonBody
                (Encode.object [ ( "token", Encode.string token ) ])
        , expect = Http.expectJson toMsg tokenDecoder
        }


forgotPassword :
    String
    -> String
    -> (Result Http.Error () -> msg)
    -> Cmd msg
forgotPassword apiBase email toMsg =
    Http.post
        { url = apiBase ++ "/auth/forgot-password"
        , body =
            Http.jsonBody
                (Encode.object [ ( "email", Encode.string email ) ])
        , expect = Http.expectJson toMsg messageDecoder
        }


resetPassword :
    String
    -> String
    -> String
    -> (Result Http.Error () -> msg)
    -> Cmd msg
resetPassword apiBase resetToken newPassword toMsg =
    Http.post
        { url = apiBase ++ "/auth/reset-password"
        , body =
            Http.jsonBody
                (Encode.object
                    [ ( "token", Encode.string resetToken )
                    , ( "new_password", Encode.string newPassword )
                    ]
                )
        , expect = Http.expectJson toMsg messageDecoder
        }
