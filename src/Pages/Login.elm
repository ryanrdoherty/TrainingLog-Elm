module Pages.Login exposing (Model, Msg(..), init, update, view)

import Html exposing (Html, a, button, div, h1, input, label, p, span, text)
import Html.Attributes exposing (class, disabled, href, placeholder, type_, value)
import Html.Events exposing (onClick, onInput)


type Tab
    = PasswordTab
    | OtpTab
    | RegisterTab


type OtpStep
    = OtpRequestStep
    | OtpVerifyStep


type alias Model =
    { activeTab : Tab
    , email : String
    , password : String
    , otpIdentifier : String
    , otpChannel : String
    , otpCode : String
    , otpStep : OtpStep
    , loading : Bool
    , error : Maybe String
    , registerSuccess : Bool
    }


type Msg
    = TabSelected Tab
    | EmailChanged String
    | PasswordChanged String
    | OtpIdentifierChanged String
    | OtpChannelChanged String
    | OtpCodeChanged String
    | SubmitLogin
    | SubmitOtpRequest
    | SubmitOtpVerify
    | SubmitRegister
    | LoginResult (Result () String)
    | OtpRequestResult (Result () ())
    | OtpVerifyResult (Result () String)
    | RegisterResult (Result () ())


init : Model
init =
    { activeTab = PasswordTab
    , email = ""
    , password = ""
    , otpIdentifier = ""
    , otpChannel = "email"
    , otpCode = ""
    , otpStep = OtpRequestStep
    , loading = False
    , error = Nothing
    , registerSuccess = False
    }


update : Msg -> Model -> Model
update msg model =
    case msg of
        TabSelected tab ->
            { model | activeTab = tab, error = Nothing }

        EmailChanged s ->
            { model | email = s }

        PasswordChanged s ->
            { model | password = s }

        OtpIdentifierChanged s ->
            { model | otpIdentifier = s }

        OtpChannelChanged s ->
            { model | otpChannel = s }

        OtpCodeChanged s ->
            { model | otpCode = s }

        SubmitLogin ->
            { model | loading = True, error = Nothing }

        SubmitOtpRequest ->
            { model | loading = True, error = Nothing }

        SubmitOtpVerify ->
            { model | loading = True, error = Nothing }

        SubmitRegister ->
            { model | loading = True, error = Nothing }

        LoginResult (Ok _) ->
            { model | loading = False }

        LoginResult (Err _) ->
            { model | loading = False, error = Just "Invalid email or password." }

        OtpRequestResult (Ok _) ->
            { model | loading = False, otpStep = OtpVerifyStep }

        OtpRequestResult (Err _) ->
            { model | loading = False, error = Just "Failed to send code. Please try again." }

        OtpVerifyResult (Ok _) ->
            { model | loading = False }

        OtpVerifyResult (Err _) ->
            { model | loading = False, error = Just "Invalid or expired code." }

        RegisterResult (Ok _) ->
            { model | loading = False, registerSuccess = True }

        RegisterResult (Err _) ->
            { model | loading = False, error = Just "Registration failed. Email may already be in use." }


view : Model -> Html Msg
view model =
    div [ class "login-page" ]
        [ div [ class "login-card" ]
            [ h1 [ class "login-title" ] [ text "Sports Log" ]
            , viewTabs model
            , case model.error of
                Just err ->
                    div [ class "form-error" ] [ text err ]

                Nothing ->
                    text ""
            , case model.activeTab of
                PasswordTab ->
                    viewPasswordForm model

                OtpTab ->
                    viewOtpForm model

                RegisterTab ->
                    viewRegisterForm model
            ]
        ]


viewTabs : Model -> Html Msg
viewTabs model =
    div [ class "login-tabs" ]
        [ button
            [ class (tabClass model.activeTab PasswordTab)
            , onClick (TabSelected PasswordTab)
            ]
            [ text "Password" ]
        , button
            [ class (tabClass model.activeTab OtpTab)
            , onClick (TabSelected OtpTab)
            ]
            [ text "Code" ]
        , button
            [ class (tabClass model.activeTab RegisterTab)
            , onClick (TabSelected RegisterTab)
            ]
            [ text "Register" ]
        ]


tabClass : Tab -> Tab -> String
tabClass active tab =
    if active == tab then
        "login-tab login-tab--active"

    else
        "login-tab"


viewPasswordForm : Model -> Html Msg
viewPasswordForm model =
    div [ class "login-form" ]
        [ div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Email" ]
            , input [ class "form-input", type_ "email", value model.email, onInput EmailChanged, placeholder "you@example.com" ] []
            ]
        , div [ class "form-group" ]
            [ label [ class "form-label" ] [ text "Password" ]
            , input [ class "form-input", type_ "password", value model.password, onInput PasswordChanged, placeholder "••••••••" ] []
            ]
        , div [ class "form-group" ]
            [ a [ href "/forgot-password", class "login-link" ] [ text "Forgot password?" ] ]
        , button
            [ class "btn btn--primary login-submit"
            , onClick SubmitLogin
            , disabled model.loading
            ]
            [ text
                (if model.loading then
                    "Signing in…"

                 else
                    "Sign In"
                )
            ]
        ]


viewOtpForm : Model -> Html Msg
viewOtpForm model =
    case model.otpStep of
        OtpRequestStep ->
            div [ class "login-form" ]
                [ p [ class "login-hint" ] [ text "Enter your email or phone number to receive a login code." ]
                , div [ class "form-group" ]
                    [ label [ class "form-label" ] [ text "Email or Phone" ]
                    , input [ class "form-input", type_ "text", value model.otpIdentifier, onInput OtpIdentifierChanged, placeholder "you@example.com or +1555…" ] []
                    ]
                , div [ class "form-group" ]
                    [ label [ class "form-label" ] [ text "Send via" ]
                    , div [ class "radio-group" ]
                        [ label [ class "radio-label" ]
                            [ input [ type_ "radio", value "email", Html.Attributes.checked (model.otpChannel == "email"), onClick (OtpChannelChanged "email") ] []
                            , text " Email"
                            ]
                        , label [ class "radio-label" ]
                            [ input [ type_ "radio", value "sms", Html.Attributes.checked (model.otpChannel == "sms"), onClick (OtpChannelChanged "sms") ] []
                            , text " SMS"
                            ]
                        ]
                    ]
                , button [ class "btn btn--primary login-submit", onClick SubmitOtpRequest, disabled model.loading ]
                    [ text
                        (if model.loading then
                            "Sending…"

                         else
                            "Send Code"
                        )
                    ]
                ]

        OtpVerifyStep ->
            div [ class "login-form" ]
                [ p [ class "login-hint" ] [ text ("Enter the 6-digit code sent to " ++ model.otpIdentifier) ]
                , div [ class "form-group" ]
                    [ label [ class "form-label" ] [ text "Code" ]
                    , input [ class "form-input form-input--code", type_ "text", value model.otpCode, onInput OtpCodeChanged, placeholder "000000" ] []
                    ]
                , button [ class "btn btn--primary login-submit", onClick SubmitOtpVerify, disabled model.loading ]
                    [ text
                        (if model.loading then
                            "Verifying…"

                         else
                            "Verify Code"
                        )
                    ]
                , button [ class "btn btn--ghost", onClick (OtpChannelChanged model.otpChannel) ]
                    [ text "← Back" ]
                ]


viewRegisterForm : Model -> Html Msg
viewRegisterForm model =
    if model.registerSuccess then
        div [ class "login-form" ]
            [ div [ class "form-success" ]
                [ text "Registration successful! Check your email to verify your account, then sign in." ]
            ]

    else
        div [ class "login-form" ]
            [ div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Email" ]
                , input [ class "form-input", type_ "email", value model.email, onInput EmailChanged, placeholder "you@example.com" ] []
                ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Password" ]
                , input [ class "form-input", type_ "password", value model.password, onInput PasswordChanged, placeholder "At least 8 characters" ] []
                ]
            , button [ class "btn btn--primary login-submit", onClick SubmitRegister, disabled model.loading ]
                [ text
                    (if model.loading then
                        "Registering…"

                     else
                        "Create Account"
                    )
                ]
            , div [ class "login-oauth" ]
                [ p [ class "login-or" ] [ text "— or sign in with —" ]
                , a [ href "/auth/login/google", class "btn btn--oauth" ] [ text "Continue with Google" ]
                , a [ href "/auth/login/facebook", class "btn btn--oauth" ] [ text "Continue with Facebook" ]
                ]
            ]
