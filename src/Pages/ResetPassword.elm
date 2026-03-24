module Pages.ResetPassword exposing (Model, Msg(..), init, update, view)

import Html exposing (Html, button, div, h2, input, label, p, text)
import Html.Attributes exposing (class, disabled, placeholder, type_, value)
import Html.Events exposing (onClick, onInput)


type alias Model =
    { token : String
    , newPassword : String
    , loading : Bool
    , done : Bool
    , error : Maybe String
    }


type Msg
    = PasswordChanged String
    | SubmitClicked
    | SubmitResult (Result () ())


init : String -> Model
init token =
    { token = token, newPassword = "", loading = False, done = False, error = Nothing }


update : Msg -> Model -> Model
update msg model =
    case msg of
        PasswordChanged s ->
            { model | newPassword = s }

        SubmitClicked ->
            { model | loading = True, error = Nothing }

        SubmitResult (Ok _) ->
            { model | loading = False, done = True }

        SubmitResult (Err _) ->
            { model | loading = False, error = Just "Invalid or expired reset token." }


view : Model -> Html Msg
view model =
    div [ class "simple-page" ]
        [ h2 [] [ text "Reset Password" ]
        , if model.done then
            p [ class "form-success" ] [ text "Password updated. You can now sign in." ]

          else
            div [ class "simple-form" ]
                [ case model.error of
                    Just err ->
                        div [ class "form-error" ] [ text err ]

                    Nothing ->
                        text ""
                , div [ class "form-group" ]
                    [ label [ class "form-label" ] [ text "New Password" ]
                    , input [ class "form-input", type_ "password", value model.newPassword, onInput PasswordChanged, placeholder "At least 8 characters" ] []
                    ]
                , button [ class "btn btn--primary", onClick SubmitClicked, disabled model.loading ]
                    [ text
                        (if model.loading then
                            "Saving…"

                         else
                            "Set New Password"
                        )
                    ]
                ]
        ]
