module Pages.ForgotPassword exposing (Model, Msg(..), init, update, view)

import Html exposing (Html, button, div, h2, input, label, p, text)
import Html.Attributes exposing (class, disabled, placeholder, type_, value)
import Html.Events exposing (onClick, onInput)


type alias Model =
    { email : String
    , loading : Bool
    , sent : Bool
    , error : Maybe String
    }


type Msg
    = EmailChanged String
    | SubmitClicked
    | SubmitResult (Result () ())


init : Model
init =
    { email = "", loading = False, sent = False, error = Nothing }


update : Msg -> Model -> Model
update msg model =
    case msg of
        EmailChanged s ->
            { model | email = s }

        SubmitClicked ->
            { model | loading = True, error = Nothing }

        SubmitResult _ ->
            -- Always show success to prevent enumeration
            { model | loading = False, sent = True }


view : Model -> Html Msg
view model =
    div [ class "simple-page" ]
        [ h2 [] [ text "Forgot Password" ]
        , if model.sent then
            p [ class "form-success" ]
                [ text "If that email is registered, you will receive a reset link shortly." ]

          else
            div [ class "simple-form" ]
                [ case model.error of
                    Just err ->
                        div [ class "form-error" ] [ text err ]

                    Nothing ->
                        text ""
                , div [ class "form-group" ]
                    [ label [ class "form-label" ] [ text "Email" ]
                    , input [ class "form-input", type_ "email", value model.email, onInput EmailChanged, placeholder "you@example.com" ] []
                    ]
                , button [ class "btn btn--primary", onClick SubmitClicked, disabled model.loading ]
                    [ text
                        (if model.loading then
                            "Sending…"

                         else
                            "Send Reset Link"
                        )
                    ]
                ]
        ]
